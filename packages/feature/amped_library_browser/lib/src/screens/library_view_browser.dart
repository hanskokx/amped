import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart" show SourceLocation;
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/foundation.dart" show mapEquals;
import "package:flutter/widgets.dart";

import "../generated/library_browser_localizations.dart";
import "../widgets/select_area.dart";
import "library_view_chrome.dart";
import "library_view_controls.dart";
import "library_view_touch.dart";

class SourceTree extends StatelessWidget {
  const SourceTree({
    super.key,
    required this.skin,
    required this.colors,
    required this.localizations,
    required this.sections,
    required this.collapsed,
    required this.selectedId,
    required this.onSection,
    required this.onSource,
    required this.sourceMenu,
    required this.onDrop,
    this.onSectionMenu,
  });

  final ClassicSkinData? skin;
  final PlEditConfig colors;

  /// The app's receiver: the section headings go through [sectionHeading],
  /// which takes it; the feature's own strings are looked up from the
  /// context.
  final AppLocalizations localizations;
  final List<LibrarySourceSection> sections;
  final Set<String> collapsed;
  final String selectedId;
  final ValueChanged<String> onSection;
  final ValueChanged<String> onSource;

  /// A right click on a section's heading.
  final ValueChanged<LibrarySourceKind>? onSectionMenu;

  /// What opens a source's menu, if it has one.
  final VoidCallback? Function(LibrarySource source) sourceMenu;

  /// Tracks dropped on a playlist's row.
  final void Function(LibrarySource source, TrackDrag drag) onDrop;

  /// Which drags [source]'s row takes; null where it takes none. A playlist
  /// does not take its own tracks, which would only copy them, and one that a
  /// server keeps takes only that server's.
  static bool Function(TrackDrag drag)? acceptorOf(LibrarySource source) {
    if (source.playlistId case final id?) {
      return (drag) => drag.playlistId != id;
    }
    final served = source.serverPlaylist;
    if (served == null || !served.editable) return null;
    return (drag) =>
        drag.from != source.id &&
        drag.paths.any(
          (path) => SourceLocation.parse(path)?.sourceId == served.sourceId,
        );
  }

  @override
  Widget build(BuildContext context) {
    final rows = <BrowserRow>[
      for (final section in sections) ...[
        BrowserRow(
          sectionHeading(localizations, section),
          0,
          false,
          () => onSection(section.id),
          onSecondaryTap: switch (onSectionMenu) {
            final menu? => () => menu(section.kind),
            null => null,
          },
          expanded: !collapsed.contains(section.id),
          icon: sectionIcon(section.kind),
        ),
        if (!collapsed.contains(section.id))
          if (section.sources.isEmpty && section.actions.isEmpty)
            BrowserRow(
              LibraryBrowserLocalizations.of(context).mlSectionNoSources,
              1,
              false,
              () {},
              inset: textInset,
            )
          else ...[
            for (final source in section.sources)
              BrowserRow(
                source.label,
                1,
                source.id == selectedId,
                () => onSource(source.id),
                onSecondaryTap: sourceMenu(source),
                work: source.work,
                icon: source.icon,
                logo: source.type,
                inset: source.icon != null || source.type != null
                    ? iconInset
                    : textInset,
                acceptsDrag: acceptorOf(source),
                onDrop: (drag) => onDrop(source, drag),
              ),
            for (final action in section.actions)
              BrowserRow(
                action.label,
                1,
                false,
                action.onTap,
                inset: textInset,
                acceptsDrag: action.onDrop == null ? null : (_) => true,
                onDrop: (drag) => action.onDrop?.call(drag.paths),
              ),
          ],
      ],
    ];
    return SkinList(
      skin: skin,
      colors: colors,
      itemCount: rows.length,
      itemBuilder: (context, i) => BrowserItem(row: rows[i], colors: colors),
    );
  }
}

String _same(String name) => name;

/// The artists, each followed by its albums when picked.
class BrowserList extends StatelessWidget {
  const BrowserList({
    super.key,
    required this.controller,
    required this.onRows,
    required this.skin,
    required this.colors,
    required this.allArtists,
    required this.allAlbums,
    required this.library,
    required this.query,
    required this.parseCollaborators,
    required this.splitAmpersands,
    required this.hideGuestArtists,
    required this.artists,
    required this.albums,
    required this.onAll,
    required this.onArtist,
    required this.onAlbum,
    required this.onArtistMenu,
    required this.onAlbumMenu,
    this.display = _same,
  });

  final ScrollController controller;

  /// Told the rows listed, in order, each time they are.
  final ValueChanged<List<BrowserRow>> onRows;
  final ClassicSkinData? skin;
  final PlEditConfig colors;
  final String allArtists;
  final String allAlbums;
  final MediaLibrary library;
  final String query;
  final bool parseCollaborators;
  final bool splitAmpersands;

