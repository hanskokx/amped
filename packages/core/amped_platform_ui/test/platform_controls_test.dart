import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";

/// Draws [child] in [look], on a screen with room for it.
Future<void> pump(WidgetTester tester, PlatformLook look, Widget child) async {
  tester.view
    ..physicalSize = const Size(900, 1400)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, app) => PlatformLookScope(look: look, child: app!),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
  await settle(tester);
}

/// A few frames: a ring that spins never settles.
Future<void> settle(WidgetTester tester) async {
  for (var frame = 0; frame < 8; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> press(WidgetTester tester, Finder finder) async {
  await tester.tap(finder.first, warnIfMissed: false);
  await settle(tester);
}

void main() {
  for (final look in PlatformLook.values) {
    group(look.name, () {
      testWidgets("the floating search and buttons work", (tester) async {
        final search = TextEditingController();
        addTearDown(search.dispose);
        final done = <String>[];
        await pump(
          tester,
          look,
          Column(
            children: [
              PlatformSearchBar(
                controller: search,
                hintText: "find",
                clearTooltip: "clear",
                onChanged: (text) => done.add("typed $text"),
                onSubmitted: (text) => done.add("sent $text"),
              ),
              PlatformFloatingButton(
                icon: Icons.sort,
                tooltip: "sort",
                onPressed: () => done.add("sort"),
              ),
              PlatformFloatingButton(
                icon: Icons.add,
                label: "add",
                onPressed: () => done.add("add"),
              ),
            ],
          ),
        );
        await tester.enterText(find.byType(EditableText), "amp");
        await settle(tester);
        expect(done, contains("typed amp"));
        await press(tester, find.text("add"));
        await press(tester, find.byTooltip("sort"));
        expect(done, containsAll(["add", "sort"]));
      });

      testWidgets("buttons of every weight press", (tester) async {
        final pressed = <String>[];
        Widget label(String text) => Text(text);
        VoidCallback add(String text) =>
            () => pressed.add(text);
        const icon = Icon(Icons.add);
        await pump(
          tester,
          look,
          Column(
            children: [
              PlatformFilledButton(onPressed: add("a"), child: label("a")),
              PlatformFilledButton.icon(
                onPressed: add("b"),
                icon: icon,
                label: label("b"),
              ),
              PlatformFilledButton.tonal(
                onPressed: add("c"),
                child: label("c"),
              ),
              PlatformFilledButton.tonalIcon(
                onPressed: add("d"),
                icon: icon,
                label: label("d"),
              ),
              PlatformOutlinedButton(onPressed: add("e"), child: label("e")),
              PlatformOutlinedButton.icon(
                onPressed: add("f"),
                icon: icon,
                label: label("f"),
              ),
              PlatformTextButton(onPressed: add("g"), child: label("g")),
              PlatformTextButton.icon(
                onPressed: add("h"),
                icon: icon,
                label: label("h"),
              ),
              PlatformDialogButton(
                primary: true,
                destructive: true,
                onPressed: add("i"),
                child: label("i"),
              ),
              PlatformDialogButton(onPressed: add("j"), child: label("j")),
              PlatformIconButton(
                onPressed: add("k"),
                tooltip: "k",
                icon: const PlatformGlyph(Icons.delete),
              ),
              PlatformButton(label: "l", onPressed: add("l")),
            ],
          ),
        );
        for (final name in "abcdefghij".split("")) {
          await press(tester, find.text(name));
        }
        await press(tester, find.byType(PlatformIconButton));
        await press(tester, find.text("l"));
        expect(pressed, "abcdefghijkl".split(""));
      });

      testWidgets("toggles and their rows change", (tester) async {
        final changes = <Object?>[];
        await pump(
          tester,
          look,
          RadioGroup<int>(
            groupValue: 0,
            onChanged: changes.add,
            child: Column(
              children: [
                PlatformCheckbox(value: false, onChanged: changes.add),
                PlatformSwitch(value: false, onChanged: changes.add),
                const PlatformRadio<int>(value: 1),
                PlatformCheckboxListTile(
                  value: false,
                  onChanged: changes.add,
                  title: const Text("check"),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                PlatformSwitchListTile(
                  value: true,
                  onChanged: changes.add,
                  title: const Text("switch"),
                ),
                const PlatformSwitchListTile(
                  value: true,
                  onChanged: null,
                  title: Text("off"),
                ),
                const PlatformRadioListTile<int>(value: 2, title: Text("two")),
              ],
            ),
          ),
        );
        await press(tester, find.byType(PlatformCheckbox));
        await press(tester, find.byType(PlatformSwitch));
        await press(tester, find.byType(PlatformRadio<int>));
        await press(tester, find.text("check"));
        await press(tester, find.text("switch"));
        await press(tester, find.text("off"));
        await press(tester, find.text("two"));
        expect(changes, [true, true, 1, true, false, 2]);
      });

      testWidgets("surfaces, bars, rings and sliders draw", (tester) async {
        final opened = <bool>[];
        var tab = -1;
        await pump(
          tester,
          look,
          DefaultTabController(
            length: 2,
            child: Builder(
              builder: (context) {
                DefaultTabController.of(context).addListener(
                  () => tab = DefaultTabController.of(context).index,
                );
                return Column(
                  children: [
                    const PlatformTabBar(
                      tabs: [
                        Tab(text: "first"),
                        Tab(child: Text("second")),
                      ],
                    ),
                    const PlatformCard(child: Text("card")),
                    const PlatformPanel(child: Text("panel")),
                    const PlatformProgressRing(),
                    const PlatformProgressRing(value: 0.5),
                    const PlatformProgressBar(value: 0.5),
                    PlatformSlider(value: 0.5, onChanged: (_) {}),
                    const PlatformSlider(value: 0.5, onChanged: null),
                    PlatformSegmented(
                      labels: const ["one", "two"],
                      selected: 0,
                      onSelected: (_) {},
                    ),
                    PlatformExpansionTile(
                      title: const Text("more"),
                      leading: const PlatformGlyph(Icons.folder),
                      onExpansionChanged: opened.add,
                      children: const [Text("inside")],
                    ),
                  ],
                );
              },
            ),
          ),
        );
        await press(tester, find.text("second"));
        expect(tab, 1);
        await press(tester, find.text("more"));
        expect(find.text("inside"), findsOneWidget);
      });

      testWidgets("fields are typed in, alone and in a box", (tester) async {
        final typed = <String>[];
        await pump(
          tester,
          look,
          Column(
            children: [
              PlatformTextField(
                onChanged: typed.add,
                decoration: const InputDecoration(
                  labelText: "name",
                  hintText: "hint",
                  helperText: "note",
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              PlatformFormBox(
                rows: [
                  PlatformFormRow(
                    "boxed",
                    PlatformTextField(onChanged: typed.add),
                  ),
                ],
              ),
            ],
          ),
        );
        await tester.enterText(find.byType(EditableText).first, "x");
        await tester.enterText(find.byType(EditableText).last, "y");
        await settle(tester);
        expect(typed, ["x", "y"]);
        expect(find.text("boxed"), findsOneWidget);
      });

      testWidgets("menus and drop-downs choose", (tester) async {
        final chosen = <String?>[];
        const items = [
          DropdownMenuItem(value: "a", child: Text("apple")),
          DropdownMenuItem(value: "b", child: Text("banana")),
        ];
        await pump(
          tester,
          look,
          Column(
            children: [
              PlatformMenuButton<String>(
                values: const ["cherry", "damson"],
                label: (value) => value,
                selected: "cherry",
                onSelected: chosen.add,
                icon: Icons.sort,
                tooltip: "sort",
              ),
              PlatformDropdownButton<String>(
                value: "a",
                items: items,
                onChanged: chosen.add,
              ),
              PlatformDropdownFormField<String>(
                initialValue: "a",
                items: items,
                onChanged: chosen.add,
                decoration: const InputDecoration(labelText: "fruit"),
              ),
            ],
          ),
        );
        await press(tester, find.byType(PlatformMenuButton<String>));
        await press(tester, find.text("damson"));
        await press(tester, find.text("apple"));
        await press(tester, find.text("banana").last);
        expect(chosen, ["damson", "b"]);
      });

      testWidgets("a dialog keeps the look it was opened from", (tester) async {
        PlatformLook? inside;
        await pump(
          tester,
          look,
          Builder(
            builder: (context) => Column(
              children: [
                PlatformTextButton(
                  onPressed: () => showPlatformDialog<void>(
                    context: context,
                    builder: (context) {
                      inside = PlatformLookScope.of(context);
                      return PlatformDialog(
                        title: const Text("title"),
                        content: const Text("content"),
                        actions: [
                          PlatformDialogButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text("close"),
                          ),
                        ],
                      );
                    },
                  ),
                  child: const Text("ask"),
                ),
                PlatformTextButton(
                  onPressed: () => showPlatformDialog<void>(
                    context: context,
                    builder: (context) =>
                        const PlatformDialog(children: [Text("choices")]),
                  ),
                  child: const Text("list"),
                ),
              ],
            ),
          ),
        );
        await press(tester, find.text("ask"));
        expect(inside, look);
        expect(find.text("content"), findsOneWidget);
        await press(tester, find.text("close"));
        expect(find.text("content"), findsNothing);
        await press(tester, find.text("list"));
        expect(find.text("choices"), findsOneWidget);
      });

      testWidgets("a dialog has one set of corners", (tester) async {
        await pump(
          tester,
          look,
          const PlatformDialog(child: SizedBox.square(dimension: 100)),
        );
        if (look != PlatformLook.drawnGlass) return;
        final glass = tester.widget<GlassContainer>(
          find.byType(GlassContainer),
        );
        final panel = tester.widget<Material>(
          find.descendant(
            of: find.byType(GlassContainer),
            matching: find.byType(Material),
          ),
        );
        // The glass clips the panel, which has no corners of its own.
        expect(glass.clipBehavior, Clip.antiAlias);
        expect(panel.borderRadius, isNull);
        expect(panel.shape, isNull);
      });

      testWidgets("a sidebar picks a page", (tester) async {
        var picked = false;
        await pump(
          tester,
          look,
          SizedBox(
            height: 400,
            child: PlatformSidebar(
              entries: [
                PlatformSidebarEntry(
                  label: "page",
                  icon: Icons.settings,
                  selected: false,
                  onTap: () => picked = true,
                ),
              ],
            ),
          ),
        );
        await press(tester, find.text("page"));
        expect(picked, isTrue);
      });

      testWidgets("sheets and messages show", (tester) async {
        platformLookOverride.value = look;
        addTearDown(() => platformLookOverride.value = null);
        var undone = false;
        await pump(
          tester,
          look,
          Builder(
            builder: (context) => Column(
              children: [
                PlatformTextButton(
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    platformSnackBar(
                      "saved",
                      actionLabel: "undo",
                      onAction: () => undone = true,
                    ),
                  ),
                  child: const Text("save"),
                ),
                PlatformTextButton(
                  onPressed: () => showPlatformSheet<void>(
                    context: context,
                    showDragHandle: true,
                    builder: (context) => const Text("sheet"),
                  ),
                  child: const Text("open"),
                ),
              ],
            ),
          ),
        );
        await press(tester, find.text("save"));
        await press(tester, find.text("undo"));
        expect(undone, isTrue);
        await press(tester, find.text("open"));
        expect(find.text("sheet"), findsOneWidget);
      }, variant: TargetPlatformVariant.only(TargetPlatform.android));
    });
  }

  test("each platform has a look of its own", () {
    expect(
      {
        for (final platform in TargetPlatform.values)
          platform: PlatformLook.forPlatform(platform),
      },
      {
        TargetPlatform.iOS: PlatformLook.drawnGlass,
        TargetPlatform.macOS: PlatformLook.drawnGlass,
        TargetPlatform.android: PlatformLook.material,
        TargetPlatform.fuchsia: PlatformLook.material,
        TargetPlatform.windows: PlatformLook.fluent,
        TargetPlatform.linux: PlatformLook.yaru,
      },
    );
  });
}
