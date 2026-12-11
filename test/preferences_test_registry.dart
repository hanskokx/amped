import "package:amped/src/features/preferences/preferences_registry.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_skins/amped_skins.dart";
import "package:flutter/widgets.dart";

/// A registry of the pages the tests name, each an empty box under the name
/// it has in the sidebar.
PreferencesRegistry testPreferencePages() => PreferencesRegistry()
  ..add(_page(mediaLibraryPreferences, "Media Library"))
  ..add(
    _page(mediaSourcesPreferences, "Media Sources"),
    under: mediaLibraryPreferences,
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
