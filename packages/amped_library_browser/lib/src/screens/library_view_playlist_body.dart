import "package:amped_library/amped_library.dart";
import "package:flutter/widgets.dart";

import "library_view_browser.dart";
import "library_view_chrome.dart";
import "library_view_layouts.dart";
import "library_view_tracks.dart";

/// The tracks of a saved [playlist], in the frame of the source's view.
class PlaylistBody extends StatelessWidget {
  const PlaylistBody({super.key, required this.host, required this.playlist});

  final LayoutHost host;

  /// The saved playlist shown.
  final SavedPlaylist playlist;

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
    return Column(
      children: [
        Expanded(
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
