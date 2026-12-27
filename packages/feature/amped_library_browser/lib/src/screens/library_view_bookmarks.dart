import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;
import "package:window_dock/window_dock.dart";

import "../classes/bookmark_rows.dart";
import "../generated/library_browser_localizations.dart";
import "../widgets/empty_space_menu.dart";
import "../widgets/select_area.dart";
import "library_view_chrome.dart";
import "library_view_compact.dart" show deviceDate;
import "library_view_controls.dart";
import "library_view_layouts.dart";
import "library_view_podcast.dart" show libraryHeaderHeight;
import "library_view_touch.dart";
import "library_view_tracks.dart";

/// The bookmarks of one [kind], those in a folder under its name. They are
/// picked by their ids, as tracks are by their paths.
class BookmarksBody extends StatelessWidget {
  const BookmarksBody({super.key, required this.host, required this.kind});

  final LayoutHost host;
  final BookmarkKind kind;

  @override
  Widget build(BuildContext context) {
    final view = host.view;
    final colors = view.colors;
    final l10n = LibraryBrowserLocalizations.of(context);
    final rows = switch (view.bookmarks) {
      final bookmarks? => bookmarkListRows(bookmarks, kind),
      null => const <BookmarkListRow>[],
    };
    final ids = [
      for (final row in rows)
        if (row.bookmark case final bookmark?) "${bookmark.id}",
    ];
    host.navPaths = ids;
    host.panels.names = const ["tracks"];
    host.panels.focus = "tracks";
    final shown = ids.toSet();
    if (!shown.containsAll(host.picks.selected)) {
      host.picks.selected = host.picks.selected.intersection(shown);
    }
    final selected = host.picks.selected;
    void open(Iterable<String> ids, {required bool play}) =>
        view.onOpenBookmarks?.call([
          for (final id in ids) int.parse(id),
        ], play: play);
    final target = selected.isEmpty ? ids : ids.where(selected.contains);
    final touch = Touch.maybeOf(context);
    return Column(
      children: [
        if (touch == null)
          SizedBox(
            height: libraryHeaderHeight,
            child: Padding(
              padding: const EdgeInsets.only(right: SkinScrollbar.width),
              child: _Cells(
                color: colors.normal,
                title: l10n.mlColumnTitle,
                artist: l10n.mlColumnArtist,
                position: l10n.mlColumnPosition,
                added: l10n.mlColumnAdded,
                note: l10n.mlColumnNote,
              ),
            ),
          ),
        Expanded(
          child: EmptySpaceMenu(
            show: view.onShowChoices,
            touch: touch != null,
            items: [
              if (view.onNewBookmarkFolder case final create?)
                NativeMenuItem(
                  label: l10n.mlMenuNewFolder,
                  onSelected: () => create(kind),
                ),
            ],
            child: SkinList(
              skin: view.skin,
              colors: colors,
              controller: host.bookmarkScroll,
              itemCount: rows.length,
              picks: [
                for (final row in rows)
                  if (row.bookmark case final bookmark?)
                    (kind: PickKind.tracks, name: "${bookmark.id}")
                  else
                    null,
              ],
              itemBuilder: (context, i) {
                final (:folder, :bookmark) = rows[i];
                if (folder != null) {
                  return _FolderRow(
                    key: ValueKey("bookmark-folder:${folder.id}"),
                    folder: folder,
                    colors: colors,
                    onMenu: () => view.onBookmarkFolderMenu?.call(folder.id),
                  );
                }
                final id = "${bookmark!.id}";
                return _BookmarkRow(
                  key: ValueKey("bookmark:$id"),
                  bookmark: bookmark,
                  colors: colors,
                  selected: selected.contains(id),
                  onSelect: () => host.picks.selectTrack(id, ids),
                  onPlay: () => open([id], play: true),
                  onMenu: () => host.trackMenu(
                    id,
                    ids,
                    (picked) => view.onBookmarkMenu?.call([
                      for (final id in picked) int.parse(id),
                    ]),
                  ),
                );
              },
            ),
          ),
        ),
        StatusRow(
          localizations: view.localizations,
          buttonBuilder: view.buttonBuilder,
          colors: colors,
          status: Text(
            l10n.mlBookmarkCount(
              selected.isEmpty ? ids.length : selected.length,
            ),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
          playLabel: view.localizations.play,
          addLabel: l10n.mlAddMediaButton,
          onAdd: view.onAddMedia,
          enqueueLabel: l10n.mlEnqueue,
          enabled: target.isNotEmpty,
          selected: selected.length,
          onPlay: () => open(target, play: true),
          onEnqueue: () => open(target, play: false),
        ),
      ],
    );
  }
}

/// The name of a folder, over its bookmarks.
class _FolderRow extends StatelessWidget {
  const _FolderRow({
    super.key,
    required this.folder,
    required this.colors,
    required this.onMenu,
  });

