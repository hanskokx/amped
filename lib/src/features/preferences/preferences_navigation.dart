import "package:amped_library/amped_library.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_skins/amped_skins.dart";
import "package:flutter/foundation.dart";

/// Where the Preferences dialog is in its page tree.
///
/// This lives outside the widget tree: DevTools' select-widget mode inserts a
/// widget inspector around the app, remounting every widget and discarding
/// local state. Keeping the current page here means it survives that.
class PreferencesNavigation extends ChangeNotifier {
  PreferencesNavigation([PreferencesPage? page])
    : _page = page ?? skinsInstalledPreferences {
    _visited.add(_page);
  }

  PreferencesPage _page;
  final Set<PreferencesPage> _visited = {};

  /// The page currently shown.
  PreferencesPage get page => _page;

  /// Whether [page] has been opened since this navigation was created.
  bool hasVisited(PreferencesPage page) => _visited.contains(page);

  RemoteSourceConfig? _sourceToEdit;
  int _sourceEdits = 0;

  /// The remote source that Media Sources opens editing, or null.
  RemoteSourceConfig? get sourceToEdit => _sourceToEdit;

  /// Counts the requests to edit a source, so a page can start over on each.
  int get sourceEdits => _sourceEdits;

  /// Shows Media Sources on the form of [source].
  void editSource(RemoteSourceConfig source) {
    _sourceToEdit = source;
    _sourceEdits++;
    select(mediaSourcesPreferences);
    notifyListeners();
  }

  /// Shows [page], remembering it for later rebuilds and dialog openings.
  void select(PreferencesPage page) {
    _visited.add(page);
    if (page == _page) return;
    _page = page;
    notifyListeners();
  }
}
