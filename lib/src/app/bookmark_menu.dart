import "dart:async";
import "dart:math";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_radio/amped_radio.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "bookmark_actions.dart";

/// The most bookmarks the main menu lists, the newest of them.
const _listed = 30;

/// Shows the user's [bookmarks] in the Media Library, which [openLibrary]
/// opens: those of the section on show, or of the first that has any. Does
/// nothing when there are none.
void showBookmarks(Bookmarks bookmarks, void Function() openLibrary) {
  if (bookmarks.all.isEmpty) return;
  LibraryView.sourceRequest.value = bookmarkSourcePrefix;
  openLibrary();
}

/// The main menu's "Bookmarks" submenu, on desktop and phone: adding what is
/// playing, editing, importing and exporting, and the newest bookmarks, to play
/// one.
NativeMenuItem bookmarksMenuItem(
  AppLocalizations localizations,
  BookmarkActions actions, {
  required void Function() onEdit,
}) {
  final all = actions.bookmarks.all;
  return NativeMenuItem(
    label: localizations.bookmarks,
    children: [
      NativeMenuItem(
        label: localizations.bookmarkAddCurrent,
        shortcut: "Ctrl+Alt+B",
        enabled: actions.canAddCurrent,
        onSelected: () => unawaited(actions.addCurrent()),
      ),
      NativeMenuItem(
        label: localizations.bookmarkPosition,
        enabled: actions.canAddPosition,
        onSelected: () => unawaited(actions.addPosition()),
      ),
      NativeMenuItem(
        label: localizations.bookmarkEdit,
        shortcut: "Ctrl+Alt+I",
        enabled: all.isNotEmpty,
        onSelected: onEdit,
      ),
      NativeMenuItem(
        label: localizations.bookmarkImport,
        onSelected: () => unawaited(actions.importBookmarks()),
      ),
      NativeMenuItem(
        label: localizations.bookmarkExport,
        enabled: all.isNotEmpty,
        onSelected: () => unawaited(actions.exportBookmarks()),
      ),
      if (all.isNotEmpty) const NativeMenuItem.separator(),
      for (final bookmark in all.skip(max(0, all.length - _listed)))
        NativeMenuItem(
          label: _label(bookmark),
          onSelected: () => unawaited(actions.open([bookmark.id], play: true)),
        ),
    ],
  );
}

String _label(Bookmark bookmark) => switch (bookmark.position) {
  null => bookmark.title,
  final position => "${bookmark.title} (${formatDuration(position)})",
};

/// What a radio station's menu offers for bookmarks.
List<NativeMenuItem> stationBookmarkItems(
  AppLocalizations localizations,
  BookmarkActions actions,
  RadioStation station,
) => [
  NativeMenuItem(
    label: LibraryMenu.bookmarkLabel(localizations, 1),
    onSelected: () =>
        unawaited(actions.addStation(station.streamUrl, station.name)),
  ),
  ...itemBookmarkItems(localizations, actions, [station.streamUrl]),
];

/// The "Bookmarks" submenu of the item at [locations], when it is one item
/// with bookmarks.
List<NativeMenuItem> itemBookmarkItems(
  AppLocalizations localizations,
  BookmarkActions actions,
  List<String> locations,
) => LibraryMenu.itemBookmarks(
  localizations,
  actions.bookmarks,
  locations,
  (id) => unawaited(actions.open([id], play: true)),
);
