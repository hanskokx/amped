import "dart:async";

import "package:amped_media_source/amped_media_source.dart";
import "package:flutter/foundation.dart" show Uint8List;
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../library/library_sources.dart";
import "device_music.dart";
import "mobile_library_groups.dart";
import "mobile_shell.dart";
import "mobile_sources_page.dart";

/// The sources of a phone's Media Library: the music on the phone (the Music
/// library on iOS, the added folders on Android) and the remote ones.
List<LibrarySource> mobileSources(MobileShell shell) {
  final music = shell.music;
  return [
    if (music is MusicAppLibrary && (music.allowed ?? false))
      LibrarySource(
        id: musicSourceId,
        label: shell.localizations.mobileOnThisDevice,
        library: music.library,
      ),
    if (music is FolderMusic)
      for (final folder in music.folders)
        LibrarySource(
          id: "$folderSourcePrefix$folder",
          label: folderName(folder),
          library: music.libraryOf(folder),
        ),
    for (final section in shell.sources.sections(
      localLabel: shell.localizations.library,
    ))
      if (section.kind == LibrarySourceKind.remote ||
          section.kind == LibrarySourceKind.podcasts ||
          section.kind == LibrarySourceKind.audiobooks)
        ...section.sources,
  ];
}

/// What a folder's source is called: the folder's own name.
String folderName(String folder) => folder
    .split("/")
    .lastWhere((part) => part.isNotEmpty, orElse: () => folder);

bool _isOnDevice(String id) =>
    id == musicSourceId || id.startsWith(folderSourcePrefix);

/// The id the source manager knows the source [id] of the tree by.
String _remoteId(String id) => id.startsWith(bookSourcePrefix)
    ? id.substring(bookSourcePrefix.length)
    : id;

/// The Media Library on a phone: pick a source to browse.
class MobileLibraryPage extends StatefulWidget {
  const MobileLibraryPage({required this.shell, super.key});

  final MobileShell shell;

  @override
  State<MobileLibraryPage> createState() => _MobileLibraryPageState();
}

class _MobileLibraryPageState extends State<MobileLibraryPage> {
  MobileShell get shell => widget.shell;

  @override
  void initState() {
    super.initState();
    // The Music library is part of the Media Library without being added:
    // the system asks whether it may be, the first time.
    if (shell.music case final MusicAppLibrary music) unawaited(music.load());
  }

