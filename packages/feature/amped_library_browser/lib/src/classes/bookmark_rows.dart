import "package:amped_library/amped_library.dart";
import "package:material_ui/material_ui.dart" show Icons;

/// What the id of a Bookmarks row starts with; the rest is the name of the
/// [BookmarkKind] it lists.
const bookmarkSourcePrefix = "bookmarks:";

/// The section each kind of bookmark is listed in.
const Map<BookmarkKind, (String, LibrarySourceKind)> _sectionOf = {
  BookmarkKind.music: ("local", LibrarySourceKind.local),
  BookmarkKind.video: (videosSectionId, LibrarySourceKind.videos),
  BookmarkKind.podcast: (podcastsSectionId, LibrarySourceKind.podcasts),
  BookmarkKind.audiobook: (audiobooksSectionId, LibrarySourceKind.audiobooks),
  BookmarkKind.radio: (radioSectionId, LibrarySourceKind.radio),
};

/// The order of the sections, for where one that is made here goes.
const _order = [
  LibrarySourceKind.local,
  LibrarySourceKind.videos,
  LibrarySourceKind.remote,
  LibrarySourceKind.podcasts,
  LibrarySourceKind.audiobooks,
  LibrarySourceKind.discs,
  LibrarySourceKind.radio,
  LibrarySourceKind.playlists,
  LibrarySourceKind.statistics,
];

/// [sections] with a row called [label] at the end of the sources of each one
/// that has bookmarks of its kind. A section that isn't there is made, with
/// only that row. Bookmarks of videos are left out unless [videos].
List<LibrarySourceSection> withBookmarkRows(
  List<LibrarySourceSection> sections,
  Bookmarks bookmarks, {
  required String label,
  required bool videos,
}) {
  final all = [...sections];
  for (final MapEntry(key: kind, value: (id, sectionKind))
      in _sectionOf.entries) {
    if (!bookmarks.has(kind) || (kind == BookmarkKind.video && !videos)) {
      continue;
    }
    final row = LibrarySource(
      id: "$bookmarkSourcePrefix${kind.name}",
      label: label,
      bookmarks: kind,
      icon: Icons.bookmark_border,
      hasMenu: true,
    );
    // By kind: the phone's own music has a section with an id of its own.
    final at = all.indexWhere((section) => section.kind == sectionKind);
    if (at >= 0) {
      final section = all[at];
      all[at] = LibrarySourceSection(
        id: section.id,
        kind: section.kind,
        label: section.label,
        sources: [...section.sources, row],
        actions: section.actions,
      );
      continue;
    }
    final rank = _order.indexOf(sectionKind);
    final before = all.indexWhere((s) => _order.indexOf(s.kind) > rank);
    all.insert(
      before < 0 ? all.length : before,
      LibrarySourceSection(id: id, kind: sectionKind, sources: [row]),
    );
  }
  return all;
}

/// The id of the Bookmarks row of the section with the source [sourceId], or
/// of the first section that has one; null when none has.
String? bookmarkRowNear(List<LibrarySourceSection> sections, String sourceId) {
  String? first;
  for (final section in sections) {
    final row = section.sources
        .where((source) => source.bookmarks != null)
        .firstOrNull;
    if (row == null) continue;
    if (section.sources.any((source) => source.id == sourceId)) return row.id;
    first ??= row.id;
  }
  return first;
}

/// A row of a list of bookmarks: a bookmark, or the name of the folder that
/// those after it are in.
typedef BookmarkListRow = ({BookmarkFolder? folder, Bookmark? bookmark});

/// The bookmarks of [kind] as they are listed, newest last: those in no folder,
/// then each folder with its own.
List<BookmarkListRow> bookmarkListRows(Bookmarks bookmarks, BookmarkKind kind) {
  final all = bookmarks.of(kind);
  final folders = bookmarks.foldersOf(kind);
  final known = {for (final folder in folders) folder.id};
  return [
    for (final bookmark in all)
      if (!known.contains(bookmark.folderId))
        (folder: null, bookmark: bookmark),
    for (final folder in folders) ...[
      (folder: folder, bookmark: null),
      for (final bookmark in all)
        if (bookmark.folderId == folder.id) (folder: null, bookmark: bookmark),
    ],
  ];
}
