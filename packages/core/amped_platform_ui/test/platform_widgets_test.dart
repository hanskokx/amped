import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:cupertino_ui/cupertino_ui.dart"
    show CupertinoActivityIndicator, CupertinoLinearActivityIndicator;
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:flutter_test/flutter_test.dart";
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";
import "package:yaru/yaru.dart";

import "pump.dart";

/// The value the progress widget below [of] shows, from 0 to 1.
double? progress(WidgetTester tester, Finder of, PlatformLook look) {
  Finder below<T extends Widget>() =>
      find.descendant(of: of, matching: find.byType(T));
  if (look == PlatformLook.fluent) {
    final ring = below<fluent.ProgressRing>();
    final value = ring.evaluate().isNotEmpty
        ? tester.widget<fluent.ProgressRing>(ring).value
        : tester.widget<fluent.ProgressBar>(below<fluent.ProgressBar>()).value;
    return value == null ? null : value / 100;
  }
  if (look == PlatformLook.drawnGlass) {
    final line = below<CupertinoLinearActivityIndicator>();
    if (line.evaluate().isNotEmpty) {
      return tester.widget<CupertinoLinearActivityIndicator>(line).progress;
    }
    return tester
        .widget<GlassProgressIndicator>(below<GlassProgressIndicator>())
        .value;
  }
  if (look == PlatformLook.yaru) {
    final round = below<YaruCircularProgressIndicator>();
    return round.evaluate().isNotEmpty
        ? tester.widget<YaruCircularProgressIndicator>(round).value
        : tester
              .widget<YaruLinearProgressIndicator>(
                below<YaruLinearProgressIndicator>(),
              )
              .value;
  }
  final ring = below<CircularProgressIndicator>();
  return ring.evaluate().isNotEmpty
      ? tester.widget<CircularProgressIndicator>(ring).value
      : tester
            .widget<LinearProgressIndicator>(below<LinearProgressIndicator>())
            .value;
}