  void _manage(BuildContext context) => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MobileSourcesPage(shell: shell),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final text = shell.localizations;
    return Scaffold(
      appBar: AppBar(
        title: Text(text.mediaLibrary),
        actions: [
          IconButton(
            key: const ValueKey("manage-sources"),
            tooltip: text.mobileAddMediaSource,
            icon: const Icon(Icons.add),
            onPressed: () => _manage(context),
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([shell.sources, ?shell.music]),
          builder: (context, _) {
            final sources = mobileSources(shell);
            final music = shell.music;
            final denied = music is MusicAppLibrary && music.allowed == false;
            final allow = ListTile(
              leading: const Icon(Icons.lock_open),
              title: Text(text.mobileAllowMusic),
              subtitle: Text(text.mobileNeedsAccess),
              onTap: () => unawaited(shell.bridge.openSettings()),
            );
            if (sources.isEmpty) {
              return Column(
                children: [
                  if (denied) allow,
                  Expanded(
                    child: Center(
                      child: FilledButton.icon(
                        onPressed: () => _manage(context),
                        icon: const Icon(Icons.add),
                        label: Text(text.mobileAddMediaSource),
                      ),
                    ),
                  ),
                ],
              );
            }
            return ListView(
              children: [
                if (denied) allow,
                for (final source in sources)
                  ListTile(
                    key: ValueKey(source.id),
                    leading: Icon(
                      source.id == musicSourceId
                          ? Icons.smartphone
                          : source.id.startsWith(folderSourcePrefix)
                          ? Icons.folder
                          : source.audiobooks
                          ? Icons.menu_book
                          : source.podcast
                          ? Icons.podcasts
                          : Icons.library_music,
                    ),
                    title: Text(source.label),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => unawaited(
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => MobileBrowsePage(
                            shell: shell,
                            sourceId: source.id,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// One level of a source: its groups (artists, albums, podcasts, books), or
/// the tracks under the ones picked. A search lists matching tracks from
/// anywhere below.
class MobileBrowsePage extends StatefulWidget {
  const MobileBrowsePage({
    required this.shell,
    required this.sourceId,
    this.picks = const [],
    super.key,
  });

  final MobileShell shell;
  final String sourceId;

  /// The name picked at each level above this one.
  final List<String?> picks;

  @override
  State<MobileBrowsePage> createState() => _MobileBrowsePageState();
}

class _MobileBrowsePageState extends State<MobileBrowsePage> {
  bool _loading = true;
  bool _searching = false;
  String _query = "";

  /// Whether every track under here is listed, the best rated first.
  bool _byRating = false;

  MobileShell get _shell => widget.shell;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  /// Loads the source's tracks, unless that was done already; [again] asks
  /// the server anew.
  Future<void> _load({bool again = false}) async {
    if (mounted) setState(() => _loading = true);
    final id = _remoteId(widget.sourceId);
    try {
      if (_isOnDevice(widget.sourceId)) {
        // Folders are read as they change; only a refresh looks anew.
        if (again) {
          await _shell.music?.rescan();
        } else if (widget.sourceId == musicSourceId) {
          await _shell.music?.load();
        }
        return;
      }
      if (again) await _shell.sources.reload(id);
      if (widget.sourceId.startsWith(bookSourcePrefix)) {
        await _shell.sources.openBooks(id);
      } else {
        await _shell.sources.open(id);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  LibrarySource? get _source {
    for (final source in mobileSources(_shell)) {
      if (source.id == widget.sourceId) return source;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_shell.sources, ?_shell.music]),
      builder: (context, _) {
        final source = _source;
        final library = source?.library;
        return ListenableBuilder(
          listenable: Listenable.merge([?library, _shell.ratings]),
          builder: (context, _) => _page(context, source),
        );
      },
    );
  }

  Widget _page(BuildContext context, LibrarySource? source) {
    final text = _shell.localizations;
    final levels = source == null
        ? const <String? Function(TrackTags)>[]
        : libraryLevels(source);
    final under = source == null
        ? const <TrackTags>[]
        : pickedTracks(
            source.library?.tracks ?? const [],
            levels,
            widget.picks,
          );
    final grouped =
        !_byRating && _query.isEmpty && widget.picks.length < levels.length;
    var tracks = source == null || grouped
        ? const <TrackTags>[]
        : listedTracks(
            source,
            _query.isEmpty ? under : searchedTracks(under, _query),
          );
    if (_byRating) {
      tracks = bestRatedFirst(tracks, _ratingOf);
    }
    final title = widget.picks.isEmpty
        ? source?.label ?? text.mediaLibrary
        : widget.picks.last ?? text.mobileUnknownName;
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                autofocus: true,
                autocorrect: false,
                decoration: InputDecoration(
                  hintText: text.mobileSearchHint,
                  border: InputBorder.none,
                ),
                onChanged: (value) => setState(() => _query = value.trim()),
              )
            : Text(title),
        actions: [
          IconButton(
            tooltip: text.mobileSearchHint,
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching;
              _query = "";
            }),
          ),
          IconButton(
            key: const ValueKey("sort-by-rating"),
            tooltip: text.mobileTopRatedFirst,
            isSelected: _byRating,
            icon: const Icon(Icons.star_border),
            selectedIcon: const Icon(Icons.star),
            onPressed: () => setState(() => _byRating = !_byRating),
          ),
          IconButton(
            tooltip: text.skinBrowserRetry,
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : () => unawaited(_load(again: true)),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_loading || (source?.library?.scanning ?? false))
              const LinearProgressIndicator(),
            if (source?.error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  source!.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (tracks.isNotEmpty) _PlayAllBar(shell: _shell, tracks: tracks),
            Expanded(
              child: source == null
                  ? const SizedBox.shrink()
                  : grouped
                  ? _groups(source, under, levels[widget.picks.length])
                  : _tracks(source, tracks),
            ),
          ],
        ),
      ),
    );
  }

  Widget _groups(
    LibrarySource source,
    List<TrackTags> under,
    String? Function(TrackTags) level,
  ) {
    final groups = trackGroups(under, level);
    // Artists have no cover of their own to show.
    final covers = source.podcast || widget.picks.isNotEmpty;
    return ListView.builder(
      itemCount: groups.length,
      itemBuilder: (context, index) {
        final (name, tracks) = groups[index];
        return ListTile(
          key: ValueKey(name),
          leading: covers
              ? _Cover(shell: _shell, location: tracks.first.path)
              : const Icon(Icons.person),
          title: Text(
            name ?? _shell.localizations.mobileUnknownName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(_shell.localizations.mobileTrackCount(tracks.length)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => unawaited(
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MobileBrowsePage(
                  shell: _shell,
                  sourceId: widget.sourceId,
                  picks: [...widget.picks, name],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tracks(LibrarySource source, List<TrackTags> tracks) {
    final text = _shell.localizations;
    return ListView.builder(
      itemCount: tracks.length,
      itemBuilder: (context, index) {
        final track = tracks[index];
        final duration = track.duration;
        return ListTile(
          key: ValueKey(track.path),
          leading: _Cover(shell: _shell, location: track.path),
          title: Text(
            trackName(track) ?? text.mobileUnknownName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: _TrackDetails(
            [
              ?track.artist,
              if (duration != null) _clock(duration),
            ].join(" · "),
            stars: _ratingOf(track),
          ),
          onLongPress: () => unawaited(_trackMenu(tracks, index)),
          trailing: IconButton(
            tooltip: text.mobileAddToPlaylist,
            icon: const Icon(Icons.playlist_add),
            onPressed: () => unawaited(_shell.addToPlaylist([track.path])),
          ),
          onTap: () => unawaited(
            _shell.playTracks([for (final t in tracks) t.path], start: index),
          ),
        );
      },
    );
  }

  int _ratingOf(TrackTags track) => _shell.ratings.ratingOf(track.path);

  /// A long press on a track: what can be done with it.
  Future<void> _trackMenu(List<TrackTags> tracks, int index) {
    final text = _shell.localizations;
    final path = tracks[index].path;
    return _shell.showItems([
      NativeMenuItem(
        label: text.playItems,
        onSelected: () => unawaited(
          _shell.playTracks([for (final t in tracks) t.path], start: index),
        ),
      ),
      NativeMenuItem(
        label: text.mobileAddToPlaylist,
        onSelected: () => unawaited(_shell.addToPlaylist([path])),
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: text.mlMenuRate(1),
        children: _shell.ratingItems([path]),
      ),
    ]);
  }

  static String _clock(Duration duration) {
    String two(int n) => n.toString().padLeft(2, "0");
    final seconds = two(duration.inSeconds % 60);
    return duration.inHours > 0
        ? "${duration.inHours}:${two(duration.inMinutes % 60)}:$seconds"
        : "${duration.inMinutes}:$seconds";
  }
}

/// Under a track's title: who it is by, how long it is, and its stars.
class _TrackDetails extends StatelessWidget {
  const _TrackDetails(this.details, {required this.stars});

  final String details;
  final int stars;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Flexible(
        child: Text(details, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      if (stars > 0) ...[
        const SizedBox(width: 8),
        Text(
          MobileShell.starsOf(stars),
          semanticsLabel: "$stars/$maxRating",
          // Small, to leave a narrow phone room for the rest.
          style: const TextStyle(color: Color(0xFFFFC107), fontSize: 11),
        ),
      ],
    ],
  );
}

class _PlayAllBar extends StatelessWidget {
  const _PlayAllBar({required this.shell, required this.tracks});

  final MobileShell shell;
  final List<TrackTags> tracks;

  @override
  Widget build(BuildContext context) {
    final text = shell.localizations;
    List<String> paths() => [for (final track in tracks) track.path];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: () => unawaited(shell.playTracks(paths())),
              icon: const Icon(Icons.play_arrow),
              label: Text(text.mobilePlayAll),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => unawaited(shell.addToPlaylist(paths())),
              icon: const Icon(Icons.playlist_add),
              label: Text(text.mobileAddAll),
            ),
          ),
        ],
      ),
    );
  }
}

/// The cover of a source's track, fetched when the row shows.
class _Cover extends StatefulWidget {
  const _Cover({required this.shell, required this.location});

  final MobileShell shell;
  final String location;

  @override
  State<_Cover> createState() => _CoverState();
}

class _CoverState extends State<_Cover> {
  late Future<Uint8List?> _bytes = _read();

  /// A source's cover, or the one in or beside a file on the phone.
  Future<Uint8List?> _read() => widget.shell.readCover(widget.location);

  @override
  void didUpdateWidget(_Cover old) {
    super.didUpdateWidget(old);
    if (old.location != widget.location) {
      _bytes = _read();
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 48,
    child: FutureBuilder<Uint8List?>(
      future: _bytes,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        return bytes == null
            ? const Icon(Icons.music_note)
            : Image.memory(
                bytes,
                fit: BoxFit.cover,
                cacheWidth: 144,
                gaplessPlayback: true,
                errorBuilder: (context, _, _) => const Icon(Icons.music_note),
              );
      },
    ),
  );
}
