part of "library_view.dart";

/// The covers, tiles and grids the Media Library draws its panes from.
extension on LibraryViewState {
  /// The tracks the row [name] of the split panel [panel] stands for (all the
  /// panel lists, when [name] is empty), among [all]: those of the artist or
  /// author, series or book, within what the panels before it have picked.
  List<String> _groupPaths(String panel, String name, List<TrackTags> all) {
    bool byAuthor(TrackTags t) =>
        _picks.artists.isEmpty ||
        _picks.artists.any(
          (artist) => MediaLibrary.trackIsBy(
            t,
            artist,
            parseCollaborators: _parseCollaborators,
            splitAmpersands: _splitAmpersands,
          ),
        );
    bool bySeries(TrackTags t) =>
        _picks.series.isEmpty || _picks.series.contains(t.series);
    bool named(String? value) => name.isEmpty || value == name;
    final matches = switch (panel) {
      "artists" || "authors" => (TrackTags t) => MediaLibrary.artistNames(
        t.artist,
        parseCollaborators: _parseCollaborators,
        splitAmpersands: _splitAmpersands,
      ).any(named),
      "albums" => (
        TrackTags t,
      ) => t.album != null && named(t.album) && byAuthor(t),
      "series" => (
        TrackTags t,
      ) => t.series != null && named(t.series) && byAuthor(t),
      "books" => (
        TrackTags t,
      ) => t.album != null && named(t.album) && byAuthor(t) && bySeries(t),
      _ => (TrackTags t) => false,
    };
    return [
      for (final track in all)
        if (matches(track)) track.path,
    ];
  }

  /// The tiles of the cover grid for [all]: an album of music, a book, a
  /// podcast or a show, or a movie by itself. [paths] are the tracks as
  /// listed, which the arrow keys move through.
  List<CoverItem> _coverItems(
    List<TrackTags> all,
    List<String> paths, {
    required bool books,
    required bool podcasts,
    required bool movies,
    required bool shows,
  }) {
    final l10n = _featureStrings;
    // The panel these covers are in; the covers-only layout is no panel.
    final panel = movies
        ? (_viewSettings.movieLayout == MusicLayout.coversOnly
              ? null
              : PanelKeys.movies)
        : books
        ? PanelKeys.books
        : podcasts
        ? PanelKeys.podcasts
        : null;
    final PanelArtwork? artwork = panel == null
        ? null
        : (panel: panel, shown: true);
    if (movies) {
      return [
        for (final track in all)
          CoverItem(
            key: track.path,
            title: track.title == null
                ? TrackItem.label(track)
                : _nameDisplay(track.title!),
            subtitle: "${track.year ?? ""}",
            badge: (track.progress ?? 0) >= 1 ? "✓" : null,
            coverPath: track.path,
            pick: (kind: PickKind.tracks, name: track.path),
            picked: _picks.selected.contains(track.path),
            onTap: () => _picks.selectTrack(track.path, paths),
            onPlay: () => widget.onPlay([track.path]),
            onMenu: () => _trackMenu(
              track.path,
              paths,
              (picked) => _openMenu(picked, artwork),
            ),
          ),
      ];
    }
    // Groups, in the order the tracks list them.
    final groups = <String, List<TrackTags>>{};
    String name(TrackTags t) => shows
        ? (t.artist ?? "")
        : (t.album ?? (books || podcasts ? "" : t.artist ?? ""));
    for (final track in all) {
      final key = podcasts || books || shows
          ? name(track)
          : "${track.artist}\u0000${track.album}";
      (groups[key] ??= []).add(track);
    }
    final titles = [
      for (final group in groups.values) name(group.first),
    ];
    final counts = podcasts && !books
        ? episodeCountsOf(all, _source?.completion ?? const PodcastCompletion())
        : const <String, ({int total, int unplayed})>{};
    return [
      for (final entry in groups.entries)
        () {
          final group = entry.value;
          final first = group.first;
          final title = name(first);
          final groupPaths = [for (final t in group) t.path];
          final bool picked;
          final VoidCallback tap;
          final String subtitle;
          if (shows) {
            picked = _picks.artists.contains(first.artist);
            tap = () => _picks.pickArtist(title, titles);
            subtitle = l10n.mlSeasonCount(
              {
                for (final t in group) t.album,
              }.length,
            );
          } else if (books) {
            picked = _picks.albums.contains(first.album);
            tap = () => _picks.pickAlbumOnly(title, titles);
            subtitle = _nameDisplay(first.artist ?? "");
          } else if (podcasts) {
            picked = _picks.albums.contains(first.album);
            tap = () => _picks.pickAlbum(null, title, titles);
            final count = counts[title];
            subtitle = count == null
                ? ""
                : "${count.unplayed} (${count.total})";
          } else {
            picked =
                _picks.albums.contains(first.album) &&
                (_picks.artists.isEmpty ||
                    _picks.artists.any(
                      (artist) => MediaLibrary.trackIsBy(
                        first,
                        artist,
                        parseCollaborators: _parseCollaborators,
                        splitAmpersands: _splitAmpersands,
                      ),
                    ));
            final artist = _picks.artists.length == 1
                ? _picks.artists.single
                : MediaLibrary.artistNames(
                    first.artist,
                    parseCollaborators: _parseCollaborators,
                    splitAmpersands: _splitAmpersands,
                  ).firstOrNull;
            tap = () => _picks.pickAlbum(
              artist,
              first.album ?? "",
              titles,
            );
            subtitle = _nameDisplay(first.artist ?? "");
          }
          return CoverItem(
            key: entry.key,
            title: title.isEmpty ? title : _nameDisplay(title),
            subtitle: subtitle,
            coverPath: first.path,
            pick: (
              kind: shows ? PickKind.artists : PickKind.albums,
              name: shows || books || podcasts ? title : first.album ?? "",
            ),
            picked: picked,
            onTap: tap,
            onPlay: () => widget.onPlay(groupPaths),
            onMenu: () {
              if (!picked) tap();
              _openMenu(groupPaths, artwork);
            },
          );
        }(),
    ];
  }