  /// Whether the guest-only artists are left out of the artists listed.
  final bool hideGuestArtists;

  /// How artist and album names are shown.
  final String Function(String name) display;
  final Set<String> artists;
  final Set<String> albums;
  final VoidCallback onAll;

  /// Called with the artist clicked and every artist listed, in order.
  final void Function(String artist, List<String> listed) onArtist;

  /// Called with the artist the album is listed under (none under "All
  /// Artists"), the album, and every album listed, in order.
  final void Function(String? artist, String album, List<String> listed)
  onAlbum;

  /// Right-click on an artist, or on an album (with the artist it is listed
  /// under, none under "All Artists"): the menu for all of its tracks.
  final void Function(String artist) onArtistMenu;
  final void Function(String? artist, String album) onAlbumMenu;

  @override
  Widget build(BuildContext context) {
    final names = library.artistsMatching(
      query,
      parseCollaborators: parseCollaborators,
      splitAmpersands: splitAmpersands,
      hideGuestOnly: hideGuestArtists,
    );
    // The albums shown, in order: under each picked artist, or all of them
    // after the artists when none is.
    final listed = <String>[
      for (final name in names)
        if (artists.contains(name))
          ...library.albums(
            artist: name,
            query: query,
            parseCollaborators: parseCollaborators,
            splitAmpersands: splitAmpersands,
          ),
      if (artists.isEmpty)
        ...library.albums(
          query: query,
          parseCollaborators: parseCollaborators,
          splitAmpersands: splitAmpersands,
        ),
    ];
    final rows = <BrowserRow>[
      BrowserRow(allArtists, 0, artists.isEmpty && albums.isEmpty, onAll),
      for (final name in names) ...[
        BrowserRow(
          display(name),
          0,
          artists.contains(name),
          () => onArtist(name, names),
          pick: (kind: PickKind.artists, name: name),
          // Picks the artist (when it is not picked) and opens the menu.
          onSecondaryTap: () {
            if (!artists.contains(name)) onArtist(name, names);
            onArtistMenu(name);
          },
        ),
        if (artists.contains(name))
          for (final title in library.albums(
            artist: name,
            query: query,
            parseCollaborators: parseCollaborators,
            splitAmpersands: splitAmpersands,
          ))
            BrowserRow(
              display(title),
              1,
              albums.contains(title),
              () => onAlbum(name, title, listed),
              pick: (kind: PickKind.albums, name: title),
              onSecondaryTap: () {
                if (!albums.contains(title)) onAlbum(name, title, listed);
                onAlbumMenu(name, title);
              },
            ),
      ],
      if (artists.isEmpty)
        for (final title in library.albums(
          query: query,
          parseCollaborators: parseCollaborators,
          splitAmpersands: splitAmpersands,
        ))
          BrowserRow(
            display(title),
            1,
            albums.contains(title),
            () => onAlbum(null, title, listed),
            pick: (kind: PickKind.albums, name: title),
            onSecondaryTap: () {
              if (!albums.contains(title)) onAlbum(null, title, listed);
              onAlbumMenu(null, title);
            },
          ),
    ];
    onRows(rows);
    return SkinList(
      skin: skin,
      colors: colors,
      controller: controller,
      itemCount: rows.length,
      picks: [for (final row in rows) row.pick],
      itemBuilder: (context, i) => BrowserItem(row: rows[i], colors: colors),
    );
  }
}

class BrowserRow {
  const BrowserRow(
    this.text,
    this.indent,
    this.selected,
    this.onTap, {
    this.onSecondaryTap,
    this.acceptsDrag,
    this.onDrop,
    this.trailing,
    this.bold = false,
    this.expanded,
    this.icon,
    this.logo,
    this.inset,
    this.leading,
    this.work,
    this.pick,
  });

  /// What the row stands for, for a box drawn over it.
  final BoxPick? pick;

  /// What is being done for the source the row is of, shown as a bar along its
  /// foot and its label at the end.
  final SourceWork? work;

  final String text;

  /// A picture before the text, such as a cover.
  final Widget? leading;

  /// How far in the row starts, in place of [indent]'s.
  final double? inset;

  /// What stands for the row, before its text.
  final IconData? icon;

  /// The kind of server a source is of, whose logo stands for it (in place of
  /// [icon]).
  final RemoteSourceType? logo;

  /// For the heading of a section: whether it is open, shown by a triangle.
  final bool? expanded;

  /// Whether the text is bold, to set the row apart from the others.
  final bool bold;

  /// Text at the right edge of the row, such as a count.
  final ({String strong, String rest})? trailing;
  final int indent;
  final bool selected;
  final VoidCallback onTap;

