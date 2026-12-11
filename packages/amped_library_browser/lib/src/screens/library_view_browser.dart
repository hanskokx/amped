part of "library_view.dart";

class _SourceTree extends StatelessWidget {
  const _SourceTree({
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
  });

  final ClassicSkinData? skin;
  final PlEditConfig colors;
  final AppLocalizations localizations;
  final List<LibrarySourceSection> sections;
  final Set<String> collapsed;
  final String selectedId;
  final ValueChanged<String> onSection;
  final ValueChanged<String> onSource;

  /// What opens a source's menu, if it has one.
  final VoidCallback? Function(LibrarySource source) sourceMenu;

  /// Tracks dropped on a playlist's row.
  final void Function(LibrarySource source, _TrackDrag drag) onDrop;

  @override
  Widget build(BuildContext context) {
    final rows = <_BrowserRow>[
      for (final section in sections) ...[
        _BrowserRow(
          _sectionHeading(localizations, section),
          0,
          false,
          () => onSection(section.id),
          expanded: !collapsed.contains(section.id),
          icon: _sectionIcon(section.kind),
        ),
        if (!collapsed.contains(section.id))
          if (section.sources.isEmpty && section.actions.isEmpty)
            _BrowserRow(
              localizations.mlSectionNoSources,
              1,
              false,
              () {},
              inset: _textInset,
            )
          else ...[
            for (final source in section.sources)
              _BrowserRow(
                source.label,
                1,
                source.id == selectedId,
                () => onSource(source.id),
                onSecondaryTap: sourceMenu(source),
                icon: source.icon,
                logo: source.type,
                inset: source.icon != null || source.type != null
                    ? _iconInset
                    : _textInset,
                // Dropping a playlist's own entries on it would only copy them.
                acceptsDrag: source.playlistId == null
                    ? null
                    : (drag) => drag.playlistId != source.playlistId,
                onDrop: (drag) => onDrop(source, drag),
              ),
            for (final action in section.actions)
              _BrowserRow(
                action.label,
                1,
                false,
                action.onTap,
                inset: _textInset,
              ),
          ],
      ],
    ];
    return _SkinList(
      skin: skin,
      colors: colors,
      itemCount: rows.length,
      itemBuilder: (context, i) => _BrowserItem(row: rows[i], colors: colors),
    );
  }
}

/// The artists, each followed by its albums when picked.
class _BrowserList extends StatelessWidget {
  const _BrowserList({
    required this.controller,
    required this.onRows,
    required this.skin,
    required this.colors,
    required this.allArtists,
    required this.allAlbums,
    required this.library,
    required this.query,
    required this.artists,
    required this.albums,
    required this.onAll,
    required this.onArtist,
    required this.onAlbum,
    required this.onArtistMenu,
    required this.onAlbumMenu,
  });

  final ScrollController controller;

  /// Told the rows listed, in order, each time they are.
  final ValueChanged<List<_BrowserRow>> onRows;
  final ClassicSkinData? skin;
  final PlEditConfig colors;
  final String allArtists;
  final String allAlbums;
  final MediaLibrary library;
  final String query;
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
    final names = library.artistsMatching(query);
    // The albums shown, in order: under each picked artist, or all of them
    // after the artists when none is.
    final listed = <String>[
      for (final name in names)
        if (artists.contains(name))
          ...library.albums(artist: name, query: query),
      if (artists.isEmpty) ...library.albums(query: query),
    ];
    final rows = <_BrowserRow>[
      _BrowserRow(allArtists, 0, artists.isEmpty && albums.isEmpty, onAll),
      for (final name in names) ...[
        _BrowserRow(
          name,
          0,
          artists.contains(name),
          () => onArtist(name, names),
          // Picks the artist (when it is not picked) and opens the menu.
          onSecondaryTap: () {
            if (!artists.contains(name)) onArtist(name, names);
            onArtistMenu(name);
          },
        ),
        if (artists.contains(name))
          for (final title in library.albums(artist: name, query: query))
            _BrowserRow(
              title,
              1,
              albums.contains(title),
              () => onAlbum(name, title, listed),
              onSecondaryTap: () {
                if (!albums.contains(title)) onAlbum(name, title, listed);
                onAlbumMenu(name, title);
              },
            ),
      ],
      if (artists.isEmpty)
        for (final title in library.albums(query: query))
          _BrowserRow(
            title,
            1,
            albums.contains(title),
            () => onAlbum(null, title, listed),
            onSecondaryTap: () {
              if (!albums.contains(title)) onAlbum(null, title, listed);
              onAlbumMenu(null, title);
            },
          ),
    ];
    onRows(rows);
    return _SkinList(
      skin: skin,
      colors: colors,
      controller: controller,
      itemCount: rows.length,
      itemBuilder: (context, i) => _BrowserItem(row: rows[i], colors: colors),
    );
  }
}

class _BrowserRow {
  const _BrowserRow(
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
  });

  final String text;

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
  final bool Function(_TrackDrag drag)? acceptsDrag;

  /// Tracks dropped on the row.
  final void Function(_TrackDrag drag)? onDrop;
}

/// What is dragged out of a track list: the files, and for a saved
/// playlist, which playlist and which of its entries they are.
class _TrackDrag {
  const _TrackDrag(this.paths, {this.playlistId, this.indices = const []});

  final List<String> paths;
  final int? playlistId;
  final List<int> indices;
}

class _BrowserItem extends StatelessWidget {
  const _BrowserItem({required this.row, required this.colors});

  final _BrowserRow row;
  final PlEditConfig colors;

  @override
  Widget build(BuildContext context) {
    final accepts = row.acceptsDrag;
    return DragTarget<_TrackDrag>(
      onWillAcceptWithDetails: (details) =>
          accepts != null && accepts(details.data),
      onAcceptWithDetails: (details) => row.onDrop?.call(details.data),
      builder: (context, candidates, _) {
        final hovered = candidates.isNotEmpty;
        final highlight = row.selected || hovered;
        return _Tap(
          behavior: HitTestBehavior.opaque,
          onTap: row.onTap,
          onSecondaryTap: row.onSecondaryTap,
          child: ColoredBox(
            color: highlight ? colors.selectedBg : colors.normalBg,
            child: Padding(
              padding: EdgeInsets.only(left: row.inset ?? 3.0 + row.indent * 8),
              child: Row(
                children: [
                  if (row.expanded case final open?)
                    _Disclosure(
                      open: open,
                      color: highlight ? colors.current : colors.normal,
                    ),
                  if (row.logo != null || row.icon != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: SizedBox(
                        width: _sourceIconSize,
                        height: _sourceIconSize,
                        child: Center(
                          child: switch (row.logo) {
                            final type? => SourceTypeLogo(
                              type,
                              width: _sourceIconSize - 2,
                              textColor: highlight
                                  ? colors.current
                                  : colors.normal,
                              iconColor: highlight
                                  ? colors.current
                                  : colors.normal,
                            ),
                            null => Icon(
                              row.icon,
                              size: _sourceIconSize,
                              color: highlight ? colors.current : colors.normal,
                            ),
                          },
                        ),
                      ),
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
        );
      },
    );
  }
}