  /// The tiles of the shows, or of the artists, of [all]: the picture of a
  /// show or an artist, which the first of their tracks knows.
  List<CoverItem> _artistTiles(List<TrackTags> all, {required bool shows}) {
    final l10n = _featureStrings;
    final groups = <String, List<TrackTags>>{};
    final guests = !shows && _hideGuestArtists
        ? _source?.library?.guestOnlyArtists(
                splitAmpersands: _splitAmpersands,
              ) ??
              const <String>{}
        : const <String>{};
    for (final track in all) {
      for (final name in MediaLibrary.artistNames(
        track.artist,
        parseCollaborators: !shows && _parseCollaborators,
        splitAmpersands: !shows && _splitAmpersands,
      )) {
        if (guests.contains(name.toLowerCase())) continue;
        (groups[name] ??= []).add(track);
      }
    }
    final names = groups.keys.toList();
    final dates = shows ? datesOfShows(all, _viewSettings.videoSort) : null;
    if (dates != null && _viewSettings.videoSort != VideoSort.name) {
      names.sort((a, b) {
        final x = dates[a];
        final y = dates[b];
        if (x == null && y == null) return 0;
        if (x == null) return 1;
        if (y == null) return -1;
        return y.compareTo(x);
      });
    }
    return [
      for (final name in names)
        () {
          final group = groups[name]!;
          final first = group.first;
          final count = {for (final t in group) t.album}.length;
          final watched = shows && group.every((t) => (t.progress ?? 0) >= 1);
          void tap() {
            _picks.pickArtist(name, names);
            _browsePage.advance();
          }

          final picked = _picks.artists.contains(name);
          return CoverItem(
            key: "artist:$name",
            title: _nameDisplay(name),
            subtitle: shows
                ? l10n.mlSeasonCount(count)
                : l10n.mlAlbumCount(count),
            badge: watched ? "✓" : null,
            coverPath: first.path,
            imageUrl: shows ? first.showImageUrl : first.artistImageUrl,
            pick: (kind: PickKind.artists, name: name),
            picked: picked,
            onTap: tap,
            onPlay: () => widget.onPlay([for (final t in group) t.path]),
            onMenu: () {
              if (!picked) tap();
              _openMenu(
                [for (final t in group) t.path],
                (
                  panel: shows ? PanelKeys.shows : PanelKeys.musicArtists,
                  shown: true,
                ),
              );
            },
          );
        }(),
    ];
  }

  /// The tiles of the seasons, or of the albums, of [all] that belong to
  /// the shows or artists picked.
  List<CoverItem> _albumTiles(List<TrackTags> all, {required bool shows}) {
    final l10n = _featureStrings;
    final here = [
      for (final t in all)
        if (_picks.artists.isEmpty ||
            _picks.artists.any(
              (artist) => MediaLibrary.trackIsBy(
                t,
                artist,
                parseCollaborators: _parseCollaborators,
                splitAmpersands: _splitAmpersands,
              ),
            ))
          t,
    ];
    final groups = <String, List<TrackTags>>{};
    for (final t in here) {
      if (t.album == null) continue;
      (groups["${t.artist}\u0000${t.album}"] ??= []).add(t);
    }
    final titles = {for (final g in groups.values) g.first.album!}.toList();
    return [
      for (final entry in groups.entries)
        () {
          final group = entry.value;
          final first = group.first;
          final title = first.album!;
          final watched = shows && group.every((t) => (t.progress ?? 0) >= 1);
          void tap() {
            _picks.pickAlbumOnly(title, titles);
            _browsePage.advance();
          }

          final picked = _picks.albums.contains(title);
          return CoverItem(
            key: "album:${entry.key}",
            title: title.isEmpty ? title : _nameDisplay(title),
            subtitle: shows
                ? "${l10n.mlColumnEpisodes}: ${group.length}"
                : _nameDisplay(first.artist ?? ""),
            badge: watched ? "✓" : null,
            coverPath: first.path,
            imageUrl: shows ? first.seasonImageUrl : null,
            pick: (kind: PickKind.albums, name: title),
            picked: picked,
            onTap: tap,
            onPlay: () => widget.onPlay([for (final t in group) t.path]),
            onMenu: () {
              if (!picked) tap();
              _openMenu(
                [for (final t in group) t.path],
                (
                  panel: shows ? PanelKeys.seasons : PanelKeys.musicAlbums,
                  shown: true,
                ),
              );
            },
          );
        }(),
    ];
  }

