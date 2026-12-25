import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart" show PlEditConfig;
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;

import "../generated/library_browser_localizations.dart";
import "../widgets/empty_note.dart";
import "library_view.dart";
import "library_view_add_tracks.dart";
import "library_view_browser.dart";
import "library_view_chrome.dart";
import "library_view_compact.dart";
import "library_view_layouts.dart";
import "library_view_touch.dart";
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

  /// What is known of a track of a playlist that the library has no tags of:
  /// a title of the form "Artist - Title" is told apart in the artist and the
  /// title, to be shown on two lines.
  static TrackTags _tagsOf(SavedPlaylistItem item) {
    final title = item.title;
    final split = title?.indexOf(" - ") ?? -1;
    if (title == null || split <= 0) {
      return TrackTags(
        item.location,
        title: title,
        duration: item.duration,
      );
    }
    return TrackTags(
      item.location,
      artist: title.substring(0, split),
      title: title.substring(split + 3),
      duration: item.duration,
    );
  }

  /// The sources of the library whose tracks can be added to a playlist.
  static List<LibrarySource> _pickable(LibraryView view) {
    final sections = view.sections;
    if (sections == null) {
      return [
        LibrarySource(
          id: "library",
          label: view.localizations.mlSourceLocal,
          library: view.library,
        ),
      ];
    }
    return [
      for (final section in sections)
        for (final source in section.sources)
          if (source.library != null &&
              !source.podcast &&
              !source.audiobooks &&
              !source.movies &&
              !source.shows)
            source,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final view = host.view;
    final colors = view.colors;
    final tracks = [
      for (final item in playlist.items)
        view.library.tagsOf(item.location) ?? _tagsOf(item),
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
                  if (view.onPlaylistRowMenu case final row?) {
                    host.trackMenu(
                      path,
                      paths,
                      (picked) => row(playlist.id, picked),
                    );
                  } else {
                    view.onPlaylistMenu?.call(playlist.id);
                  }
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
        if (Touch.maybeOf(context) != null)
          PlaylistTouchBar(
            colors: colors,
            localizations: view.localizations,
            status: host.picks.selected.isEmpty
                ? view.localizations.mlTrackCount(tracks.length)
                : view.localizations.mlSelectedTrackCount(
                    host.picks.selected.length,
                  ),
            canRemove: host.picks.selected.isNotEmpty,
            onEnqueue: target.isEmpty ? null : () => view.onEnqueue(target),
            onPlay: target.isEmpty ? null : () => view.onPlay(target),
            onAdd: () => unawaited(
              AddTracksSheet.show(
                context,
                colors: colors,
                localizations: l10n,
                playlistName: playlist.name,
                sources: _pickable(view),
                inPlaylist: {for (final item in playlist.items) item.location},
                onAdd: (paths) =>
                    view.onAddPathsToPlaylist?.call(playlist.id, paths),
                onAddQueue: view.onAddToPlaylist == null
                    ? null
                    : () => view.onAddToPlaylist!(playlist.id),
              ),
            ),
            onRemove: () {
              view.onRemoveFromPlaylist?.call(playlist.id, [
                for (final (i, item) in playlist.items.indexed)
                  if (host.picks.selected.contains(item.location)) i,
              ]);
              host.update(() => host.picks.selected = {});
            },
          )
        else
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
            addLabel: l10n.mlSavePlaylistButton,
            onAdd: view.onSavePlaylist ?? () {},
            enqueueLabel: l10n.mlEnqueue,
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
              [l10n.mlSectionPlaylists, playlist.name],
              badges: [null, "${tracks.length}"],
            )
          // Wide: the playlists beside the tracks.
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 200, child: panel),
                PaneDivider(
                  color: colors.normal,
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
    // The shared statistics strings stay on the app's receiver; the ones
    // that moved to the feature's ARB are looked up from the context.
    final texts = view.localizations;
    final l10n = LibraryBrowserLocalizations.of(context);
    return Column(
      children: [
        Expanded(
          child: rows.isEmpty
              ? EmptyNote(l10n.mlStatsNothingPlayed)
              : SkinList(
                  skin: view.skin,
                  colors: colors,
                  itemCount: rows.length,
                  itemBuilder: (context, i) {
                    final row = rows[i];
                    final location = row.location;
                    if (Touch.maybeOf(context) != null) {
                      final loader = view.coverLoader;
                      return StatsTouchRow(
                        colors: colors,
                        rank: i + 1,
                        label: row.label,
                        plays: l10n.mlStatsPlays(row.plays),
                        selected:
                            location != null &&
                            host.picks.selected.contains(location),
                        load: location == null || loader == null
                            ? null
                            : () async {
                                final bytes = await loader(location);
                                return bytes == null
                                    ? null
                                    : MemoryImage(bytes);
                              },
                        onTap: () => host.update(
                          () => host.picks.selected = location == null
                              ? {}
                              : {location},
                        ),
                      );
                    }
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
                          rest: l10n.mlStatsPlays(row.plays),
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
          addLabel: l10n.mlAddMediaButton,
          onAdd: view.onAddMedia,
          enqueueLabel: l10n.mlEnqueue,
          enabled: target.isNotEmpty,
          selected: host.picks.selected.length,
          onPlay: () => view.onPlay(target),
          onEnqueue: () => view.onEnqueue(target),
        ),
      ],
    );
  }
}

/// A row of a play statistics list on a phone: the album's artwork, the
/// track's title over the artist, in styles of their own, and the plays at
/// the end.
class StatsTouchRow extends StatelessWidget {
  const StatsTouchRow({
    super.key,
    required this.colors,
    required this.rank,
    required this.label,
    required this.plays,
    required this.selected,
    required this.load,
    required this.onTap,
  });

  final PlEditConfig colors;
  final int rank;

  /// "Artist - Title" for a song or video; the name of a podcast.
  final String label;
  final String plays;
  final bool selected;
  final Future<ImageProvider?> Function()? load;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final split = label.indexOf(" - ");
    final title = split < 0 ? label : label.substring(split + 3);
    final artist = split < 0 ? null : label.substring(0, split);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ColoredBox(
        color: selected ? colors.selectedBg : const Color(0x00000000),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  "$rank",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.normal.withAlpha(160),
                    fontSize: 12,
                  ),
                ),
              ),
              RowCover(
                key: ValueKey("stats-cover:$rank:$label"),
                colors: colors,
                icon: Icons.music_note,
                load: load,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? colors.current : colors.normal,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (artist != null)
                      Text(
                        artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.normal.withAlpha(170),
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                plays,
                maxLines: 1,
                style: TextStyle(
                  color: colors.normal.withAlpha(170),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The bottom of a saved playlist's tracks on a phone or tablet: how many
/// there are on a line of its own, and under it the buttons that enqueue or
/// play the playlist (or the tracks selected), add the player's playlist or
/// tracks of the library to it, and take the selected tracks out.
class PlaylistTouchBar extends StatelessWidget {
  const PlaylistTouchBar({
    super.key,
    required this.colors,
    required this.localizations,
    required this.status,
    required this.canRemove,
    required this.onAdd,
    required this.onRemove,
    required this.onEnqueue,
    required this.onPlay,
  });

  final PlEditConfig colors;
  final AppLocalizations localizations;
  final String status;
  final bool canRemove;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  /// Null with nothing to enqueue or play.
  final VoidCallback? onEnqueue;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    // The Play label is a shared string; the others live in the feature's
    // own ARB and are looked up from the context.
    final l10n = LibraryBrowserLocalizations.of(context);
    return ActionBar(
      colors: colors,
      status: Text(
        status,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: colors.normal),
      ),
      strip: ButtonStrip(
        children: [
          OutlinedIconButton(
            key: const ValueKey("playlists-enqueue"),
            colors: colors,
            icon: Icons.playlist_add,
            label: l10n.mlEnqueue,
            onTap: onEnqueue,
          ),
          OutlinedIconButton(
            key: const ValueKey("playlists-play"),
            colors: colors,
            icon: Icons.play_arrow,
            label: localizations.play,
            onTap: onPlay,
          ),
          OutlinedIconButton(
            key: const ValueKey("playlist-add"),
            colors: colors,
            icon: Icons.add,
            label: l10n.mlPlaylistAddShort,
            onTap: onAdd,
          ),
          OutlinedIconButton(
            key: const ValueKey("playlist-remove"),
            colors: colors,
            icon: Icons.remove_circle_outline,
            label: l10n.mlPlaylistRemoveShort,
            onTap: canRemove ? onRemove : null,
          ),
        ],
      ),
    );
  }
}
