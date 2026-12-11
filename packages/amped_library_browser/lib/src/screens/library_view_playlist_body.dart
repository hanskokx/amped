part of "library_view.dart";

/// What the Media Library shows for a saved playlist and for a list of the
/// most played, newest or the like.
extension on _LibraryViewState {
  /// The tracks of a saved [playlist], in the frame of the source's view.
  Widget _playlistBody(
    BuildContext context, {
    required SavedPlaylist playlist,
    required Widget Function(Widget content) frame,
  }) {
    final colors = widget.colors;
    final tracks = [
      for (final item in playlist.items)
        widget.library.tagsOf(item.location) ??
            TrackTags(
              item.location,
              title: item.title,
              duration: item.duration,
            ),
    ];
    final paths = [
      for (final item in playlist.items) item.location,
    ];
    _navPaths = paths;
    _panels.names = const ["tracks"];
    _panels.focus = "tracks";
    final shown = paths.toSet();
    if (!shown.containsAll(_picks.selected)) {
      _picks.selected = _picks.selected.intersection(shown);
    }
    final target = _picks.selected.isEmpty
        ? paths
        : [
            for (final path in paths)
              if (_picks.selected.contains(path)) path,
          ];
    return frame(
      Column(
        children: [
          Expanded(
            child: _TrackList(
              controller: _playlistScroll,
              skin: widget.skin,
              tracks: tracks,
              colors: colors,
              selected: _picks.selected,
              onSelect: (path) => _picks.selectTrack(path, paths),
              onPlay: (path) => widget.onPlay([path]),
              onContextMenu: (path) {
                final show = widget.onPlaylistTrackMenu;
                if (!widget.touch || show == null) {
                  widget.onPlaylistMenu?.call(playlist.id);
                  return;
                }
                _trackMenu(
                  path,
                  paths,
                  (picked) => show(playlist.id, [
                    for (final (i, item) in playlist.items.indexed)
                      if (_picks.selected.contains(item.location)) i,
                  ], picked),
                );
              },
              playlistId: playlist.id,
              onMove: (indices, to) =>
                  widget.onMoveInPlaylist?.call(playlist.id, indices, to),
            ),
          ),
          _StatusRow(
            localizations: widget.localizations,
            buttonBuilder: widget.buttonBuilder,
            colors: colors,
            status: Text(
              _picks.selected.isEmpty
                  ? widget.localizations.mlTrackCount(
                      tracks.length,
                    )
                  : widget.localizations.mlSelectedTrackCount(
                      _picks.selected.length,
                    ),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
            ),
            playLabel: widget.localizations.play,
            addLabel: widget.localizations.mlSavePlaylistButton,
            onAdd: widget.onSavePlaylist ?? () {},
            enqueueLabel: widget.localizations.mlEnqueue,
            enabled: target.isNotEmpty,
            selected: _picks.selected.length,
            onPlay: () => widget.onPlay(target),
            onEnqueue: () => widget.onEnqueue(target),
          ),
        ],
      ),
    );
  }

  /// A list of [list]'s rows, in the frame of the source's view.
  Widget _statsBody(
    BuildContext context, {
    required PlayList list,
    required Widget Function(Widget content) frame,
  }) {
    final colors = widget.colors;
    final rows = _statRows(list);
    final paths = [
      for (final row in rows)
        if (row.location != null) row.location!,
    ];
    _navPaths = paths;
    _panels.names = const ["tracks"];
    _panels.focus = "tracks";
    final shown = paths.toSet();
    if (!shown.containsAll(_picks.selected)) {
      _picks.selected = _picks.selected.intersection(shown);
    }
    final target = _picks.selected.isEmpty
        ? paths
        : [
            for (final path in paths)
              if (_picks.selected.contains(path)) path,
          ];
    final texts = widget.localizations;
    return frame(
      Column(
        children: [
          Expanded(
            child: rows.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(6),
                    child: Text(texts.mlStatsNothingPlayed),
                  )
                : _SkinList(
                    skin: widget.skin,
                    colors: colors,
                    itemCount: rows.length,
                    itemBuilder: (context, i) {
                      final row = rows[i];
                      final location = row.location;
                      return _BrowserItem(
                        colors: colors,
                        row: _BrowserRow(
                          "${i + 1}. ${row.label}",
                          0,
                          location != null &&
                              _picks.selected.contains(location),
                          () => _update(
                            () => _picks.selected = location == null
                                ? {}
                                : {location},
                          ),
                          trailing: (
                            strong: "",
                            rest: texts.mlStatsPlays(
                              row.plays,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          _StatusRow(
            localizations: widget.localizations,
            buttonBuilder: widget.buttonBuilder,
            colors: colors,
            status: Text(
              texts.mlTrackCount(rows.length),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
            ),
            playLabel: texts.play,
            addLabel: texts.mlAddMediaButton,
            onAdd: widget.onAddMedia,
            enqueueLabel: texts.mlEnqueue,
            enabled: target.isNotEmpty,
            selected: _picks.selected.length,
            onPlay: () => widget.onPlay(target),
            onEnqueue: () => widget.onEnqueue(target),
          ),
        ],
      ),
    );
  }
}
