import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(body: Material(child: child)),
);

PreferenceGroup _group(List<String> picked, {bool icons = false}) =>
    PreferenceGroup(
      id: "g",
      title: "Group",
      icon: Icons.settings,
      items: [
        PreferenceChoice<String>(
          id: "choice",
          label: "Pick one",
          value: "a",
          values: const ["a", "b"],
          labelOf: (v) => "Option $v",
          subtitleOf: (v) => v == "b" ? "The second" : null,
          iconOf: icons ? (v) => Icons.circle : null,
          onChanged: picked.add,
        ),
      ],
    );

void main() {
  test("a page key is its name", () {
    expect(const PreferencesPage("a"), const PreferencesPage("a"));
    expect(
      const PreferencesPage("a").hashCode,
      const PreferencesPage("a").hashCode,
    );
    expect(const PreferencesPage("a") == const PreferencesPage("b"), isFalse);
    expect("${const PreferencesPage("a")}", "PreferencesPage(a)");
  });

  test("a page spec carries its key, title and builder", () {
    final spec = PreferencesPageSpec(
      page: const PreferencesPage("x"),
      title: (l) => "X",
      icon: Icons.add,
      builder: (context, {required active}) => const SizedBox(),
    );
    expect(spec.page.name, "x");
    expect(spec.icon, Icons.add);
  });

  testWidgets("a column holds its child to the widest a page gets", (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(2000, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(const PreferencesColumn(child: SizedBox.expand(key: Key("c")))),
    );
    expect(
      tester.getSize(find.byKey(const Key("c"))).width,
      maxPreferencesWidth,
    );
  });

  testWidgets("a list centers its rows in a wide window", (tester) async {
    tester.view
      ..physicalSize = const Size(2000, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        const PreferencesList(
          children: [SizedBox(key: Key("row"), height: 20)],
        ),
      ),
    );
    final row = tester.getRect(find.byKey(const Key("row")));
    expect(row.width, closeTo(maxPreferencesWidth - 24, 1));
    expect(row.center.dx, closeTo(1000, 1));
  });

  for (final mobile in [false, true]) {
    testWidgets("a choice group lists its options and reports the pick "
        "(${mobile ? "mobile" : "desktop"})", (tester) async {
      final picked = <String>[];
      final group = _group(picked);
      await tester.pumpWidget(
        _app(
          mobile
              ? MobilePreferencesGroupView(group: group)
              : PreferencesGroupView(group: group),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text("Option a"), findsOneWidget);
      expect(find.text("Option b"), findsOneWidget);
      expect(find.text("The second"), findsOneWidget);
      await tester.tap(find.text("Option b"));
      await tester.pumpAndSettle();
      expect(picked, ["b"]);
    });
  }

  testWidgets("every row of a choice is as tall as the longest", (
    tester,
  ) async {
    await tester.pumpWidget(_app(PreferencesGroupView(group: _group([]))));
    final rows = find.byType(PlatformRadioListTile<Object?>);
    expect(
      tester.getSize(rows.first).height,
      tester.getSize(rows.last).height,
    );
  });

  testWidgets("a choice whose options all have icons shows them", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(PreferencesGroupView(group: _group([], icons: true))),
    );
    expect(find.byIcon(Icons.circle), findsNWidgets(2));
  });
}
