import "package:amped/src/features/preferences/preferences_registry.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

PreferencesPageSpec _spec(String name) => PreferencesPageSpec(
  page: PreferencesPage(name),
  title: (_) => name,
  builder: (context, {required active}) => const SizedBox.shrink(),
);

void main() {
  test("pages are in the order they were registered, a page under another indented", () {
    final registry = PreferencesRegistry()
      ..add(_spec("one"))
      ..add(_spec("two"))
      ..add(_spec("child"), under: const PreferencesPage("two"))
      ..add(_spec("three"));

    expect(
      [for (final spec in registry.pages) spec.page.name],
      ["one", "two", "child", "three"],
    );
    expect(registry.depthOf(const PreferencesPage("two")), 0);
    expect(registry.depthOf(const PreferencesPage("child")), 1);
    expect(registry.indexOf(const PreferencesPage("three")), 3);
  });

  test("a feature adds a page by minting its own key", () {
    final registry = PreferencesRegistry()..add(_spec("sync"));

    expect(registry.contains(const PreferencesPage("sync")), isTrue);
    expect(registry.contains(const PreferencesPage("other")), isFalse);
  });

  test("a page is registered once, and under a page that is there", () {
    final registry = PreferencesRegistry()..add(_spec("one"));

    expect(() => registry.add(_spec("one")), throwsA(isA<AssertionError>()));
    expect(
      () => registry.add(_spec("two"), under: const PreferencesPage("missing")),
      throwsA(isA<AssertionError>()),
    );
  });

  testWidgets("a page composed from groups shows them in order, headed by "
      "its own header, without a shell", (tester) async {
    final groups = [
      for (final name in ["first", "second", "third"])
        PreferenceGroup(
          id: name,
          title: "Group $name",
          icon: Icons.tune,
          items: [
            PreferenceToggle(
              id: "$name-toggle",
              label: "Toggle $name",
              value: false,
              onChanged: (_) {},
            ),
          ],
        ),
    ];
    final registry = PreferencesRegistry()
      ..add(
        PreferencesPageSpec(
          page: const PreferencesPage("composed"),
          title: (_) => "Composed",
          icon: Icons.tune,
          builder: (context, {required active}) => PreferencesGroupsPage(
            icon: Icons.tune,
            title: "Composed",
            groups: groups,
          ),
        ),
      );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) =>
                registry.pages.single.builder(context, active: true),
          ),
        ),
      ),
    );

    expect(find.byType(PreferencesPageHeader), findsOneWidget);
    final tops = [
      for (final name in ["first", "second", "third"])
        tester.getTopLeft(find.text("Group $name")).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text("Toggle second"), findsOneWidget);
  });
}
