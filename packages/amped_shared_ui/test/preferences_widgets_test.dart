import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(body: Material(child: child)),
);

void main() {
  testWidgets("PrefsHeading shows its text and its hint", (tester) async {
    await tester.pumpWidget(
      _app(
        const PrefsHeading(
          icon: Icons.settings,
          text: "Playback",
          hint: "How tracks play",
        ),
      ),
    );

    expect(find.text("Playback"), findsOneWidget);
    expect(find.text("How tracks play"), findsOneWidget);
    expect(find.byIcon(Icons.settings), findsOneWidget);
  });

  testWidgets("PrefsHeading has no hint line when it has no hint", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const PrefsHeading(icon: Icons.settings, text: "Playback")),
    );

    expect(find.byType(Text), findsOneWidget);
  });

  testWidgets("a section heading is smaller than a page heading", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Column(
          children: [
            PrefsHeading(icon: Icons.settings, text: "Page"),
            PrefsHeading(icon: Icons.tune, text: "Section", section: true),
          ],
        ),
      ),
    );

    expect(tester.getSize(find.byIcon(Icons.settings)).width, 24);
    expect(tester.getSize(find.byIcon(Icons.tune)).width, 20);
  });

  testWidgets("PreferencesGroup puts its heading above its card", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const PreferencesGroup(
          icon: Icons.tune,
          title: "Playback",
          child: Text("Resume"),
        ),
      ),
    );

    expect(find.text("Playback"), findsOneWidget);
    expect(find.text("Resume"), findsOneWidget);
    expect(find.byType(Card), findsOneWidget);
  });

  testWidgets("PrefsToggle reports the new value", (tester) async {
    bool? changed;
    await tester.pumpWidget(
      _app(
        PrefsToggle(
          icon: Icons.volume_up,
          title: "Crossfade",
          subtitle: "Between tracks",
          value: false,
          onChanged: (v) => changed = v,
        ),
      ),
    );

    expect(find.text("Between tracks"), findsOneWidget);
    await tester.tap(find.text("Crossfade"));
    expect(changed, isTrue);
  });

  testWidgets("a PrefsToggle without a callback is off and can't be changed", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const PrefsToggle(
          icon: Icons.volume_up,
          title: "Crossfade",
          value: true,
          onChanged: null,
        ),
      ),
    );

    final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(tile.onChanged, isNull);
  });

  testWidgets("PrefsOptionBox draws a thicker outline when selected", (
    tester,
  ) async {
    BoxBorder? borderOf(WidgetTester t) {
      final box = t.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(PrefsOptionBox),
          matching: find.byType(DecoratedBox),
        ),
      );
      return (box.decoration as BoxDecoration).border;
    }

    await tester.pumpWidget(_app(const PrefsOptionBox(child: SizedBox())));
    expect((borderOf(tester)! as Border).top.width, 1);

    await tester.pumpWidget(
      _app(const PrefsOptionBox(selected: true, child: SizedBox())),
    );
    expect((borderOf(tester)! as Border).top.width, 2);
  });

  testWidgets("PrefsRadio picks its value in a RadioGroup", (tester) async {
    String? picked;
    await tester.pumpWidget(
      _app(
        RadioGroup<String>(
          groupValue: "a",
          onChanged: (v) => picked = v,
          child: const Column(
            children: [
              PrefsRadio<String>(
                icon: Icons.looks_one,
                value: "a",
                selected: true,
                title: "First",
              ),
              PrefsRadio<String>(
                icon: Icons.looks_two,
                value: "b",
                selected: false,
                title: "Second",
                subtitle: "The other",
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text("The other"), findsOneWidget);
    await tester.tap(find.text("Second"));
    expect(picked, "b");
  });

  testWidgets("a disabled PrefsRadio does not pick", (tester) async {
    String? picked;
    await tester.pumpWidget(
      _app(
        RadioGroup<String>(
          groupValue: "a",
          onChanged: (v) => picked = v,
          child: const PrefsRadio<String>(
            icon: Icons.looks_two,
            value: "b",
            selected: false,
            title: "Second",
            enabled: false,
          ),
        ),
      ),
    );

    await tester.tap(find.text("Second"));
    expect(picked, isNull);
  });
}