  /// The tiles of the episodes in [tracks], each with its own picture.
  List<CoverItem> _episodeTiles(List<TrackTags> tracks, List<String> paths) => [
    for (final track in tracks)
      CoverItem(
        key: "episode:${track.path}",
        title: track.title == null
            ? TrackItem.label(track)
            : _nameDisplay(track.title!),
        subtitle: "S${track.discNumber ?? "?"}E${track.trackNumber ?? "?"}",
        badge: (track.progress ?? 0) >= 1 ? "✓" : null,
        coverPath: track.path,
        imageUrl: track.imageUrl,
        pick: (kind: PickKind.tracks, name: track.path),
        picked: _picks.selected.contains(track.path),
        onTap: () => _picks.selectTrack(track.path, paths),
        onPlay: () => widget.onPlay([track.path]),
        onMenu: () => _trackMenu(
          track.path,
          paths,
          (picked) => _openMenu(
            picked,
            _viewSettings.movieLayout == MusicLayout.coversOnly
                ? null
                : (panel: PanelKeys.episodes, shown: true),
          ),
        ),
      ),
  ];

  /// What the filter is on a page: what is picked, or [all].
  String _pickedOr(Set<String> picked, String all) =>
      picked.isEmpty ? all : picked.join(" · ");
}

/// The grid of covers for [items], with the scroll and keys of its panel.
class CoverGridPane extends StatelessWidget {
  const CoverGridPane({
    super.key,
    required this.host,
    required this.items,
    required this.colors,
    this.id = "covers",
    this.tileWidth = CoverGrid.defaultTileWidth,
  });

  final LayoutHost host;
  final List<CoverItem> items;
  final PlEditConfig colors;
  final String id;
  final double tileWidth;

  @override
  Widget build(BuildContext context) {
    final view = host.view;
    final panels = host.panels;
    panels.items[id] = [for (final item in items) item.title];
    panels.rows[id] = [
      for (final item in items) (selected: item.picked, pick: item.onTap),
    ];
    return PaneFocus(
      key: panels.keyOf(id),
      id: id,
      focus: panels.focus,
      onFocus: panels.focusOn,
      colors: colors,
      child: CoverGrid(
        longPressMenu: view.touch,
        items: items,
        colors: colors,
        controller: panels.scrollOf(id),
        loader: view.coverLoader,
        provider: view.coverProvider,
        tileWidth: tileWidth,
        scrollbar: (controller) => ListScrollbar(
          skin: view.skin,
          colors: colors,
          controller: controller,
        ),
      ),
    );
  }
}

/// Panes side by side, or as pages on a phone's width where [labels] are
/// given. A pane that is null (no albums) leaves out its flex and label.
class CoverColumns extends StatelessWidget {
  const CoverColumns({
    super.key,
    required this.all,
    required this.colors,
    required this.touch,
    required this.pagesKey,
    required this.pager,
    this.flex,
    this.labels,
  });

  final List<Widget?> all;
  final PlEditConfig colors;
  final bool touch;
  final GlobalKey pagesKey;
  final Pager pager;
  final List<int>? flex;
  final List<String>? labels;

  @override
  Widget build(BuildContext context) {
    final panes = [for (final pane in all) ?pane];
    final kept = [
      for (final (i, pane) in all.indexed)
        if (pane != null) i,
    ];
    final labels = this.labels;
    if (labels != null) {
      return BrowsePages(
        key: pagesKey,
        pager: pager,
        colors: colors,
        pages: panes,
        labels: [for (final i in kept) labels[i]],
      );
    }
    return PanesRow(
      colors: colors,
      panes: panes,
      flex: [for (final i in kept) flex?[i] ?? 1],
      touch: touch,
    );
  }
}

/// Panels side by side with a bar between them, sharing the width as [flex]
/// says; one above the other where the room is too narrow.
class PanesRow extends StatelessWidget {
  const PanesRow({
    super.key,
    required this.colors,
    required this.panes,
    required this.flex,
    required this.touch,
  });

  final PlEditConfig colors;
  final List<Widget> panes;
  final List<int> flex;
  final bool touch;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final stacked = box.maxWidth < LibraryViewState.stackBelow;
      final thickness = touch ? touchDividerWidth : PaneDivider.width;
      final line = ColoredBox(color: colors.normal.withAlpha(215));
      return Flex(
        direction: stacked ? Axis.vertical : Axis.horizontal,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, pane) in panes.indexed) ...[
            if (i > 0)
              stacked
                  ? SizedBox(
                      height: thickness,
                      child: Center(
                        child: SizedBox(height: dividerLine, child: line),
                      ),
                    )
                  : SizedBox(
                      width: thickness,
                      child: Center(
                        child: SizedBox(width: dividerLine, child: line),
                      ),
                    ),
            Expanded(flex: flex[i], child: pane),
          ],
        ],
      );
    },
  );
}
