import "package:amped/src/features/preferences/preferences_registry.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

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
}
