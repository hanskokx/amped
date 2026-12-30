import "package:amped_logging/amped_logging.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/gestures.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "pump.dart";

enum _Format { flac, mp3 }

void main() {
  final memory = MemoryInterface(now: DateTime.now);

  setUpAll(() async {
    Arcane.logger.reset();
    await Arcane.logger.registerInterface(memory);
  });
  setUp(memory.clear);

  /// What the shared controls logged, oldest first.
  List<Map<String, Object?>> used() => [
    for (final entry in memory.entries)
      if (entry.message == "A control was used")
        {
          "control": entry.metadata["control"],
          if (entry.metadata.containsKey("value"))
            "value": entry.metadata["value"],
        },
  ];

  testWidgets("a tap logs the control's name, not its label", (tester) async {
    var saved = 0;
    await pump(
      tester,
      PlatformLook.amped,
      PlatformFilledButton(
        logName: "playlist.save",
        onPressed: () => saved++,
        child: const Text("Speichern"),
      ),
    );
    await press(tester, find.byType(PlatformFilledButton));

    expect(saved, 1);
    expect(memory.text, contains('"control": "playlist.save"'));
    expect(memory.text, isNot(contains("Speichern")));
    expect(used(), [
      {"control": "playlist.save"},
    ]);
  });

  testWidgets("nothing is logged without a logName", (tester) async {
    var pressed = 0;
    await pump(
      tester,
      PlatformLook.amped,
      PlatformTextButton(
        onPressed: () => pressed++,
        child: const Text("go"),
      ),
    );
    await press(tester, find.byType(PlatformTextButton));

    expect(pressed, 1);
    expect(used(), isEmpty);
  });

  testWidgets("a disabled control stays disabled", (tester) async {
    await pump(
      tester,
      PlatformLook.amped,
      const Column(
        children: [
          PlatformFilledButton(
            logName: "a",
            onPressed: null,
            child: Text("a"),
          ),
          PlatformIconButton(
            logName: "b",
            onPressed: null,
            icon: Icon(Icons.add),
          ),
          PlatformCheckbox(logName: "c", value: false, onChanged: null),
          PlatformSlider(logName: "d", value: 0, onChanged: null),
          PlatformListTile(logName: "e", title: Text("e")),
          PlatformInkWell(logName: "f", child: Text("f")),
          PlatformMenuItemButton(logName: "g", child: Text("g")),
        ],
      ),
    );

    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).onPressed,
      isNull,
    );
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).onChanged, isNull);
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    expect(tester.widget<ListTile>(find.byType(ListTile).first).onTap, isNull);
    expect(tester.widget<InkWell>(find.text("f").inkWell).onTap, isNull);
    expect(
      tester.widget<MenuItemButton>(find.byType(MenuItemButton)).onPressed,
      isNull,
    );
    await press(tester, find.byType(PlatformFilledButton));
    expect(used(), isEmpty);
  });

  for (final look in PlatformLook.values) {
    testWidgets("a slider logs once, when the drag ends, in $look", (
      tester,
    ) async {
      var value = 0.0;
      var changes = 0;
      await pump(
        tester,
        look,
        StatefulBuilder(
          builder: (context, setState) => PlatformSlider(
            logName: "player.volume",
            value: value,
            onChanged: (to) => setState(() {
              value = to;
              changes++;
            }),
          ),
        ),
      );
      final box = tester.getRect(find.byType(PlatformSlider));
      final drag = await tester.startGesture(
        Offset(box.left + 12, box.center.dy),
        kind: PointerDeviceKind.touch,
      );
      for (var step = 0; step < 6; step++) {
        await drag.moveBy(const Offset(60, 0));
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(changes, greaterThan(1));
      expect(used(), isEmpty);
      await drag.up();
      await settle(tester);

      expect(used(), [
        {"control": "player.volume", "value": value},
      ]);
    });
  }

  testWidgets("typed text is never logged", (tester) async {
    final typed = <String>[];
    final search = TextEditingController();
    addTearDown(search.dispose);
    await pump(
      tester,
      PlatformLook.amped,
      Column(
        children: [
          PlatformTextField(
            logName: "server.password",
            onChanged: typed.add,
            onSubmitted: typed.add,
          ),
          PlatformTextFormField(
            logName: "server.name",
            onFieldSubmitted: typed.add,
          ),
          PlatformSearchBar(
            logName: "library.search",
            controller: search,
            hintText: "search",
            clearTooltip: "clear",
            onChanged: typed.add,
            onSubmitted: typed.add,
          ),
        ],
      ),
    );
    await tester.enterText(find.byType(TextField).at(0), "hunter2");
    expect(used(), isEmpty);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.enterText(find.byType(TextField).at(1), "attic");
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.enterText(find.byType(TextField).at(2), "secretly");
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);

    expect(used(), [
      {"control": "server.password"},
      {"control": "server.name"},
      {"control": "library.search"},
    ]);
    for (final text in ["hunter2", "attic", "secretly"]) {
      expect(typed, contains(text));
      expect(memory.text, isNot(contains(text)));
    }
  });

  testWidgets("a menu logs the chosen enum's name", (tester) async {
    _Format? picked;
    await pump(
      tester,
      PlatformLook.amped,
      PlatformPopupMenuButton<_Format>(
        logName: "rip.format",
        onSelected: (format) => picked = format,
        itemBuilder: (context) => const [
          PlatformPopupMenuItem(value: _Format.flac, child: Text("Lossless")),
        ],
      ),
    );
    await press(tester, find.byType(PlatformPopupMenuButton<_Format>));
    await press(tester, find.text("Lossless"));

    expect(picked, _Format.flac);
    expect(used(), [
      {"control": "rip.format", "value": "flac"},
    ]);
    expect(memory.text, isNot(contains("Lossless")));
  });

  for (final look in [PlatformLook.amped, PlatformLook.drawnGlass]) {
    testWidgets("a context menu logs its choice in $look", (tester) async {
      late BuildContext page;
      await pump(
        tester,
        look,
        Builder(
          builder: (context) {
            page = context;
            return const SizedBox.shrink();
          },
        ),
      );
      final chosen = showPlatformMenu<_Format>(
        context: page,
        logName: "station.menu",
        position: RelativeRect.fill,
        items: const [
          PlatformPopupMenuItem(value: _Format.mp3, child: Text("Lossy")),
        ],
      );
      await settle(tester);
      await press(tester, find.text("Lossy"));

      expect(await chosen, _Format.mp3);
      expect(used(), [
        {"control": "station.menu", "value": "mp3"},
      ]);
    });
  }

  for (final look in PlatformLook.values) {
    testWidgets("a switch row logs once in $look", (tester) async {
      var on = false;
      await pump(
        tester,
        look,
        PlatformSwitchListTile(
          logName: "tray.show",
          value: on,
          title: const Text("tray"),
          onChanged: (to) => on = to,
        ),
      );
      await press(tester, find.text("tray"));

      expect(on, isTrue);
      expect(used(), [
        {"control": "tray.show", "value": true},
      ]);
    });
  }

  testWidgets("a radio group logs the chosen enum's name", (tester) async {
    _Format? picked;
    await pump(
      tester,
      PlatformLook.amped,
      PlatformRadioGroup<_Format>(
        logName: "rip.format",
        groupValue: _Format.flac,
        onChanged: (format) => picked = format,
        child: const PlatformRadioListTile(
          value: _Format.mp3,
          title: Text("Lossy"),
        ),
      ),
    );
    await press(tester, find.text("Lossy"));

    expect(picked, _Format.mp3);
    expect(used(), [
      {"control": "rip.format", "value": "mp3"},
    ]);
  });

  testWidgets("the other controls log their use", (tester) async {
    var calls = 0;
    void call() => calls++;
    await pump(
      tester,
      PlatformLook.amped,
      Column(
        children: [
          PlatformOutlinedButton(
            logName: "outlined",
            onPressed: call,
            child: const Text("outlined"),
          ),
          PlatformDialogButton(
            logName: "dialog",
            onPressed: call,
            child: const Text("dialog"),
          ),
          PlatformButton(logName: "button", label: "button", onPressed: call),
          PlatformSegmented(
            logName: "segmented",
            labels: const ["one", "two"],
            selected: 0,
            onSelected: (_) => call(),
          ),
          PlatformCheckboxListTile(
            logName: "checkbox",
            value: true,
            title: const Text("checkbox"),
            onChanged: (_) => call(),
          ),
          PlatformListTile(
            logName: "tile",
            title: const Text("tile"),
            onTap: call,
          ),
          PlatformInkWell(
            logName: "ink",
            onTap: call,
            child: const Text("ink"),
          ),
          PlatformInkResponse(
            logName: "response",
            onTap: call,
            child: const Text("response"),
          ),
          PlatformFilterChip(
            logName: "chip",
            label: const Text("chip"),
            onSelected: (_) => call(),
          ),
          PlatformCheckboxMenuButton(
            logName: "tick",
            value: false,
            onChanged: (_) => call(),
            child: const Text("tick"),
          ),
          PlatformMenuItemButton(
            logName: "item",
            onPressed: call,
            child: const Text("item"),
          ),
          PlatformFloatingButton(
            logName: "floating",
            label: "floating",
            icon: Icons.add,
            onPressed: call,
          ),
          const PlatformExpansionTile(
            logName: "expansion",
            title: Text("expansion"),
          ),
          SizedBox(
            height: 80,
            child: PlatformSidebar(
              entries: [
                PlatformSidebarEntry(
                  logName: "sidebar",
                  label: "sidebar",
                  selected: false,
                  onTap: call,
                ),
              ],
            ),
          ),
        ],
      ),
    );
    for (final label in [
      "outlined",
      "dialog",
      "button",
      "two",
      "checkbox",
      "tile",
      "ink",
      "response",
      "chip",
      "tick",
      "item",
      "floating",
      "expansion",
      "sidebar",
    ]) {
      await press(tester, find.text(label));
    }

    expect(calls, 13);
    expect(used(), [
      {"control": "outlined"},
      {"control": "dialog"},
      {"control": "button"},
      {"control": "segmented", "value": 1},
      {"control": "checkbox", "value": false},
      {"control": "tile"},
      {"control": "ink"},
      {"control": "response"},
      {"control": "chip", "value": true},
      {"control": "tick", "value": true},
      {"control": "item"},
      {"control": "floating"},
      {"control": "expansion", "value": true},
      {"control": "sidebar"},
    ]);
  });

  for (final look in [PlatformLook.amped, PlatformLook.fluent]) {
    testWidgets("a field with no submit handler logs a submit in $look", (
      tester,
    ) async {
      var completed = 0;
      await pump(
        tester,
        look,
        Column(
          children: [
            const PlatformTextField(logName: "plain"),
            const PlatformTextFormField(logName: "form"),
            PlatformTextField(
              logName: "completing",
              onEditingComplete: () => completed++,
            ),
          ],
        ),
      );
      for (var index = 0; index < 3; index++) {
        await tester.enterText(find.byType(EditableText).at(index), "hunter2");
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await settle(tester);
      }

      expect(completed, 1);
      expect(used(), [
        {"control": "plain"},
        {"control": "form"},
        {"control": "completing"},
      ]);
      expect(memory.text, isNot(contains("hunter2")));
    });
  }

  for (final look in PlatformLook.values) {
    testWidgets("clearing a search logs once in $look", (tester) async {
      final search = TextEditingController();
      addTearDown(search.dispose);
      await pump(
        tester,
        look,
        PlatformSearchBar(
          logName: "library.search",
          controller: search,
          hintText: "search",
          clearTooltip: "clear",
          onChanged: (_) {},
          onSubmitted: (_) {},
        ),
      );
      // Deleting what was typed is not a use.
      await tester.enterText(find.byType(EditableText), "secretly");
      await tester.enterText(find.byType(EditableText), "");
      await settle(tester);
      expect(used(), isEmpty);
      await tester.enterText(find.byType(EditableText), "secretly");
      await settle(tester);
      await press(
        tester,
        look == PlatformLook.drawnGlass
            ? find.bySemanticsLabel("clear")
            : find.byWidgetPredicate(
                (widget) =>
                    widget is PlatformGlyph && widget.icon == Icons.close,
              ),
      );

      expect(search.text, isEmpty);
      expect(used(), [
        {"control": "library.search"},
      ]);
    });
  }

  testWidgets("a named menu logs an item with a value and a handler once", (
    tester,
  ) async {
    var taps = 0;
    await pump(
      tester,
      PlatformLook.amped,
      PlatformPopupMenuButton<_Format>(
        logName: "rip.format",
        itemBuilder: (context) => [
          PlatformPopupMenuItem(
            logName: "rip.item",
            value: _Format.mp3,
            onTap: () => taps++,
            child: const Text("Lossy"),
          ),
          PlatformPopupMenuItem(
            logName: "rip.about",
            onTap: () => taps++,
            child: const Text("About"),
          ),
        ],
      ),
    );
    await press(tester, find.byType(PlatformPopupMenuButton<_Format>));
    await press(tester, find.text("Lossy"));
    await press(tester, find.byType(PlatformPopupMenuButton<_Format>));
    await press(tester, find.text("About"));

    expect(taps, 2);
    expect(used(), [
      {"control": "rip.format", "value": "mp3"},
      {"control": "rip.about"},
    ]);
  });

  testWidgets("the pickers log what was picked", (tester) async {
    await pump(
      tester,
      PlatformLook.amped,
      Column(
        children: [
          PlatformSwitch(logName: "switch", value: false, onChanged: (_) {}),
          PlatformCheckbox(logName: "box", value: false, onChanged: (_) {}),
          PlatformIconButton(
            logName: "icon",
            onPressed: () {},
            icon: const Icon(Icons.add),
          ),
          PlatformListTile(
            logName: "held",
            title: const Text("held"),
            onLongPress: () {},
          ),
          PlatformDropdownButton<_Format>(
            logName: "drop",
            value: _Format.flac,
            onChanged: (_) {},
            items: const [
              PlatformDropdownMenuItem(value: _Format.flac, child: Text("a")),
              PlatformDropdownMenuItem(value: _Format.mp3, child: Text("b")),
            ],
          ),
          PlatformDropdownFormField<_Format>(
            logName: "field",
            initialValue: _Format.flac,
            onChanged: (_) {},
            items: const [
              PlatformDropdownMenuItem(value: _Format.flac, child: Text("c")),
              PlatformDropdownMenuItem(value: _Format.mp3, child: Text("d")),
            ],
          ),
          PlatformMenuButton<_Format>(
            logName: "menu",
            values: _Format.values,
            label: (format) => "menu ${format.name}",
            selected: _Format.flac,
            onSelected: (_) {},
            icon: Icons.sort,
            tooltip: "sort",
          ),
          PlatformRadioMenuButton<_Format>(
            logName: "radio",
            value: _Format.mp3,
            groupValue: _Format.flac,
            onChanged: (_) {},
            child: const Text("radio"),
          ),
        ],
      ),
    );
    await press(tester, find.byType(PlatformSwitch));
    await press(tester, find.byType(PlatformCheckbox));
    await press(tester, find.byType(PlatformIconButton));
    await tester.longPress(find.text("held"));
    await press(tester, find.text("a"));
    await press(tester, find.text("b").last);
    await press(tester, find.text("c"));
    await press(tester, find.text("d").last);
    await press(tester, find.byTooltip("sort"));
    await press(tester, find.text("menu mp3"));
    await press(tester, find.text("radio"));

    expect(used(), [
      {"control": "switch", "value": true},
      {"control": "box", "value": true},
      {"control": "icon"},
      {"control": "held"},
      {"control": "drop", "value": "mp3"},
      {"control": "field", "value": "mp3"},
      {"control": "menu", "value": "mp3"},
      {"control": "radio", "value": "mp3"},
    ]);
  });

  testWidgets("reordering and refreshing log once", (tester) async {
    var moves = 0;
    var refreshes = 0;
    await pump(
      tester,
      PlatformLook.amped,
      SizedBox(
        height: 400,
        child: PlatformRefreshIndicator(
          logName: "list.refresh",
          onRefresh: () async => refreshes++,
          child: PlatformReorderableListView.builder(
            logName: "list.order",
            buildDefaultDragHandles: false,
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: 2,
            onReorderItem: (_, _) => moves++,
            itemBuilder: (context, index) => ReorderableDragStartListener(
              key: ValueKey(index),
              index: index,
              child: SizedBox(height: 50, child: Text("row $index")),
            ),
          ),
        ),
      ),
    );
    final drag = await tester.startGesture(
      tester.getCenter(find.text("row 0")),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await drag.moveBy(const Offset(0, 40));
    await tester.pump(const Duration(milliseconds: 50));
    await drag.moveBy(const Offset(0, 40));
    await settle(tester);
    await drag.up();
    await settle(tester);
    // From below the rows, each of which starts a drag.
    await tester.flingFrom(const Offset(450, 200), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();

    expect(moves, 1);
    expect(refreshes, 1);
    expect(used(), [
      {"control": "list.order"},
      {"control": "list.refresh"},
    ]);
  });

  testWidgets("a message's action logs its name", (tester) async {
    var undone = 0;
    for (final bar in [
      platformSnackBar(
        "gone",
        actionLabel: "Undo",
        actionLogName: "queue.undo",
        onAction: () => undone++,
      ),
      SnackBar(
        content: const Text("gone"),
        action: PlatformSnackBarAction(
          logName: "queue.undo",
          label: "Undo",
          onPressed: () => undone++,
        ),
      ),
    ]) {
      await pump(
        tester,
        PlatformLook.amped,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(bar),
            child: const Text("show"),
          ),
        ),
      );
      await press(tester, find.text("show"));
      await press(tester, find.text("Undo"));
      await tester.pumpWidget(const SizedBox.shrink());
    }

    expect(undone, 2);
    expect(used(), [
      {"control": "queue.undo"},
      {"control": "queue.undo"},
    ]);
  });
}

extension on Finder {
  /// The ink around what this finds.
  Finder get inkWell =>
      find.ancestor(of: this, matching: find.byType(InkWell)).first;
}
