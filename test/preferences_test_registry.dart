import "package:amped/src/features/preferences/preferences_registry.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_skins/amped_skins.dart";
import "package:flutter/widgets.dart";

/// A registry of the pages the tests name, each an empty box under the name
/// it has in the sidebar.
PreferencesRegistry testPreferencePages() => PreferencesRegistry()
  ..add(_page(mediaLibraryPage, "Media Library"))
  ..add(
    _page(mediaSourcesPreferences, "Media Sources"),
    under: mediaLibraryPage,
  )
  ..add(_page(skinsPreferences, "Skins"))
  ..add(
    _page(skinsInstalledPreferences, "Installed"),
    under: skinsPreferences,
  );

PreferencesPageSpec _page(PreferencesPage page, String title) =>
    PreferencesPageSpec(
      page: page,
      title: (_) => title,
      builder: (context, {required active}) => const SizedBox.shrink(),
    );