void main() {
  for (final look in PlatformLook.values) {
    group(look.name, () {
      testWidgets("a card and a panel hold their child", (tester) async {
        await pump(
          tester,
          look,
          const Column(
            children: [
              PlatformCard(
                margin: EdgeInsets.all(20),
                child: SizedBox(width: 100, height: 50, child: Text("card")),
              ),
              PlatformPanel(
                child: SizedBox(width: 100, height: 50, child: Text("panel")),
              ),
            ],
          ),
        );
        expect(find.text("card"), findsOneWidget);
        expect(find.text("panel"), findsOneWidget);
        // The card keeps its margin around the child; the panel has none.
        // The panel is a card too, so the first is the card itself.
        final card = tester.getSize(find.byType(PlatformCard).first);
        final panel = tester.getSize(find.byType(PlatformPanel));
        expect(card.height, greaterThanOrEqualTo(90));
        expect(panel.height, lessThan(60));
      });

      testWidgets("a progress ring and bar show how far", (tester) async {
        await pump(
          tester,
          look,
          const Column(
            children: [
              PlatformProgressRing(value: 0.25),
              PlatformProgressBar(value: 0.75),
            ],
          ),
        );
        expect(
          progress(tester, find.byType(PlatformProgressRing), look),
          0.25,
        );
        expect(progress(tester, find.byType(PlatformProgressBar), look), 0.75);
      });

      testWidgets("a ring with no end spins", (tester) async {
        await pump(tester, look, const PlatformProgressRing());
        if (look == PlatformLook.drawnGlass) {
          expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
        } else {
          expect(
            progress(tester, find.byType(PlatformProgressRing), look),
            isNull,
          );
        }
      });

      testWidgets("a slider reports where it is dragged", (tester) async {
        final changed = <double>[];
        final ended = <double>[];
        await pump(
          tester,
          look,
          SizedBox(
            width: 400,
            child: PlatformSlider(
              value: 0.5,
              onChanged: changed.add,
              onChangeEnd: ended.add,
            ),
          ),
        );
        await tester.drag(find.byType(PlatformSlider), const Offset(120, 0));
        await settle(tester);
        expect(changed, isNotEmpty);
        expect(changed.last, greaterThan(0.5));
        expect(ended, hasLength(1));
      });

      testWidgets("a slider with nothing to tell stays still", (tester) async {
        await pump(
          tester,
          look,
          const SizedBox(
            width: 400,
            child: PlatformSlider(value: 0.5, onChanged: null),
          ),
        );
        await tester.drag(
          find.byType(PlatformSlider),
          const Offset(120, 0),
          warnIfMissed: false,
        );
        await settle(tester);
        expect(tester.takeException(), isNull);
      });

      testWidgets("segments report the one picked", (tester) async {
        final picked = <int>[];
        await pump(
          tester,
          look,
          PlatformSegmented(
            labels: const ["one", "two"],
            selected: 0,
            onSelected: picked.add,
          ),
        );
        await press(tester, find.text("two"));
        expect(picked, [1]);
        // A tap held for a while is still one tap.
        final held = await tester.startGesture(
          tester.getCenter(find.text("two")),
        );
        await settle(tester);
        await held.up();
        await settle(tester);
        // Nothing took the choice, so each tap asks for it again.
        expect(picked, [1, 1]);
      });

      testWidgets("an expansion tile opens and closes", (tester) async {
        final opened = <bool>[];
        await pump(
          tester,
          look,
          PlatformExpansionTile(
            title: const Text("more"),
            subtitle: const Text("about"),
            onExpansionChanged: opened.add,
            children: const [Text("inside")],
          ),
        );
        await press(tester, find.text("more"));
        await press(tester, find.text("more"));
        expect(opened, [true, false]);
      });

      testWidgets("a tab bar is as tall as Material's", (tester) async {
        const bar = PlatformTabBar(tabs: [Tab(text: "one")]);
        expect(bar.preferredSize.height, kTextTabBarHeight);
      });

      testWidgets("a form box names each field, beside it or above it", (
        tester,
      ) async {
        final grouped = <bool>[];
        Widget box(double width) => Center(
          child: SizedBox(
            width: width,
            child: PlatformFormBox(
              rows: [
                PlatformFormRow(
                  "name",
                  Builder(
                    builder: (context) {
                      grouped.add(PlatformGroupedFields.of(context));
                      return const SizedBox(height: 40, child: Text("first"));
                    },
                  ),
                ),
                const PlatformFormRow("path", Text("second")),
              ],
            ),
          ),
        );
        await pump(tester, look, box(600));
        expect(find.text("path"), findsOneWidget);
        expect(
          tester.getTopLeft(find.text("first")).dx,
          greaterThan(tester.getTopRight(find.text("name")).dx),
        );
        await pump(tester, look, box(300));
        expect(
          tester.getTopLeft(find.text("first")).dy,
          greaterThan(tester.getBottomLeft(find.text("name")).dy - 1),
        );
        expect(grouped, everyElement(isTrue));
      });

      testWidgets("fields are not grouped outside a box", (tester) async {
        bool? grouped;
        await pump(
          tester,
          look,
          Builder(
            builder: (context) {
              grouped = PlatformGroupedFields.of(context);
              return const SizedBox();
            },
          ),
        );
        expect(grouped, isFalse);
      });

      testWidgets("a glyph draws the look's own icon", (tester) async {
        await pump(
          tester,
          look,
          const PlatformGlyph(Icons.settings, size: 30, semanticLabel: "set"),
        );
        final icon = tester.widget<Icon>(find.byType(Icon));
        expect(icon.icon, platformIconFor(Icons.settings, look));
        expect((icon.size, icon.semanticLabel), (30, "set"));
      });

      testWidgets("a field's icon is the look's, given either way", (
        tester,
      ) async {
        for (final icon in <Widget>[
          const Icon(Icons.search),
          const PlatformGlyph(Icons.search),
        ]) {
          await pump(
            tester,
            look,
            PlatformTextField(decoration: InputDecoration(prefixIcon: icon)),
          );
          final drawn = tester.widget<Icon>(find.byType(Icon));
          expect(drawn.icon, platformIconFor(Icons.search, look));
          // Windows' fields have small icons of their own.
          if (look == PlatformLook.fluent) expect(drawn.size, 14);
        }
      });

      testWidgets("a tonal icon button presses", (tester) async {
        var presses = 0;
        await pump(
          tester,
          look,
          PlatformIconButton.filledTonal(
            tooltip: "go",
            onPressed: () => presses++,
            icon: const PlatformGlyph(Icons.play_arrow),
          ),
        );
        await press(tester, find.byType(PlatformIconButton));
        expect(presses, 1);
      });

      testWidgets("a field writes in the style it is given", (tester) async {
        await pump(
          tester,
          look,
          const PlatformTextField(style: TextStyle(fontSize: 12)),
        );
        final text = tester.widget<EditableText>(find.byType(EditableText));
        expect(text.style.fontSize, 12);
      });

      testWidgets("segments with nothing to tell ignore a press", (
        tester,
      ) async {
        await pump(
          tester,
          look,
          const PlatformSegmented(
            labels: ["one", "two"],
            icons: [Icons.add, null],
            selected: 0,
            onSelected: null,
          ),
        );
        await press(tester, find.text("two"));
        expect(tester.takeException(), isNull);
      });

      testWidgets("a menu of actions runs the one picked", (tester) async {
        final done = <String>[];
        await pump(
          tester,
          look,
          PlatformPopupMenuButton<String>(
            tooltip: "more",
            onSelected: done.add,
            itemBuilder: (context) => const [
              PlatformPopupMenuItem(value: "a", child: Text("first")),
              PlatformPopupMenuDivider(),
              PlatformPopupMenuItem(value: "b", child: Text("second")),
            ],
          ),
        );
        await press(tester, find.byType(PlatformPopupMenuButton<String>));
        await press(tester, find.text("second"));
        expect(done, ["b"]);
      });

      testWidgets("an error stays until it is closed", (tester) async {
        platformLookOverride.value = look;
        addTearDown(() => platformLookOverride.value = null);
        await pump(
          tester,
          look,
          Builder(
            builder: (context) => PlatformTextButton(
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                platformSnackBar("broke", error: Theme.of(context).colorScheme),
              ),
              child: const Text("fail"),
            ),
          ),
        );
        await press(tester, find.text("fail"));
        await tester.pump(const Duration(seconds: 10));
        expect(find.text("broke"), findsOneWidget);
        await press(tester, find.byIcon(Icons.close));
        expect(find.text("broke"), findsNothing);
      });

      testWidgets("a search field is cleared", (tester) async {
        final search = TextEditingController();
        addTearDown(search.dispose);
        final sent = <String>[];
        await pump(
          tester,
          look,
          PlatformSearchBar(
            controller: search,
            hintText: "find",
            clearTooltip: "clear",
            onChanged: (_) {},
            onSubmitted: sent.add,
          ),
        );
        await tester.enterText(find.byType(EditableText), "amp");
        await settle(tester);
        final clear = switch (look) {
          PlatformLook.drawnGlass => find.bySemanticsLabel("clear"),
          _ => find.byWidgetPredicate(
            (widget) => widget is PlatformGlyph && widget.icon == Icons.close,
          ),
        };
        await press(tester, clear);
        expect(search.text, isEmpty);
      });

      testWidgets("a menu marks the choice in force", (tester) async {
        final chosen = <String>[];
        await pump(
          tester,
          look,
          PlatformMenuButton<String>(
            values: const ["cherry", "damson"],
            label: (value) => value,
            selected: "cherry",
            onSelected: chosen.add,
            icon: Icons.sort,
            tooltip: "sort",
            trigger: (context, open) =>
                GestureDetector(onTap: open, child: const Text("open")),
          ),
        );
        await press(tester, find.text("open"));
        expect(find.byIcon(Icons.check), findsOneWidget);
        await press(tester, find.text("damson"));
        expect(chosen, ["damson"]);
      });

      testWidgets("a drop-down field follows the value it is given", (
        tester,
      ) async {
        Widget field(String value) => PlatformDropdownFormField<String>(
          initialValue: value,
          items: const [
            DropdownMenuItem(value: "a", child: Text("apple")),
            DropdownMenuItem(value: "b", child: Text("banana")),
          ],
          onChanged: (_) {},
          decoration: const InputDecoration(labelText: "fruit"),
        );
        await pump(tester, look, field("a"));
        expect(find.text("apple").hitTestable(), findsOneWidget);
        expect(find.text("fruit"), findsOneWidget);
        await pump(tester, look, field("b"));
        expect(find.text("banana").hitTestable(), findsOneWidget);
      });

      testWidgets("a sidebar sets deeper pages further in", (tester) async {
        await pump(
          tester,
          look,
          SizedBox(
            height: 400,
            child: PlatformSidebar(
              entries: [
                PlatformSidebarEntry(
                  label: "top",
                  selected: true,
                  onTap: () {},
                ),
                PlatformSidebarEntry(
                  label: "below",
                  selected: false,
                  depth: 1,
                  onTap: () {},
                ),
              ],
            ),
          ),
        );
        expect(
          tester.getTopLeft(find.text("below")).dx,
          greaterThan(tester.getTopLeft(find.text("top")).dx),
        );
      });
    });
  }

  testWidgets("the look is Amped's own unless a scope says", (tester) async {
    PlatformLook? look;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            look = PlatformLookScope.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(look, PlatformLook.amped);
  });

  testWidgets("a preview follows the look picked over the platform's", (
    tester,
  ) async {
    addTearDown(() => platformLookOverride.value = null);
    PlatformLook? look;
    await tester.pumpWidget(
      MaterialApp(
        home: PlatformLookPreview(
          child: Builder(
            builder: (context) {
              look = PlatformLookScope.of(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    // Tests run as Android.
    expect(look, PlatformLook.material);
    platformLookOverride.value = PlatformLook.yaru;
    await settle(tester);
    expect(look, PlatformLook.yaru);
  });

  test("each look has icons of its own for what they stand for", () {
    for (final icon in PlatformIcon.values) {
      expect(icon.of(PlatformLook.amped), icon.of(PlatformLook.material));
      expect(
        {for (final look in PlatformLook.values) icon.of(look)},
        hasLength(PlatformLook.values.length - 1),
      );
    }
  });
}
