import "package:amped_l10n/amped_l10n.dart";

/// The pages of the Preferences dialog, in the order they appear in its tree.
enum PreferencesPage {
  notifications,
  mediaLibrary,
  mediaSources,
  video,
  playback,
  systemTray,
  skins,
  skinsInstalled,
  skinsOnline,
  visualization,
  updates,
}

/// The label and tree depth of a [PreferencesPage].
extension PreferencesPageX on PreferencesPage {
  /// The localized name shown for this page in the sidebar.
  String label(AppLocalizations localizations) => switch (this) {
    PreferencesPage.notifications => localizations.notifications,
    PreferencesPage.mediaLibrary => localizations.mediaLibraryPreferences,
    PreferencesPage.mediaSources => localizations.libraryMediaSources,
    PreferencesPage.video => localizations.video,
    PreferencesPage.playback => localizations.playbackPreferences,
    PreferencesPage.systemTray => localizations.systemTrayPreferences,
    PreferencesPage.skins => localizations.skins,
    PreferencesPage.skinsInstalled => localizations.skinsInstalled,
    PreferencesPage.skinsOnline => localizations.skinsOnline,
    PreferencesPage.visualization => localizations.visualizers,
    PreferencesPage.updates => localizations.updatePreferences,
  };

  /// The indentation level in the sidebar: one for the children of Skins
  /// and of Media Library, zero for everything else.
  int get depth => switch (this) {
    PreferencesPage.mediaSources ||
    PreferencesPage.skinsInstalled ||
    PreferencesPage.skinsOnline => 1,
    _ => 0,
  };
}