  /// Right-click, if the row has a menu.
  final VoidCallback? onSecondaryTap;

  /// Whether the row takes this drag; null for a row that takes none.
  final bool Function(TrackDrag drag)? acceptsDrag;

  /// Tracks dropped on the row.
  final void Function(TrackDrag drag)? onDrop;
}

/// What is dragged out of a track list: the files, what to call the first of
/// them while they are dragged, and for a saved playlist, which playlist and
/// which of its entries they are.
class TrackDrag {
  const TrackDrag(
    this.paths, {
    this.playlistId,
    this.indices = const [],
    this.labels = const [],
    this.from,
  });

  /// The id of the source whose list they are dragged out of, where that
  /// matters to what takes them.
  final String? from;

  final List<String> paths;

  /// The names of the first few, the row dragged by first.
  final List<String> labels;
  final int? playlistId;
  final List<int> indices;
}

class BrowserItem extends StatelessWidget {
  const BrowserItem({super.key, required this.row, required this.colors});

  final BrowserRow row;
  final PlEditConfig colors;

  @override
  Widget build(BuildContext context) {
    final accepts = row.acceptsDrag;
    return DragTarget<TrackDrag>(
      onWillAcceptWithDetails: (details) =>
          accepts != null && accepts(details.data),
      onAcceptWithDetails: (details) => row.onDrop?.call(details.data),
      builder: (context, candidates, _) {
        final hovered = candidates.isNotEmpty;
        final highlight = row.selected || hovered;
        return Tap(
          behavior: HitTestBehavior.opaque,
          onTap: row.onTap,
          onSecondaryTap: row.onSecondaryTap,
          child: WorkBar(
            work: row.work,
            color: colors.current,
            child: ColoredBox(
              color: highlight ? colors.selectedBg : colors.normalBg,
              child: Padding(
                padding: EdgeInsets.only(
                  left: row.inset ?? 3.0 + row.indent * 8,
                ),
                child: Row(
                  children: [
                    if (row.expanded case final open?)
                      Disclosure(
                        open: open,
                        color: highlight ? colors.current : colors.normal,
                      ),
                    if (row.logo != null || row.icon != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 5),
                        child: SizedBox(
                          width: sourceIconSize,
                          height: sourceIconSize,
                          child: Center(
                            child: switch (row.logo) {
                              final type? => SourceTypeLogo(
                                type,
                                width: sourceIconSize - 2,
                                textColor: highlight
                                    ? colors.current
                                    : colors.normal,
                                iconColor: highlight
                                    ? colors.current
                                    : colors.normal,
                              ),
                              null => PlatformGlyph(
                                row.icon,
                                size: sourceIconSize,
                                color: highlight
                                    ? colors.current
                                    : colors.normal,
                              ),
                            },
                          ),
                        ),
                      ),
                    if (row.leading case final leading?)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: leading,
                      ),
                    Expanded(
                      child: Text(
                        row.text,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: highlight ? colors.current : colors.normal,
                          fontSize: 11,
                          fontWeight: row.bold ? FontWeight.bold : null,
                        ),
                      ),
                    ),
                    if (row.work case final work?)
                      Padding(
                        padding: const EdgeInsets.only(left: 4, right: 3),
                        child: Text(
                          work.label,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: colors.current,
                            fontSize: 10,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    if (row.trailing case final trailing?)
                      Padding(
                        padding: const EdgeInsets.only(left: 4, right: 3),
                        // The number of new episodes in bold, then the total.
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: trailing.strong,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              TextSpan(text: trailing.rest),
                            ],
                          ),
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: highlight ? colors.current : colors.normal,
                            fontSize: 11,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// [child] with a thin bar along its foot that fills as far as [work] is,
/// for the row of a source or track that something is being done to.
class WorkBar extends StatelessWidget {
  const WorkBar({
    super.key,
    required this.work,
    required this.color,
    required this.child,
  });

  final SourceWork? work;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final shown = work;
    if (shown == null) return child;
    return Stack(
      children: [
        child,
        if (shown.fraction case final fraction?)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: fraction.clamp(0.0, 1.0),
                child: ColoredBox(color: color, child: const SizedBox.expand()),
              ),
            ),
          ),
      ],
    );
  }
}

/// What is being done to tracks of the library (a disc being ripped), by
/// path, for their rows to show. Rows outside one show nothing.
class RowWorkScope extends InheritedWidget {
  const RowWorkScope({super.key, required this.work, required super.child});

  final Map<String, SourceWork> work;

  /// The work on the track at [path], or null.
  static SourceWork? of(BuildContext context, String path) =>
      context.dependOnInheritedWidgetOfExactType<RowWorkScope>()?.work[path];

  @override
  bool updateShouldNotify(RowWorkScope old) => !mapEquals(work, old.work);
}
