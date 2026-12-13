import "package:amped_preferences/amped_preferences.dart";

/// The pages of the Preferences dialog, in the order of its tree. A feature
/// contributes a [PreferencesPageSpec]; the app registers each where it
/// belongs, and nothing here knows any page by name.
class PreferencesRegistry {
  final List<PreferencesPageSpec> _specs = [];
  final Map<PreferencesPage, PreferencesPage?> _parents = {};

  /// Adds [spec] after the pages already registered, which is its place in
  /// the tree. A page given [under] is shown indented beneath that page,
  /// which has to be registered first.
  void add(PreferencesPageSpec spec, {PreferencesPage? under}) {
    assert(
      !_parents.containsKey(spec.page),
      "${spec.page} is registered twice.",
    );
    assert(
      under == null || _parents.containsKey(under),
      "$under has to be registered before the pages under it.",
    );
    _specs.add(spec);
    _parents[spec.page] = under;
  }

  /// The pages, in the order they appear.
  List<PreferencesPageSpec> get pages => List.unmodifiable(_specs);

  /// Whether [page] is registered.
  bool contains(PreferencesPage page) => _parents.containsKey(page);

  /// Where [page] is in the order.
  int indexOf(PreferencesPage page) =>
      _specs.indexWhere((spec) => spec.page == page);

  /// How far [page] is indented in the sidebar: 0 at the top, 1 under a page.
  int depthOf(PreferencesPage page) => _parents[page] == null ? 0 : 1;
}