  final BookmarkFolder folder;
  final PlEditConfig colors;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final large = Touch.maybeOf(context)?.compact ?? false;
    return Tap(
      behavior: HitTestBehavior.opaque,
      onSecondaryTap: onMenu,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: large ? 8 : 3),
        child: Row(
          children: [
            PlatformGlyph(
              Icons.folder_outlined,
              size: large ? 20 : sourceIconSize,
              color: colors.normal,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: _Line(
                folder.name,
                color: colors.normal,
                size: large ? 14 : 11,
                bold: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookmarkRow extends StatelessWidget {
  const _BookmarkRow({
    super.key,
    required this.bookmark,
    required this.colors,
    required this.selected,
    required this.onSelect,
    required this.onPlay,
    required this.onMenu,
  });

  final Bookmark bookmark;
  final PlEditConfig colors;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onPlay;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final color = selected ? colors.current : colors.normal;
    final touch = Touch.maybeOf(context);
    final artist = bookmark.artist ?? "";
    final position = TrackItem.time(bookmark.position);
    final added = deviceDate(context, bookmark.added);
    // A row is one line high.
    final note = bookmark.note.trim().replaceAll(RegExp(r"\s+"), " ");
    return Tap(
      behavior: HitTestBehavior.opaque,
      onTap: onSelect,
      onDoubleTap: onPlay,
      onSecondaryTap: onMenu,
      child: ColoredBox(
        color: selected ? colors.selectedBg : colors.normalBg,
        child: touch != null && touch.compact
            ? _TwoLines(
                color: color,
                checked: touch.selecting ? selected : null,
                title: bookmark.title,
                position: position,
                about: [artist, note].where((s) => s.isNotEmpty).join(" · "),
                added: added,
              )
            : _Cells(
                color: color,
                title: bookmark.title,
                artist: artist,
                position: position,
                added: added,
                note: note,
              ),
      ),
    );
  }
}

/// The columns of a bookmark, or their headings.
class _Cells extends StatelessWidget {
  const _Cells({
    required this.color,
    required this.title,
    required this.artist,
    required this.position,
    required this.added,
    required this.note,
  });

  final Color color;
  final String title;
  final String artist;
  final String position;
  final String added;
  final String note;

  /// Narrower than this, only the title and the position have room.
  static const double _allFrom = 400;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final all = box.maxWidth >= _allFrom;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Row(
          children: [
            Expanded(flex: 3, child: _Line(title, color: color)),
            const SizedBox(width: 6),
            if (all) ...[
              Expanded(flex: 2, child: _Line(artist, color: color)),
              const SizedBox(width: 6),
            ],
            SizedBox(width: 56, child: _Line(position, color: color)),
            if (all) ...[
              const SizedBox(width: 6),
              SizedBox(
                width: publishedWidth,
                child: _Line(added, color: color),
              ),
              const SizedBox(width: 6),
              Expanded(flex: 2, child: _Line(note, color: color)),
            ],
          ],
        ),
      );
    },
  );
}

/// A bookmark on a phone: its title and position, over what else is known.
class _TwoLines extends StatelessWidget {
  const _TwoLines({
    required this.color,
    required this.checked,
    required this.title,
    required this.position,
    required this.about,
    required this.added,
  });

  final Color color;

  /// Whether it is selected, while selecting several; null otherwise.
  final bool? checked;
  final String title;
  final String position;
  final String about;
  final String added;

  @override
  Widget build(BuildContext context) {
    final dim = color.withAlpha(180);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          if (checked case final checked?) ...[
            ExcludeSemantics(
              child: PlatformGlyph(
                checked ? Icons.check_box : Icons.check_box_outline_blank,
                size: 24,
                color: color,
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _Line(title, color: color, size: 14, bold: true),
                    ),
                    const SizedBox(width: 8),
                    _Line(position, color: color, size: 12),
                  ],
                ),
                Row(
                  children: [
                    Expanded(child: _Line(about, color: dim, size: 12)),
                    const SizedBox(width: 8),
                    _Line(added, color: dim, size: 12),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(
    this.text, {
    required this.color,
    this.size = 11,
    this.bold = false,
  });

  final String text;
  final Color color;
  final double size;
  final bool bold;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: color,
      fontSize: size,
      fontWeight: bold ? FontWeight.bold : null,
    ),
  );
}
