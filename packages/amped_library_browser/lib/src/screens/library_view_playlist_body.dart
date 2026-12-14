import "package:amped_classic_skin/amped_classic_skin.dart" show PlEditConfig;
import "package:amped_library/amped_library.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;

import "library_view_browser.dart";
import "library_view_chrome.dart";
import "library_view_compact.dart";
import "library_view_layouts.dart";
import "library_view_tracks.dart";

/// The tracks of a saved [playlist], in the frame of the source's view.
class PlaylistBody extends StatelessWidget {
  const PlaylistBody({super.key, required this.host, required this.playlist});

  final LayoutHost host;

  /// The saved playlist shown.
  final SavedPlaylist playlist;

  /// How long to wait before asking again for a cover that wasn't there.
  static const List<Duration> _coverRetries = [
    Duration(seconds: 2),
    Duration(seconds: 6),
    Duration(seconds: 15),
  ];

  @override
  Widget build(BuildContext context) {
    final view = host.view;
    final colors = view.colors;
    final tracks = [
      for (final item in playlist.items)
        view.library.tagsOf(item.location) ??
            TrackTags(
              item.location,
              title: item.title,
              duration: item.duration,
            ),
    ];
    final paths = [
      for (final item in playlist.items) item.location,
    ];
    host.navPaths = paths;
    host.panels.names = const ["tracks"];
    host.panels.focus = "tracks";
    final shown = paths.toSet();
    if (!shown.containsAll(host.picks.selected)) {
      host.picks.selected = host.picks.selected.intersection(shown);
    }
    final target = host.picks.selected.isEmpty
        ? paths
        : [
            for (final path in paths)
              if (host.picks.selected.contains(path)) path,
          ];
    final Widget content = Column(
      children: [
        Expanded(
          child: RowCovers(
            cover: (track) => _PlaylistCover(
              key: ValueKey("playlist-cover:${track.path}"),
              colors: colors,
              type: host.sourceTypeOf(track.path),
              load: switch (view.coverLoader) {
                final loader? => () async {
                  // The server may still be loading when the list opens, and
                  // has no cover to give until it has: ask again a few times.
                  var bytes = await loader(track.path);
                  for (final wait in _coverRetries) {
                    if (bytes != null) break;
                    await Future<void>.delayed(wait);
                    bytes = await loader(track.path);
                  }
                  return bytes == null ? null : MemoryImage(bytes);
                },
                null => null,
              },
            ),
            child: TrackList(
              controller: host.playlistScroll,
              skin: view.skin,
              tracks: tracks,
              colors: colors,
              selected: host.picks.selected,
              onSelect: (path) => host.picks.selectTrack(path, paths),
              onPlay: (path) => view.onPlay([path]),
              onContextMenu: (path) {
                final show = view.onPlaylistTrackMenu;
                if (!view.touch || show == null) {
                  view.onPlaylistMenu?.call(playlist.id);
                  return;
                }
                host.trackMenu(
                  path,
                  paths,
                  (picked) => show(playlist.id, [
                    for (final (i, item) in playlist.items.indexed)
                      if (host.picks.selected.contains(item.location)) i,
                  ], picked),
                );
              },
              playlistId: playlist.id,
              onMove: (indices, to) =>
                  view.onMoveInPlaylist?.call(playlist.id, indices, to),
            ),
          ),
        ),
        StatusRow(
          localizations: view.localizations,
          buttonBuilder: view.buttonBuilder,
          colors: colors,
          status: Text(
            host.picks.selected.isEmpty
                ? view.localizations.mlTrackCount(
                    tracks.length,
                  )
                : view.localizations.mlSelectedTrackCount(
                    host.picks.selected.length,
                  ),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
          playLabel: view.localizations.play,
          addLabel: view.localizations.mlSavePlaylistButton,
          onAdd: view.onSavePlaylist ?? () {},
          enqueueLabel: view.localizations.mlEnqueue,
          enabled: target.isNotEmpty,
          selected: host.picks.selected.length,
          onPlay: () => view.onPlay(target),
          onEnqueue: () => view.onEnqueue(target),
        ),
      ],
    );
    final panel = host.playlistsPanel;
    if (panel == null) return content;
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth < pagedBelow
          // Narrow: the playlists and the tracks are two pages, with tabs.
          ? host.paged(
              colors,
              [panel, content],
              [
                playlist.name,
                view.localizations.mlTrackCount(tracks.length),
              ],
            )
          // Wide: the playlists beside the tracks.
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 200, child: panel),
                PaneDivider(
                  color: colors.normal.withAlpha(90),
                  onDrag: (_) {},
                ),
                Expanded(child: content),
              ],
            ),
    );
  }
}

/// The picture before a track of a playlist: its album's cover, with the
/// logo of the server the track is of in its corner.
class _PlaylistCover extends StatelessWidget {
  const _PlaylistCover({
    super.key,
    required this.colors,
    required this.type,
    required this.load,
  });

  final PlEditConfig colors;
  final RemoteSourceType? type;
  final Future<ImageProvider?> Function()? load;

  static const double _badge = 20;

  @override
  Widget build(BuildContext context) {
    final type = this.type;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        RowCover(colors: colors, icon: Icons.music_note, load: load),
        if (type != null)
          Positioned(
            right: -4,
            bottom: -4,
            child: ExcludeSemantics(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.normalBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.normal.withAlpha(120)),
                ),
                child: SizedBox.square(
                  dimension: _badge,
                  child: Center(
                    child: SourceTypeLogo(
                      type,
                      width: _badge - 8,
                      textColor: colors.normal,
                      iconColor: colors.normal,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A list of [list]'s rows, in the frame of the source's view.
class StatsBody extends StatelessWidget {
  const StatsBody({super.key, required this.host, required this.list});

  final LayoutHost host;
  final PlayList list;

  @override
  Widget build(BuildContext context) {
    final view = host.view;
    final colors = view.colors;
    final rows = host.statRows(list);
    final paths = [
      for (final row in rows)
        if (row.location != null) row.location!,
    ];
    host.navPaths = paths;
    host.panels.names = const ["tracks"];
    host.panels.focus = "tracks";
    final shown = paths.toSet();
    if (!shown.containsAll(host.picks.selected)) {
      host.picks.selected = host.picks.selected.intersection(shown);
    }
    final target = host.picks.selected.isEmpty
        ? paths
        : [
            for (final path in paths)
              if (host.picks.selected.contains(path)) path,
          ];
    final texts = view.localizations;
    return Column(
      children: [
        Expanded(
          child: rows.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(texts.mlStatsNothingPlayed),
                )
              : SkinList(
                  skin: view.skin,
                  colors: colors,
                  itemCount: rows.length,
                  itemBuilder: (context, i) {
                    final row = rows[i];
                    final location = row.location;
                    return BrowserItem(
                      colors: colors,
                      row: BrowserRow(
                        "${i + 1}. ${row.label}",
                        0,
                        location != null &&
                            host.picks.selected.contains(location),
                        () => host.update(
                          () => host.picks.selected = location == null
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
        StatusRow(
          localizations: view.localizations,
          buttonBuilder: view.buttonBuilder,
          colors: colors,
          status: Text(
            texts.mlTrackCount(rows.length),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
          playLabel: texts.play,
          addLabel: texts.mlAddMediaButton,
          onAdd: view.onAddMedia,
          enqueueLabel: texts.mlEnqueue,
          enabled: target.isNotEmpty,
          selected: host.picks.selected.length,
          onPlay: () => view.onPlay(target),
          onEnqueue: () => view.onEnqueue(target),
        ),
      ],
    );
  }
}
