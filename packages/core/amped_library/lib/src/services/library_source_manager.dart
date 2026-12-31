import "dart:async";
import "dart:convert";
import "dart:io" show SocketException;

import "package:amped_audiobookshelf/amped_audiobookshelf.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_downloads/amped_downloads.dart";
import "package:amped_jellyfin/amped_jellyfin.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_plex/amped_plex.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:amped_soundcloud/amped_soundcloud.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_subsonic/amped_subsonic.dart";
import "package:amped_tags/amped_tags.dart";
import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart" show Icons;

import "../cache/tag_cache.dart";
import "../classes/folder_kind.dart";
import "../classes/library_sources.dart";
import "../classes/remote_source_type.dart";
import "../classes/source_settings.dart";
import "../remote/browser_sign_in.dart";
import "../remote/remote_credentials.dart";
import "../remote/remote_location.dart";
import "../remote/share_probe.dart";
import "../remote/share_source.dart";
import "combined_library.dart";
import "local_folder_views.dart";
import "media_library.dart";
import "ratings.dart";
import "source_choice.dart";
import "watch_folders.dart";

/// Whether a source of [type] holds podcasts; [kind] says for a share.
bool _holdsPodcasts(RemoteSourceType type, FolderKind kind) =>
    type == RemoteSourceType.podcast ||
    type == RemoteSourceType.audiobookshelf ||
    (type.isShare && kind == FolderKind.podcasts);

/// A remote source the user added, as it is saved: everything but the
/// password, which is in the credential store.
@immutable
class RemoteSourceConfig {
  RemoteSourceConfig({
    required this.id,
    required this.type,
    required this.name,
    required this.server,
    required this.user,
    this.account,
    this.kind = FolderKind.mixed,
    SourceSettings? settings,
  }) : settings =
           settings ??
           SourceSettings.usualFor(podcast: _holdsPodcasts(type, kind));

  factory RemoteSourceConfig.fromJson(Map<String, dynamic> json) {
    final type = RemoteSourceType.values.firstWhere(
      (type) => type.name == json["type"],
      orElse: () => RemoteSourceType.navidrome,
    );
    final kind = FolderKind.values.firstWhere(
      (kind) => kind.name == json["kind"],
      orElse: () => FolderKind.mixed,
    );
    return RemoteSourceConfig(
      id: json["id"] as String,
      type: type,
      name: json["name"] as String,
      server: json["server"] as String,
      user: json["user"] as String,
      account: json["account"] as String?,
      kind: kind,
      settings: SourceSettings.fromJson(
        json["settings"] as Map<String, dynamic>?,
        SourceSettings.usualFor(podcast: _holdsPodcasts(type, kind)),
      ),
    );
  }

  final String id;
  final RemoteSourceType type;

  /// What the tree calls it.
  final String name;

  /// The server's address: `https://music.example.com`.
  final String server;
  final String user;

  /// Whom the source presents as when that is not [user]: the Plex Home
  /// user, shown on its card. Null when it is the account's own.
  final String? account;

  /// What a share's folder holds; [FolderKind.mixed] for any other source.
  final FolderKind kind;

  /// Whether its tracks are listed under podcasts.
  bool get holdsPodcasts => _holdsPodcasts(type, kind);

  /// Whether it has audiobooks, listed under audiobooks.
  bool get holdsBooks =>
      type == RemoteSourceType.audiobookshelf ||
      (type.isShare && kind == FolderKind.audiobooks);

  /// Whether its tracks are music: any source but those of podcasts and the
  /// shares of another kind.
  bool get holdsMusic => !holdsPodcasts && (!type.isShare || kind.isMusic);

  /// Whether it can have videos: a Plex or Jellyfin server, or a share of a
  /// kind that takes them.
  bool get holdsVideos => switch (type) {
    RemoteSourceType.plex || RemoteSourceType.jellyfin => true,
    RemoteSourceType.smb || RemoteSourceType.webdav => kind.takesVideo,
    RemoteSourceType.navidrome ||
    RemoteSourceType.soundcloud ||
    RemoteSourceType.audiobookshelf ||
    RemoteSourceType.podcast => false,
  };

  /// Whether it is a share of nothing but books, or nothing but videos: what
  /// is read of it first is then not its tracks.
  bool get onlyBooks => type.isShare && kind == FolderKind.audiobooks;
  bool get onlyVideos => type.isShare && !kind.takesAudio;

  /// Whether and how often it is refreshed, and when an episode of it counts
  /// as played.
  final SourceSettings settings;

  /// What the source's remote is built from.
  SourceConnection get connection =>
      SourceConnection(id: id, server: server, user: user);

  RemoteSourceConfig copyWith({
    String? name,
    String? server,
    String? user,
    String? account,
    FolderKind? kind,
    SourceSettings? settings,
  }) => RemoteSourceConfig(
    id: id,
    type: type,
    name: name ?? this.name,
    server: server ?? this.server,
    user: user ?? this.user,
    account: account ?? this.account,
    kind: kind ?? this.kind,
    settings: settings ?? this.settings,
  );

  Map<String, dynamic> toJson() => {
    "id": id,
    "type": type.name,
    "name": name,
    "server": server,
    "user": user,
    if (account != null) "account": account,
    if (kind != FolderKind.mixed) "kind": kind.name,
    "settings": settings.toJson(),
  };
}

/// Opens the connection to a remote source.
typedef RemoteLibrarySourceFactory = RemoteLibrarySource Function(
  RemoteSourceConfig config,
  String password,
);

/// The remote that [config]'s type stands for.
RemoteLibrarySource createRemote(RemoteSourceConfig config, String password) {
  final connection = config.connection;
  return switch (config.type) {
    RemoteSourceType.navidrome => SubsonicRemote(connection, password),
    RemoteSourceType.soundcloud => SoundCloudRemote(connection, password),
    RemoteSourceType.plex => PlexRemote(connection, password),
    RemoteSourceType.jellyfin => JellyfinRemote(connection, password),
    RemoteSourceType.podcast => RssRemote(connection),
    RemoteSourceType.audiobookshelf => AudiobookshelfRemote(
      connection,
      password,
    ),
    RemoteSourceType.smb || RemoteSourceType.webdav => ShareSource(
      connection,
      password,
      kind: config.kind,
    ),
  };
}

/// Why something of a source could not be read, until it can be.
class _Outage {
  SourceFailure? error;

  /// Whether the last load failed for want of a login: none is saved, or the
  /// server turned the saved one down. Retrying is useless until a new
  /// password is given.
  bool needsLogin = false;

  /// How often in a row it failed.
  int failures = 0;

  /// The next try.
  Timer? retry;

  void end() {
    error = null;
    needsLogin = false;
    failures = 0;
    cancelRetry();
  }

  void cancelRetry() {
    retry?.cancel();
    retry = null;
  }
}

/// A playlist of a server, with its tracks once they are read.
class _Playlist {
  _Playlist(this.name, {required this.smart});

  final String name;

  /// Made by rules, so that tracks can't be added to it.
  final bool smart;
  List<TrackTags>? tracks;
  SourceFailure? error;
  Future<List<TrackTags>?>? reading;
}

class _Remote {
  _Remote(this.config);

  RemoteSourceConfig config;
  final MediaLibrary library = MediaLibrary();
  final MediaLibrary videos = MediaLibrary.videos();

  /// [videos] told apart: the movies, and the episodes of TV shows.
  final MediaLibrary movies = MediaLibrary.videos();
  final MediaLibrary shows = MediaLibrary.videos();

  /// The server's playlists of music, by their id there.
  Map<String, _Playlist> playlists = const {};

  /// The server's playlists of videos, with the paths of their items.
  Map<String, List<String>> videoPlaylists = const {};

  /// The audiobooks of a server that has them, a track per audio file.
  final MediaLibrary books = MediaLibrary();
  bool loaded = false;
  bool videosLoaded = false;
  bool booksLoaded = false;

  /// Why what the source is mainly read for can't be shown: its tracks, or
  /// the books or videos of a share of nothing else.
  final _Outage outage = _Outage();
  final _Outage _ownBooksOutage = _Outage();
  final _Outage _ownVideosOutage = _Outage();

  /// Why the books, and the videos, can't be shown.
  _Outage get booksOutage => config.onlyBooks ? outage : _ownBooksOutage;
  _Outage get videosOutage => config.onlyVideos ? outage : _ownVideosOutage;

  Iterable<_Outage> get outages => [outage, _ownBooksOutage, _ownVideosOutage];

  /// What is known of the track at [location], in the library or the
  /// audiobooks.
  TrackTags? tagsOf(String location) =>
      library.tagsOf(location) ?? books.tagsOf(location);

  /// What is known of the item at [location], videos included.
  TrackTags? itemAt(String location) =>
      tagsOf(location) ?? videos.tagsOf(location);

  /// Takes [tags] in place of what is known of that item.
  void update(TrackTags tags) {
    // Each takes only what it has.
    library.update(tags);
    books.update(tags);
    videos.update(tags);
  }

  /// Counts the times what the source reads was changed: a load or refresh
  /// that began before the last one keeps nothing of what it found.
  int generation = 0;

  /// The loads of [library], [books] and [videos] that are running.
  Future<void>? opening;
  Future<void>? openingBooks;
  Future<void>? openingVideos;

  /// The one of them that reads what the source is mainly read for (see
  /// [outage]).
  Future<void>? get openingMain => config.onlyBooks
      ? openingBooks
      : config.onlyVideos
      ? openingVideos
      : opening;

  /// The writes of ratings to the server, one after the other.
  Future<void> rated = Future.value();
}

/// The remote sources of the Media Library, kept in the preferences. Remote sources load their
/// tracks when they are first picked in the tree.
class LibrarySourceManager extends ArcaneService implements ServerRatings {
  LibrarySourceManager({
    required this.local,
    required this.credentials,
    required this.store,
    this.remoteFactory = createRemote,
    this.localVideos,
    WatchFolders? folders,
    this.onTracks,
    this.progressStore,
    this.artworkGet = ioArtHttpGet,
    this.browserOpener = openInSystemBrowser,
    this.pkceFor = SoundCloudClient.pkce,
    this.plexSignIn = PlexSignIn.new,
  }) {
    if (folders != null) {
      _localFolders = LocalFolderViews(
        local: local,
        videos: localVideos,
        folders: folders,
        progressStore: progressStore,
      );
    }
  }

  /// The local files by the kind of their folder, when the app has folders.
  LocalFolderViews? get localFolders => _localFolders;
  LocalFolderViews? _localFolders;

  /// Takes the folders of a phone, whose tracks are in a [library] of their
  /// own, so their books and episodes are listed and keep their place. The
  /// videos of the folders that take them are in [videos], when the app has
  /// one.
  void attachFolders(
    WatchFolders folders, {
    required MediaLibrary library,
    MediaLibrary? videos,
  }) {
    _localFolders?.dispose();
    _follow(
      _localFolders = LocalFolderViews(
        local: library,
        videos: videos,
        folders: folders,
        progressStore: progressStore,
      ),
    );
  }

  void _follow(LocalFolderViews views) => views
    ..addListener(_mergeVideos)
    ..addListener(_combine)
    ..addListener(notifyListeners);

  /// The local music: all of the local library unless a folder holds
  /// audiobooks or podcasts.
  MediaLibrary get localMusic => switch (localFolders) {
    final views? when views.hasSpoken && identical(views.local, local) =>
      views.music,
    _ => local,
  };

  static const _sourcesKey = "amped.library_sources";

  /// The local library, which the folders feed.
  final MediaLibrary local;

  /// The local video files, listed in the "Videos" section; null for no such
  /// section, and then the videos of the remote sources are not read either.
  final MediaLibrary? localVideos;

  /// The movies and the episodes of every source, listed as "All movies" and
  /// "All TV shows".
  final MediaLibrary allMovies = MediaLibrary.videos();
  final MediaLibrary allShows = MediaLibrary.videos();

  /// The id of the "All" source of each kind of media.
  static const allMusicSourceId = "all:music";
  static const allPodcastsSourceId = "all:podcasts";
  static const allBooksSourceId = "all:books";

  /// The music of the local library and every server, an item that several
  /// have listed once; see [CombinedTracks].
  final MediaLibrary allMusic = MediaLibrary();
  final MediaLibrary allPodcasts = MediaLibrary();
  final MediaLibrary allBooks = MediaLibrary();

  CombinedTracks _combinedMusic = CombinedTracks.empty;
  CombinedTracks _combinedPodcasts = CombinedTracks.empty;
  CombinedTracks _combinedBooks = CombinedTracks.empty;
  Timer? _combineTimer;

  /// Whether an "All" source was opened, so the combined libraries are kept
  /// up to date; before that there is nothing to keep.
  bool _combineWanted = false;

  /// The item of the combined libraries that has a copy at [path], or null.
  CombinedItem? combinedItemAt(String path) =>
      _combinedMusic.itemAt(path) ??
      _combinedPodcasts.itemAt(path) ??
      _combinedBooks.itemAt(path);

  /// Settles which source an action takes each item from, asking through
  /// [ask] when several have it. Play, enqueue and download all use it.
  SourceChoiceResolver sourceChooser(SourcePrompt ask) =>
      SourceChoiceResolver(itemAt: combinedItemAt, ask: ask);

  /// Keeps the "All" sources in step with the sources, at most every 300 ms
  /// while a source is still adding pages.
  void _combine() {
    if (_disposed || !_combineWanted) return;
    _combineTimer ??= Timer(const Duration(milliseconds: 300), () {
      _combineTimer = null;
      _combineNow();
    });
  }

  void _combineNow() {
    if (_disposed) return;
    _combinedMusic = CombinedTracks.of([
      if (!localMusic.isEmpty)
        SourceTracks(
          sourceId: localSourceId,
          label: localSourceLabel,
          tracks: localMusic.tracks,
        ),
      for (final remote in _remotes)
        if (remote.config.holdsMusic && !remote.library.isEmpty)
          SourceTracks(
            sourceId: remote.config.id,
            label: remote.config.name,
            type: remote.config.type,
            tracks: remote.library.tracks,
          ),
    ]);
    _combinedPodcasts = CombinedTracks.of([
      if (localFolders case final views? when !views.podcasts.isEmpty)
        SourceTracks(
          sourceId: localPodcastsSourceId,
          label: localSourceLabel,
          tracks: views.podcasts.tracks,
        ),
      for (final remote in _remotes)
        if (remote.config.holdsPodcasts && !remote.library.isEmpty)
          SourceTracks(
            sourceId: remote.config.id,
            label: remote.config.name,
            type: remote.config.type,
            tracks: remote.library.tracks,
          ),
    ]);
    _combinedBooks = CombinedTracks.of([
      if (localFolders case final views? when !views.books.isEmpty)
        SourceTracks(
          sourceId: localBooksSourceId,
          label: localSourceLabel,
          tracks: views.books.tracks,
        ),
      for (final remote in _remotes)
        if (remote.config.holdsBooks && !remote.books.isEmpty)
          SourceTracks(
            sourceId: "$bookSourcePrefix${remote.config.id}",
            label: remote.config.name,
            type: remote.config.type,
            tracks: remote.books.tracks,
          ),
    ]);
    allMusic.replaceWith(_combinedMusic.tracks);
    allPodcasts.replaceWith(_combinedPodcasts.tracks);
    allBooks.replaceWith(_combinedBooks.tracks);
  }

  /// What the local source is called in a choice between sources; set by
  /// [sections], which is told the words to use.
  String localSourceLabel = "Local";

  /// Where the passwords of remote sources are kept.
  final RemoteCredentialStore credentials;

  /// Where the sources, and when each was last refreshed, are kept.
  final KeyValueStore store;

  final RemoteLibrarySourceFactory remoteFactory;

  /// Hears the tracks of a source as they load, to keep their tags for the
  /// playlist.
  final void Function(List<TrackTags> tracks)? onTracks;

  /// Told when a refresh found episodes the source did not have before, with
  /// the source's name. Set by whoever can announce them, once it exists.
  void Function(String source, List<TrackTags> episodes)? onNewEpisodes;

  /// Told the id of a source whose items were read from its server, for the
  /// first time or again. Whoever keeps something else in step with the server
  /// sets it.
  void Function(String sourceId)? onSourceLoaded;

  /// Told the id of a source that was edited to be of another server or user,
  /// before the change is saved. What was kept of the old one's state does not
  /// hold for it. A sign-in that is a token alone doesn't say whose it is, so
  /// a new one tells nothing here.
  FutureOr<void> Function(String sourceId)? onSourceChanged;

  /// Where how far the user got in an episode is kept, when there is such a
  /// place (asked each time: it may open after the manager is made).
  final ProgressStore? Function()? progressStore;

  /// Downloads a cover.
  final ArtHttpGet artworkGet;

  /// Opens the pages of browser sign-ins.
  final BrowserOpener browserOpener;

  /// The browser sign-in of a SoundCloud application.
  final PkceSignIn Function(String clientId, String secret) pkceFor;

  /// The browser sign-in at plex.tv.
  final PlexSignIn Function() plexSignIn;

  /// The offline copies, when the app has them: [resolve] plays a copy
  /// instead of streaming, and podcasts download their new episodes into it.
  DownloadService? downloads;

  /// How downloads behave; null where there are none.
  DownloadSettings? downloadSettings;

  /// The settings a source added now starts with.
  SourceSettings newSettings({required bool podcast}) {
    final usual = SourceSettings.usualFor(podcast: podcast);
    final chosen = downloadSettings;
    if (!podcast || chosen == null) return usual;
    return usual.copyWith(
      autoDownload: chosen.autoDownload,
      keepEpisodes: chosen.keepEpisodes,
      deleteListened: chosen.deletePlayed,
    );
  }

  final List<_Remote> _remotes = [];
  bool _disposed = false;
  bool _watchingLocalVideos = false;

  /// The remote sources, in the order they were added.
  List<RemoteSourceConfig> get remotes => [
    for (final remote in _remotes) remote.config,
  ];

  /// Whether a podcast source (an RSS feed, Audiobookshelf) is added, so new
  /// episodes can come up.
  bool get hasPodcastSource =>
      _remotes.any((remote) => remote.config.holdsPodcasts);

  /// Keeps the video sources in step with the videos of the sources.
  void _watchVideos(MediaLibrary videos) => videos.addListener(_mergeVideos);

  Timer? _mergeTimer;

  /// Merges at most every 300 ms while a source is still adding pages, so a
  /// big server doesn't re-sort every video after each page.
  void _mergeVideos() {
    if (_disposed) return;
    if (_remotes.any((remote) => remote.videos.scanning)) {
      _mergeTimer ??= Timer(const Duration(milliseconds: 300), () {
        _mergeTimer = null;
        _mergeVideosNow();
      });
      return;
    }
    _mergeTimer?.cancel();
    _mergeTimer = null;
    _mergeVideosNow();
  }

  void _mergeVideosNow() {
    if (_disposed) return;
    // An episode knows its show and season; a movie has neither.
    bool episode(TrackTags t) => t.artist != null && t.album != null;
    final views = localFolders;
    final every = [
      if (views == null) ...?localVideos?.tracks,
      if (views != null) ...[
        ...views.otherVideos.tracks,
        ...views.movies.tracks,
        ...views.shows.tracks,
      ],
      for (final remote in _remotes) ...remote.videos.tracks,
    ];
    allMovies.replaceWith([
      for (final t in every)
        if (!episode(t)) t,
    ]);
    allShows.replaceWith([
      for (final t in every)
        if (episode(t)) t,
    ]);
    for (final remote in _remotes) {
      remote.movies.replaceWith([
        for (final t in remote.videos.tracks)
          if (!episode(t)) t,
      ]);
      remote.shows.replaceWith([
        for (final t in remote.videos.tracks)
          if (episode(t)) t,
      ]);
    }
  }

  /// Whether the source with [id] is loading its tracks.
  bool isLoading(String id) => switch (_find(id)) {
    final remote? when remote.config.onlyBooks => remote.books.scanning,
    final remote? when remote.config.onlyVideos => remote.videos.scanning,
    final remote => remote?.library.scanning ?? false,
  };

  /// The reason the source with [id] couldn't load, or null.
  SourceFailure? errorOf(String id) => _find(id)?.outage.error;

  /// The name of the source with [id], or null.
  String? nameOf(String id) => _find(id)?.config.name;

  /// The podcast, audiobook or TV show that [paths] are every episode, part
  /// or episode of, or null when they are only some of one, or of several.
  /// This is what the menu of a whole podcast, book or show passes, where
  /// the menu of an episode passes one or a few.
  SourceCollection? collectionOf(Iterable<String> paths) {
    final given = paths.toSet();
    final ids = sourcesOf(given);
    if (given.isEmpty || ids.length != 1) return null;
    final remote = _find(ids.single);
    if (remote == null) return null;
    final first = given.first;
    for (final (kind, library) in [
      if (remote.config.holdsPodcasts)
        (SourceCollectionKind.podcast, remote.library),
      (SourceCollectionKind.book, remote.books),
      (SourceCollectionKind.show, remote.shows),
    ]) {
      final tags = library.tagsOf(first);
      if (tags == null) continue;
      final name = kind == SourceCollectionKind.show ? tags.artist : tags.album;
      if (name == null) return null;
      final all = [
        for (final track in library.tracks)
          if ((kind == SourceCollectionKind.show
                  ? track.artist
                  : track.album) ==
              name)
            track,
      ];
      if (all.length != given.length ||
          !all.every((track) => given.contains(track.path))) {
        return null;
      }
      return SourceCollection(
        kind: kind,
        sourceId: remote.config.id,
        title: name,
        author: kind == SourceCollectionKind.show ? null : tags.artist,
        description: tags.showDescription ?? tags.description,
        tracks: all,
      );
    }
    return null;
  }

  /// The podcast subscribed to on this device that [paths] are episodes of,
  /// or null when they are of none, of several, or of a source that is not
  /// one feed (an Audiobookshelf server holds many podcasts, and has no
  /// subscription here to take away).
  RemoteSourceConfig? subscriptionOf(Iterable<String> paths) {
    final ids = sourcesOf(paths.toSet());
    if (ids.length != 1) return null;
    final config = _find(ids.single)?.config;
    return config?.type == RemoteSourceType.podcast ? config : null;
  }

  /// The podcast of a server that [paths] are episodes of, which can be
  /// unsubscribed from there; null when they are of none or of several. A
  /// feed subscribed to on this device is a source of its own instead (see
  /// [subscriptionOf]).
  ServerPodcast? serverPodcastOf(Iterable<String> paths) {
    final given = paths.toSet();
    final ids = sourcesOf(given);
    if (given.isEmpty || ids.length != 1) return null;
    final remote = _find(ids.single);
    if (remote?.config.type != RemoteSourceType.audiobookshelf) return null;
    // An episode's id is its library item's, then its file's.
    String? itemOf(String path) =>
        SourceLocation.parse(path)?.itemId.split("|").first;
    final items = {for (final path in given) itemOf(path)};
    if (items.length != 1 || given.any(isBook)) return null;
    final tags = remote!.library.tagsOf(given.first);
    final title = tags?.album;
    if (title == null) return null;
    return ServerPodcast(
      sourceId: remote.config.id,
      server: remote.config.name,
      itemId: items.single!,
      title: title,
      episodes: [
        for (final track in remote.library.tracks)
          if (itemOf(track.path) == items.single) track.path,
      ],
    );
  }

  /// Asks the server of the source [id] to check its podcasts' feeds, then
  /// reads it anew. With [paths], only the podcasts they are episodes of are
  /// checked. A source whose server can't be asked is only read anew.
  Future<void> checkForNewEpisodes(
    String id, {
    Iterable<String> paths = const [],
  }) async {
    final items = {
      for (final path in paths)
        if (!isBook(path))
          if (SourceLocation.parse(path) case final location?
              when location.sourceId == id)
            location.itemId.split("|").first,
    };
    // Books and other sources' episodes have no feed to check here.
    if (paths.isEmpty || items.isNotEmpty) {
      await _checkFeeds(id, items.isEmpty ? null : items);
    }
    if (!_disposed) await reload(id);
  }

  /// A check that fails is only logged: the source is read anew either way,
  /// which says what is wrong with a server that can't be reached.
  Future<void> _checkFeeds(String id, Set<String>? items) async {
    final remote = _find(id);
    if (remote == null) return;
    try {
      final login = await _login(id);
      if (login == null || _disposed) return;
      final connection = remoteFactory(remote.config, login.password);
      try {
        if (connection case final ChecksForNewEpisodes server) {
          await server.checkForNewEpisodes(podcastIds: items);
        }
      } finally {
        connection.close();
      }
    } on Object catch (error) {
      Arcane.log(
        "Could not check for new episodes",
        metadata: {"source": id, "error": "$error"},
      );
    }
  }

  /// The downloads of [podcast]'s episodes, also of those its server no
  /// longer lists.
  Iterable<DownloadRecord> _recordsOf(ServerPodcast podcast) => [
    for (final record in downloads?.records ?? const <DownloadRecord>[])
      if (record.group == podcast.sourceId &&
          SourceLocation.parse(record.location)?.itemId.split("|").first ==
              podcast.itemId)
        record,
  ];

  /// How many finished downloads [podcast] has, and the space they use.
  ({int count, int bytes}) downloadsOfPodcast(ServerPodcast podcast) {
    final done = _recordsOf(podcast).where((record) => record.isDone);
    return (
      count: done.length,
      bytes: done.fold(0, (sum, record) => sum + record.bytes),
    );
  }

  /// Unsubscribes [podcast]'s server from it, then reads the server anew.
  /// With [deleteFiles] the server deletes its episode files; with
  /// [removeDownloads] the copies on this device go too. Nothing is removed
  /// here when the server refuses, which throws.
  Future<void> unsubscribeFromServer(
    ServerPodcast podcast, {
    required bool deleteFiles,
    required bool removeDownloads,
  }) async {
    final remote = _find(podcast.sourceId);
    if (remote == null) {
      throw SourceException.problem(
        SourceProblem.sourceRemoved,
        subject: podcast.sourceId,
      );
    }
    final login = await _login(podcast.sourceId);
    if (login == null) {
      throw SourceException.problem(
        SourceProblem.noSavedPassword,
        subject: remote.config.name,
      );
    }
    final connection = remoteFactory(remote.config, login.password);
    try {
      if (connection case final UnsubscribesFromPodcasts server) {
        await server.unsubscribePodcast(
          podcast.itemId,
          deleteFiles: deleteFiles,
        );
      }
    } finally {
      connection.close();
    }
    if (removeDownloads) {
      await downloads?.remove([
        for (final record in _recordsOf(podcast)) record.location,
      ]);
    }
    await reload(podcast.sourceId);
  }

  /// The picture of [collection]: its show's or book's own, where the server
  /// has one, else its first track's. Null when it has none or can't be got.
  Future<Uint8List?> collectionCover(SourceCollection collection) async {
    final first = collection.tracks.first;
    final url = collection.kind == SourceCollectionKind.book
        ? first.imageUrl
        : first.showImageUrl ?? first.imageUrl;
    if (url == null) return artwork(first.path);
    final cached = _sourceCovers[url];
    if (cached != null) return cached;
    try {
      final bytes = await artworkGet(Uri.parse(url));
      if (bytes != null) _sourceCovers[url] = bytes;
      return bytes;
    } on Object catch (error) {
      Arcane.log(
        "Could not get the cover",
        metadata: {"source": collection.sourceId, "error": "$error"},
        level: Level.warning,
        module: "LibrarySourceManager",
      );
      return null;
    }
  }

  /// The kind of the source with [id], or null.
  RemoteSourceType? typeOf(String id) => _find(id)?.config.type;

  /// Whether what the source with [id] of the tree lists can't load until its
  /// server is given a password again, which is [edit]ing it with the new one.
  /// Something else of the same server may still be refused, or load.
  bool needsLogin(String id) {
    final remote = _serverOf(id);
    if (remote == null) return false;
    final outage = id.startsWith(bookSourcePrefix)
        ? remote.booksOutage
        : id.startsWith(videoSourcePrefix)
        ? _videoTrouble(remote)
        : remote.outage;
    return outage?.needsLogin ?? false;
  }

  /// Why the videos of [remote] can't be shown. What a server gave before it
  /// failed is shown; it is listed without any only while it is out of reach.
  static _Outage? _videoTrouble(_Remote remote) => remote.config.onlyVideos
      ? remote.outage
      : !remote.videos.isEmpty || remote.videosLoaded
      ? null
      : remote.videosOutage.error != null
      ? remote.videosOutage
      : remote.outage;

  /// The remote source that lists the source with [id] of the tree, whatever
  /// it lists of it; null for a local one. Unlike [remoteOf], also for the
  /// movies and shows of a server, which can't be edited or removed as if
  /// they were the server.
  RemoteSourceConfig? serverOf(String id) => _serverOf(id)?.config;

  _Remote? _serverOf(String id) {
    if (id.startsWith(videoSourcePrefix)) {
      return _find(id.substring(videoSourcePrefix.length).split(":").first);
    }
    return _find(
      id.startsWith(bookSourcePrefix)
          ? id.substring(bookSourcePrefix.length)
          : id,
    );
  }

  /// The remote source that the source with [id] is of: [id] itself, the
  /// server whose audiobooks it lists, or the share of videos only whose
  /// movies or shows it lists. Null for a local one.
  RemoteSourceConfig? remoteOf(String id) {
    final config = serverOf(id);
    return id.startsWith(videoSourcePrefix) && !(config?.onlyVideos ?? false)
        ? null
        : config;
  }

  _Remote? _find(String id) {
    for (final remote in _remotes) {
      if (remote.config.id == id) return remote;
    }
    return null;
  }

  _Remote _addRemote(RemoteSourceConfig config) {
    final remote = _Remote(config);
    _watchVideos(remote.videos);
    return remote;
  }

  /// Reads the folders and sources saved last time.
  Future<void> restore() async {
    for (final timer in _refreshTimers.values) {
      timer.cancel();
    }
    _refreshTimers.clear();
    for (final remote in _remotes) {
      // What it is still reading is of no more use.
      remote.generation++;
      for (final outage in remote.outages) {
        outage.cancelRetry();
      }
      remote.videos.removeListener(_mergeVideos);
      remote.library.removeListener(_combine);
      remote.books.removeListener(_combine);
    }
    _remotes.clear();
    if (!_watchingLocalVideos) {
      _watchingLocalVideos = true;
      // The views follow the local libraries; follow them instead.
      if (_localFolders case final views? when identical(views.local, local)) {
        _follow(views);
      } else {
        localVideos?.addListener(_mergeVideos);
        local.addListener(_combine);
      }
    }
    final saved = store.getString(_sourcesKey);
    if (saved != null) {
      try {
        for (final json in jsonDecode(saved) as List<dynamic>) {
          _remotes.add(
            _addRemote(
              RemoteSourceConfig.fromJson(json as Map<String, dynamic>),
            ),
          );
        }
      } on Object catch (error) {
        Arcane.log(
          "Could not read the library sources",
          metadata: {"error": "$error"},
          level: Level.warning,
          module: "LibrarySourceManager",
        );
      }
    }
    for (final remote in _remotes) {
      remote.library.addListener(_combine);
      remote.books.addListener(_combine);
    }
    _mergeVideos();
    _combine();
    notifyListeners();
    unawaited(localFolders?.loadProgress());
  }

  Future<void> _save() async {
    await store.setString(
      _sourcesKey,
      jsonEncode([for (final remote in _remotes) remote.config.toJson()]),
    );
  }

  static String _credentialKey(String id) => "source:$id";

  /// The saved login of the source [id], or null when there is none. Throws a
  /// [SourceException] when the store of logins can't be read. A podcast feed
  /// has no sign-in, so none is saved for it.
  Future<RemoteLogin?> _login(String id) async =>
      _find(id)?.config.type == RemoteSourceType.podcast
      ? const RemoteLogin(podcastUser, "")
      : await credentials.read(_credentialKey(id));

  /// [_login], but null also when the store of logins can't be read, for what
  /// does without.
  Future<RemoteLogin?> _loginIfReadable(String id) async {
    try {
      return await _login(id);
    } on SourceException {
      return null;
    }
  }

  /// The saved password of the source [id], or null when there is none.
  /// Throws a [SourceException] when the store of logins can't be read.
  /// Never to be shown or logged.
  Future<String?> savedPassword(String id) async =>
      (await _login(id))?.password;

  // --- Remote sources -------------------------------------------------------

  /// Adds a Navidrome/Subsonic server. Throws what [check] throws when the
  /// server can't be used, and then adds nothing.
  Future<RemoteSourceConfig> addNavidrome({
    required String name,
    required String server,
    required String user,
    required String password,
    SourceSettings? settings,
  }) async {
    final config = RemoteSourceConfig(
      id: "navidrome-${DateTime.now().microsecondsSinceEpoch}",
      type: RemoteSourceType.navidrome,
      name: name.trim().isEmpty ? SubsonicClient.normalizeServer(server) : name,
      server: SubsonicClient.normalizeServer(server),
      user: user,
      settings: settings,
    );
    await check(config, password);
    await credentials.write(
      _credentialKey(config.id),
      RemoteLogin(user, password),
    );
    _remotes.add(_track(_addRemote(config)));
    notifyListeners();
    await _save();
    return config;
  }

  /// Adds a Plex Media Server, signed in with its `X-Plex-Token`. Throws
  /// what [check] throws when the server can't be used, and then adds
  /// nothing.
  Future<RemoteSourceConfig> addPlex({
    required String name,
    required String server,
    required String token,
    String? account,
    SourceSettings? settings,
  }) async {
    final config = RemoteSourceConfig(
      id: "plex-${DateTime.now().microsecondsSinceEpoch}",
      type: RemoteSourceType.plex,
      name: name.trim().isEmpty ? PlexClient.normalizeServer(server) : name,
      server: PlexClient.normalizeServer(server),
      user: plexUser,
      account: account,
      settings: settings,
    );
    await check(config, token);
    await credentials.write(
      _credentialKey(config.id),
      RemoteLogin(plexUser, token),
    );
    _remotes.add(_track(_addRemote(config)));
    notifyListeners();
    await _save();
    return config;
  }

  /// Adds a Jellyfin server, signed in with a user name and password. Throws
  /// what [check] throws when the server can't be used, and then adds
  /// nothing.
  Future<RemoteSourceConfig> addJellyfin({
    required String name,
    required String server,
    required String user,
    required String password,
    SourceSettings? settings,
  }) async {
    final config = RemoteSourceConfig(
      id: "jellyfin-${DateTime.now().microsecondsSinceEpoch}",
      type: RemoteSourceType.jellyfin,
      name: name.trim().isEmpty ? JellyfinClient.normalizeServer(server) : name,
      server: JellyfinClient.normalizeServer(server),
      user: user,
      settings: settings,
    );
    await check(config, password);
    await credentials.write(
      _credentialKey(config.id),
      RemoteLogin(user, password),
    );
    _remotes.add(_track(_addRemote(config)));
    notifyListeners();
    await _save();
    return config;
  }

  /// Subscribes to the podcast at the RSS feed [feed]. Throws when the feed
  /// can't be read, and then adds nothing. The name defaults to the
  /// podcast's title.
  Future<RemoteSourceConfig> addPodcast({
    required String name,
    required String feed,
    SourceSettings? settings,
  }) async {
    final normalized = RssClient.normalizeFeed(feed);
    var title = name.trim();
    final client = RssClient(feed: normalized);
    try {
      final podcast = await client.podcast();
      if (title.isEmpty) title = podcast.title;
    } finally {
      client.close();
    }
    final config = RemoteSourceConfig(
      id: "podcast-${DateTime.now().microsecondsSinceEpoch}",
      type: RemoteSourceType.podcast,
      name: title,
      server: normalized,
      user: podcastUser,
      settings: settings,
    );
    _remotes.add(_track(_Remote(config)));
    notifyListeners();
    await _save();
    return config;
  }

  /// The "user" of a podcast feed, which has no sign-in.
  static const podcastUser = "feed";

  /// Adds the podcasts of an Audiobookshelf server, signed in with an API
  /// token. Throws what [check] throws, and then adds nothing.
  Future<RemoteSourceConfig> addAudiobookshelf({
    required String name,
    required String server,
    required String token,
    SourceSettings? settings,
  }) async {
    final normalized = AudiobookshelfClient.normalizeServer(server);
    final config = RemoteSourceConfig(
      id: "audiobookshelf-${DateTime.now().microsecondsSinceEpoch}",
      type: RemoteSourceType.audiobookshelf,
      name: name.trim().isEmpty ? normalized : name,
      server: normalized,
      user: plexUser,
      settings: settings,
    );
    await check(config, token);
    await credentials.write(
      _credentialKey(config.id),
      RemoteLogin(plexUser, token),
    );
    _remotes.add(_track(_Remote(config)));
    notifyListeners();
    await _save();
    return config;
  }

  /// The remote sources whose servers can subscribe to a podcast: those
  /// with a saved sign-in whose remote can, in the order they were added.
  Future<List<RemoteSourceConfig>> podcastSubscribers() async {
    final subscribers = <RemoteSourceConfig>[];
    for (final remote in _remotes) {
      final config = remote.config;
      final login = await _loginIfReadable(config.id);
      if (login == null) continue;
      final candidate = remoteFactory(config, login.password);
      try {
        if (candidate is SubscribesToPodcasts) subscribers.add(config);
      } finally {
        candidate.close();
      }
    }
    return subscribers;
  }

  /// Subscribes the server of the source with [id] to the podcast at the RSS
  /// feed [feed], which must be one of [podcastSubscribers]. The name
  /// defaults to the podcast's title, as in [addPodcast]. Throws when the
  /// source was removed, has no saved sign-in, or its server can't or won't
  /// subscribe. The source is then looked at again, so the podcast shows in
  /// it without waiting for its next refresh.
  Future<void> subscribePodcast({
    required String id,
    required String name,
    required String feed,
  }) async {
    final remote = _find(id);
    if (remote == null) {
      throw SourceException.problem(
        SourceProblem.sourceRemoved,
        subject: id,
      );
    }
    final login = await _login(id);
    if (login == null) {
      throw SourceException.problem(
        SourceProblem.noSavedPassword,
        subject: remote.config.name,
      );
    }
    final connection = remoteFactory(remote.config, login.password);
    try {
      if (connection case final SubscribesToPodcasts subscriber) {
        final normalized = RssClient.normalizeFeed(feed);
        var title = name.trim();
        if (title.isEmpty) {
          final client = RssClient(feed: normalized);
          try {
            title = (await client.podcast()).title;
          } finally {
            client.close();
          }
        }
        await subscriber.subscribePodcast(title, normalized);
      } else {
        throw SourceException.problem(
          SourceProblem.cannotSubscribe,
          subject: remote.config.name,
        );
      }
    } finally {
      connection.close();
    }
    await _refresh(remote);
  }

  /// The "user" of a Plex source, which signs in with a token alone.
  static const plexUser = "token";

  /// Signs in at plex.tv in the user's browser: the token, the address of
  /// the first server of their account (or null), and the users of their
  /// Plex Home to choose from.
  Future<({String token, String? server, List<PlexUser> users})>
  signInToPlex() async {
    final signIn = plexSignIn();
    try {
      final token = await signIn.signIn(browserOpener);
      final servers = await signIn.servers(token);
      final users = await signIn.homeUsers(token);
      return (
        token: token,
        server: servers.isEmpty ? null : servers.first,
        users: users,
      );
    } finally {
      signIn.close();
    }
  }

  /// The Plex Home users of the saved source [id], with the token it is
  /// signed in with, so that its user can be changed without signing in at
  /// plex.tv again. Null when [id] is not a Plex source or has no token.
  Future<({String token, List<PlexUser> users})?> plexHomeUsers(
    String id,
  ) async {
    final remote = _find(id);
    if (remote == null || remote.config.type != RemoteSourceType.plex) {
      return null;
    }
    final token = (await _login(id))?.password;
    if (token == null || token.isEmpty) return null;
    final signIn = plexSignIn();
    try {
      return (token: token, users: await signIn.homeUsers(token));
    } finally {
      signIn.close();
    }
  }

  /// The token that presents as [user] of the Plex Home [token] belongs to,
  /// given their [pin] when they have one.
  Future<String> switchPlexUser(
    String token,
    PlexUser user, {
    String? pin,
  }) async {
    final signIn = plexSignIn();
    try {
      return await signIn.switchUser(token, user, pin: pin);
    } finally {
      signIn.close();
    }
  }

  /// Adds a SoundCloud profile with the user's own application key: [profile]
  /// is its URL, [clientId] and [clientSecret] the key of an application they
  /// registered (which needs a SoundCloud Pro subscription). Throws what
  /// [check] throws, and then adds nothing.
  Future<RemoteSourceConfig> addSoundCloud({
    required String name,
    required String profile,
    required String clientId,
    required String clientSecret,
    bool browserSignIn = false,
    SourceSettings? settings,
  }) async {
    final normalized = browserSignIn
        ? "https://soundcloud.com/you"
        : SoundCloudClient.normalizeProfile(profile);
    final config = RemoteSourceConfig(
      id: "soundcloud-${DateTime.now().microsecondsSinceEpoch}",
      type: RemoteSourceType.soundcloud,
      name: name.trim().isEmpty ? normalized : name,
      server: normalized,
      user: clientId.trim(),
      settings: settings,
    );
    var password = clientSecret.trim();
    if (browserSignIn) {
      final tokens = await pkceFor(config.user, password).signIn(browserOpener);
      password = SoundCloudCredentials(password, tokens: tokens).encode();
    }
    password = await _checked(config, password);
    await credentials.write(
      _credentialKey(config.id),
      RemoteLogin(config.user, password),
    );
    _remotes.add(_track(_addRemote(config)));
    notifyListeners();
    await _save();
    return config;
  }

  /// Adds a folder on a Samba or WebDAV share: [url] is the folder's, and a
  /// guest has an empty [user] and [password]. The name defaults to the
  /// folder's, or the server's. Throws what [check] throws, and then adds
  /// nothing.
  Future<RemoteSourceConfig> addShare({
    required RemoteSourceType type,
    required String name,
    required String url,
    required String user,
    required String password,
    FolderKind kind = FolderKind.mixed,
    SourceSettings? settings,
  }) async {
    final server = _shareServer(url);
    final folder = RemoteLocation.tryParse(server);
    final called = name.trim().isNotEmpty
        ? name
        : switch (folder?.name) {
            null || "" => folder?.host ?? server,
            final last => last,
          };
    final config = RemoteSourceConfig(
      id: "${type.name}-${DateTime.now().microsecondsSinceEpoch}",
      type: type,
      name: called,
      server: server,
      user: user,
      kind: kind,
      settings: settings,
    );
    await check(config, password);
    await credentials.write(
      _credentialKey(config.id),
      RemoteLogin(user, password),
    );
    _remotes.add(_track(_addRemote(config)));
    notifyListeners();
    await _save();
    return config;
  }

  /// [url] as it is saved: without a name or password.
  static String _shareServer(String url) {
    final location = RemoteLocation.tryParse(url);
    return location == null || location.uri.userInfo.isEmpty
        ? url.trim()
        : location.display;
  }

  /// The URL of the item of a share at [location], with the login in it, or
  /// null when it isn't a share's or plays from a download. Never to be
  /// logged or saved.
  Future<String?> shareUrl(String location) async {
    return isShareItem(location) ? resolve(location) : null;
  }

  /// Whether [location] is played from a share.
  bool isShareItem(String location) =>
      (_remoteOf(location)?.config.type.isShare ?? false) &&
      !isDownloaded(location);

  static String _normalizeServer(RemoteSourceType type, String server) =>
      switch (type) {
        RemoteSourceType.navidrome => SubsonicClient.normalizeServer(server),
        RemoteSourceType.soundcloud => SoundCloudClient.normalizeProfile(
          server,
        ),
        RemoteSourceType.plex => PlexClient.normalizeServer(server),
        RemoteSourceType.jellyfin => JellyfinClient.normalizeServer(server),
        RemoteSourceType.podcast => RssClient.normalizeFeed(server),
        RemoteSourceType.audiobookshelf => AudiobookshelfClient.normalizeServer(
          server,
        ),
        RemoteSourceType.smb || RemoteSourceType.webdav => _shareServer(server),
      };

  /// Changes a source. [password] null keeps the saved one. Throws when the
  /// changed source can't be used, or the store of logins can't be when the
  /// change needs it, and then changes nothing.
  ///
  /// What the change makes stale is read again, which can take long; without
  /// [awaitReread] this ends once the change is saved.
  Future<void> edit(
    String id, {
    String? name,
    String? server,
    String? user,
    String? account,
    String? password,
    FolderKind? kind,
    SourceSettings? settings,
    bool browserSignIn = false,
    bool awaitReread = true,
  }) async {
    final remote = _find(id);
    if (remote == null) return;
    final changed = remote.config.copyWith(
      settings: settings,
      name: name,
      server: server == null
          ? null
          : _normalizeServer(remote.config.type, server),
      user: user,
      account: account,
      kind: kind,
    );
    final loginChanged =
        password != null || browserSignIn || changed.user != remote.config.user;
    final reconnect = loginChanged || changed.server != remote.config.server;
    var newPassword =
        password ?? (reconnect ? (await _login(id))?.password : null) ?? "";
    if (browserSignIn && remote.config.type == RemoteSourceType.soundcloud) {
      // The client secret stays; the tokens are asked for anew.
      final secret = SoundCloudCredentials.parse(newPassword).secret;
      final tokens = await pkceFor(changed.user, secret).signIn(browserOpener);
      newPassword = SoundCloudCredentials(secret, tokens: tokens).encode();
    }
    if (reconnect) await check(changed, newPassword);
    if (loginChanged) {
      await credentials.write(
        _credentialKey(id),
        RemoteLogin(changed.user, newPassword),
      );
    }
    final settingsChanged = changed.settings != remote.config.settings;
    // A source that was read, or tried, is on screen: nothing else asks for
    // it again once it is saved, so it is read again here.
    final booksRunning =
        remote.openingBooks != null || remote._ownBooksOutage.error != null;
    final videosRunning =
        remote.openingVideos != null || remote._ownVideosOutage.error != null;
    final wasOpened =
        remote.loaded ||
        remote.outage.error != null ||
        remote.opening != null ||
        booksRunning ||
        videosRunning ||
        (changed.type.isShare && (remote.videosLoaded || remote.booksLoaded));
    final reread = reconnect || changed.kind != remote.config.kind;
    final otherUser =
        changed.server != remote.config.server ||
        changed.user != remote.config.user;
    remote.config = changed;
    // Called at once, so that nothing that goes on for the old one is taken
    // for the new one's.
    final told = otherUser ? onSourceChanged?.call(id) : null;
    if (_refreshStarted && (settingsChanged || reread)) {
      // The next look is one interval from now.
      _scheduleRefresh(
        remote,
        firstAfter: changed.settings.refreshEvery,
        atStart: false,
      );
    }
    if (reread) {
      // Its tracks may be another server's, or of another kind, now.
      remote.generation++;
      remote.opening = null;
      remote.openingBooks = null;
      remote.openingVideos = null;
      for (final outage in remote.outages) {
        outage.end();
      }
      remote.loaded = false;
      remote.videosLoaded = false;
      remote.booksLoaded = false;
      remote.playlists = const {};
      remote.library.abandon();
      remote.videos.abandon();
      remote.books.abandon();
    }
    notifyListeners();
    await told;
    await _save();
    if (!reread) return;
    Future<void> readAgain() async {
      if (wasOpened) await reload(id);
      if (booksRunning) await openBooks(id);
      // Videos are listed once there are some, so they are looked for now.
      if (videosRunning || (changed.type.isShare && _refreshStarted)) {
        await openVideos(id);
      }
    }

    final reading = readAgain();
    if (awaitReread) {
      await reading;
    } else {
      unawaited(reading);
    }
  }

  /// Asks the user for the login of a share source; set by the app. Without
  /// it nobody is asked.
  RemoteLoginPrompt? loginPrompt;

  /// The sign-ins going on, by the id of the source.
  final Map<String, _SignIn> _signingIn = {};

  /// Asks for the login of the share source the item at [location] is of,
  /// when [error], which opening the item threw, is for want of one: the
  /// server refuses the saved login, there is none, or it no longer lets
  /// guests in. What is entered is checked and saved to that source, and asked
  /// for again until the server takes it or the user cancels.
  ///
  /// Only for an item the user plays: nothing else may ask. Requests for the
  /// same source made meanwhile share the question and its answer. It is asked
  /// while [isWanted] says so for any of them, and [onChecking] hears when a
  /// login is being tried on the server.
  Future<ShareSignIn> signInToShare(
    String location,
    Object error, {
    bool Function()? isWanted,
    void Function({required bool checking})? onChecking,
  }) async {
    final config = _remoteOf(location)?.config;
    final folder = config == null || !config.type.isShare
        ? null
        : RemoteLocation.tryParse(config.server);
    if (config == null || folder == null || loginPrompt == null) {
      return ShareSignIn.unavailable;
    }
    // A Samba share closed to the account answers as if the file were missing.
    final refused = switch (ShareProbe.problemOf(
      ShareStep.folder,
      folder,
      error,
    )) {
      ShareProblem.folderForbidden || ShareProblem.folderNotFound => true,
      _ => false,
    };
    if (!refused) return ShareSignIn.unavailable;
    final id = config.id;
    if (_signingIn[id] case final running?) {
      running.join(isWanted, onChecking);
      return running.result;
    }
    final signIn = _signingIn[id] = _SignIn()..join(isWanted, onChecking);
    return signIn.result = _askForLogin(signIn, id, folder, error).whenComplete(
      () {
        _signingIn.remove(id);
      },
    );
  }

  Future<ShareSignIn> _askForLogin(
    _SignIn signIn,
    String id,
    RemoteLocation folder,
    Object error,
  ) async {
    final config = _find(id)!.config;
    final RemoteLogin? stored;
    try {
      stored = await _login(id);
    } on SourceException catch (failure) {
      // What is saved may be right, so nothing is asked that would replace it.
      return _signInFailed(id, failure);
    }
    final saved = stored;
    final guest = config.user.isEmpty;
    final clear = error is RemoteAuthException;
    // The login to start with, and why it was refused.
    var login = guest ? null : saved ?? RemoteLogin(config.user, "");
    String? problem;
    // A server may show a guest the folder and still refuse the file, so a
    // guest who is plainly refused is asked at once. Otherwise the folder
    // tells whether the login is at fault, or only the one file.
    if (saved != null && !(guest && clear)) {
      try {
        await signIn.checking(() => check(config, saved.password));
        // The login works. It may have been put right since the item was tried.
        return clear ? ShareSignIn.signedIn : ShareSignIn.unavailable;
      } on RemoteAuthException catch (refusal) {
        if (!guest) problem = refusal.message;
      } on Object catch (failure) {
        return _signInFailed(id, failure);
      }
    }
    while (true) {
      final remote = _find(id);
      final prompt = loginPrompt;
      if (_disposed || remote == null || prompt == null || !signIn.isWanted) {
        return ShareSignIn.unavailable;
      }
      final RemoteLogin? entered;
      try {
        entered = await prompt(
          RemoteLoginRequest(
            folder.server,
            source: remote.config.name,
            login: login,
            error: problem,
            isWanted: () => signIn.isWanted,
          ),
        );
      } on RemoteLoginNotAsked {
        return ShareSignIn.unavailable;
      } on RemoteLoginPostponed {
        return ShareSignIn.later;
      }
      if (entered == null) return ShareSignIn.cancelled;
      if (_disposed || _find(id) == null) return ShareSignIn.unavailable;
      try {
        final RemoteLogin(:user, :password) = entered;
        await signIn.checking(
          () => edit(id, user: user, password: password, awaitReread: false),
        );
        return ShareSignIn.signedIn;
      } on RemoteAuthException catch (refusal) {
        login = entered;
        problem = refusal.message;
      } on Object catch (failure) {
        return _signInFailed(id, failure);
      }
    }
  }

  ShareSignIn _signInFailed(String id, Object failure) {
    Arcane.log(
      "Could not check the login of a network share",
      // An error from a share may quote its URL, password and all.
      metadata: {"source": id, "error": Redaction.redactError(failure)},
      level: Level.warning,
      module: "LibrarySourceManager",
    );
    return ShareSignIn.unavailable;
  }

  /// Takes the source away; the password is forgotten too.
  Future<void> remove(String id) async {
    final remote = _find(id);
    if (remote == null) return;
    _remotes.remove(remote);
    _refreshTimers.remove(id)?.cancel();
    for (final outage in remote.outages) {
      outage.cancelRetry();
    }
    remote.videos.removeListener(_mergeVideos);
    remote.library.removeListener(_combine);
    remote.books.removeListener(_combine);
    remote.library.dispose();
    remote.videos.dispose();
    remote.movies.dispose();
    remote.shows.dispose();
    remote.books.dispose();
    _mergeVideos();
    _combine();
    notifyListeners();
    await _save();
    await credentials.delete(_credentialKey(id));
    await removeSourceDownloads(id);
  }

  /// How many finished downloads the source [id] has, and the space they use.
  ({int count, int bytes}) downloadsOf(String id) {
    var count = 0;
    var bytes = 0;
    for (final record in downloads?.records ?? const <DownloadRecord>[]) {
      if (record.group == id && record.isDone) {
        count++;
        bytes += record.bytes;
      }
    }
    return (count: count, bytes: bytes);
  }

  /// Deletes every download of the source [id], finished or not.
  Future<void> removeSourceDownloads(String id) async {
    final service = downloads;
    if (service == null) return;
    await service.remove([
      for (final record in service.records)
        if (record.group == id) record.location,
    ]);
  }

  /// [check], and the password to save: refreshed when the check refreshed
  /// the sign-in.
  Future<String> _checked(RemoteSourceConfig config, String password) async {
    final remote = remoteFactory(config, password);
    try {
      await remote.check();
      return (remote is RefreshesCredentials
              ? (remote as RefreshesCredentials).refreshedPassword
              : null) ??
          password;
    } finally {
      remote.close();
    }
  }

  /// Saves the sign-in that [remote] refreshed while it was used. It is whole,
  /// and the server no longer takes the one before it, so it is saved even when
  /// that can't be read. A failure is only logged, by the store.
  Future<void> _keepRefreshed(String id, RemoteLibrarySource remote) async {
    final refreshed = remote is RefreshesCredentials
        ? (remote as RefreshesCredentials).refreshedPassword
        : null;
    final remoteSource = _find(id);
    if (refreshed == null || remoteSource == null) return;
    final login = await _loginIfReadable(id);
    try {
      await credentials.write(
        _credentialKey(id),
        RemoteLogin(login?.user ?? remoteSource.config.user, refreshed),
      );
    } on SourceException {
      return;
    }
  }

  /// Throws when [config] can't be connected to with [password].
  Future<void> check(RemoteSourceConfig config, String password) async {
    final remote = remoteFactory(config, password);
    try {
      await remote.check();
    } finally {
      remote.close();
    }
  }

  /// Loads the tracks of the source with [id], unless that was done
  /// already. A failure is kept for [errorOf] and shown in the tree's pane.
  Future<void> open(String id) {
    final remote = _find(id);
    if (remote == null) return Future.value();
    if (remote.config.onlyBooks) return openBooks(id);
    if (remote.config.onlyVideos) return openVideos(id);
    return _startOpening(remote);
  }

  /// Runs [_open], or joins the one that is running.
  Future<void> _startOpening(_Remote remote, {bool quietly = false}) {
    if (remote.opening case final running?) return running;
    late final Future<void> load;
    load = _open(remote, quietly: quietly).whenComplete(() {
      if (identical(remote.opening, load)) remote.opening = null;
    });
    return remote.opening = load;
  }

  Future<void> _open(_Remote remote, {required bool quietly}) async {
    final id = remote.config.id;
    if (remote.loaded || remote.library.scanning) return;
    final generation = remote.generation;
    bool stale() => generation != remote.generation;
    final login = await _loginToRead(
      remote,
      remote.outage,
      _startOpening,
      quietly: quietly,
      isStale: stale,
    );
    if (login == null) return;
    final connection = remoteFactory(remote.config, login.password);
    final saved = await _savedProgress(id);
    if (stale()) return connection.close();
    // A refresh may have read it meanwhile; it is emptied for this now.
    if (!quietly) remote.loaded = false;
    try {
      await _fill(
        remote.library,
        remote.outage,
        quietly: quietly,
        isStale: stale,
        (add, isCancelled) => connection.load((tracks) {
          if (stale()) return;
          final shown = saved.isEmpty
              ? tracks
              : [
                  for (final track in tracks)
                    track.progress == null && saved[track.path] != null
                        ? track.withProgress(saved[track.path]!.fraction)
                        : track,
                ];
          add(shown);
          onTracks?.call(shown);
        }, isCancelled),
      );
      if (stale()) return;
      remote.loaded = true;
      remote.outage.end();
      _tellLoaded(id);
      await _listPlaylists(remote, connection, isStale: stale);
    } on Object catch (error) {
      // Not when a refresh read it meanwhile.
      if (!stale() && !remote.loaded) {
        _failed(remote, remote.outage, error, _startOpening);
      }
    } finally {
      await _keepRefreshed(id, connection);
      connection.close();
      if (!_disposed) notifyListeners();
    }
  }

  void _tellLoaded(String id) {
    if (!_disposed) onSourceLoaded?.call(id);
  }

  /// Reads the names of the server's music playlists, which drops the tracks
  /// read of them. A failure leaves the list as it was and is only logged.
  Future<void> _listPlaylists(
    _Remote remote,
    RemoteLibrarySource connection, {
    required bool Function() isStale,
  }) async {
    if (connection is! HasMusicPlaylists || !remote.config.holdsMusic) return;
    try {
      final found = await (connection as HasMusicPlaylists).loadPlaylists();
      if (_disposed || isStale()) return;
      remote.playlists = {
        for (final playlist in found)
          playlist.id: _Playlist(playlist.name, smart: playlist.smart),
      };
    } on Object catch (error) {
      Arcane.log(
        "Could not load the playlists",
        metadata: {"source": remote.config.name, "error": "$error"},
        level: Level.warning,
        module: "LibrarySourceManager",
      );
    }
  }

  /// Lists the playlists of the source [id] without reading its library, so
  /// that they are there before the source is opened. A failure is only
  /// logged; reading the source lists them again.
  Future<void> listPlaylists(String id) async {
    final remote = _find(id);
    if (remote == null || !remote.config.holdsMusic) return;
    final generation = remote.generation;
    bool stale() => generation != remote.generation;
    RemoteLibrarySource? connection;
    try {
      final login = await _login(id);
      if (login == null || _disposed || stale()) return;
      final opened = connection = _connectionTo(remote, login.password);
      final listed = remote.playlists;
      await _listPlaylists(remote, opened, isStale: stale);
      if (!_disposed && !identical(listed, remote.playlists)) {
        notifyListeners();
      }
    } on Object catch (error) {
      Arcane.log(
        "Could not load the playlists",
        metadata: {"source": remote.config.name, "error": "$error"},
        level: Level.warning,
        module: "LibrarySourceManager",
      );
    } finally {
      if (connection != null) {
        await _keepRefreshed(id, connection);
        connection.close();
      }
    }
  }

  /// What the server of the source [sourceId] calls its playlist
  /// [playlistId]; empty when there is none.
  String playlistName(String sourceId, String playlistId) =>
      _find(sourceId)?.playlists[playlistId]?.name ?? "";

  /// Puts those of [paths] that are tracks of the source [sourceId] at the end
  /// of its playlist [playlistId], and gives how many that were; the others
  /// its server does not have. Throws a [SourceException] when the server
  /// does not take them.
  Future<int> addToPlaylist(
    String sourceId,
    String playlistId,
    List<String> paths,
  ) async {
    final remote = _find(sourceId);
    final playlist = remote?.playlists[playlistId];
    if (remote == null || playlist == null || playlist.smart) return 0;
    final listed = {
      for (final other in remote.playlists.values)
        for (final track in other.tracks ?? const <TrackTags>[])
          track.path: track.ratingId,
    };
    final ratingIds = [
      for (final path in paths)
        if (SourceLocation.parse(path)?.sourceId == sourceId)
          ?(remote.itemAt(path)?.ratingId ?? listed[path]),
    ];
    if (ratingIds.isEmpty) return 0;
    final login = await _login(sourceId);
    if (login == null) {
      throw SourceException.problem(
        SourceProblem.noSavedPassword,
        subject: remote.config.name,
      );
    }
    final connection = _connectionTo(remote, login.password);
    try {
      if (connection is! HasMusicPlaylists) return 0;
      await (connection as HasMusicPlaylists).addToPlaylist(
        playlistId,
        ratingIds,
      );
    } finally {
      await _keepRefreshed(sourceId, connection);
      connection.close();
      // What was read is out of date, also when only some were taken.
      if (!_disposed) {
        remote.playlists = {
          ...remote.playlists,
          playlistId: _Playlist(playlist.name, smart: false),
        };
        notifyListeners();
      }
    }
    return ratingIds.length;
  }

  /// The tracks of the playlist [playlistId] of the source [sourceId], read
  /// unless that was done already. A failure gives null and is shown in their
  /// place.
  Future<List<TrackTags>?> openPlaylist(String sourceId, String playlistId) {
    final remote = _find(sourceId);
    final playlist = remote?.playlists[playlistId];
    if (remote == null || playlist == null || playlist.tracks != null) {
      return Future.value(playlist?.tracks);
    }
    return playlist.reading ??= _readPlaylist(
      remote,
      playlistId,
      playlist,
    ).then((_) => playlist.tracks).whenComplete(() => playlist.reading = null);
  }

  Future<void> _readPlaylist(
    _Remote remote,
    String playlistId,
    _Playlist playlist,
  ) async {
    final id = remote.config.id;
    playlist.error = null;
    RemoteLibrarySource? connection;
    try {
      final login = await _login(id);
      if (_disposed) return;
      if (login == null) {
        playlist.error = SourceFailure.problem(
          SourceProblem.noSavedPassword,
          subject: remote.config.name,
        );
        return;
      }
      final opened = connection = _connectionTo(remote, login.password);
      if (opened is! HasMusicPlaylists) return;
      playlist.tracks = await (opened as HasMusicPlaylists).loadPlaylistTracks(
        playlistId,
      );
    } on Object catch (error) {
      Arcane.log(
        "Could not load a playlist",
        metadata: {"source": remote.config.name, "error": "$error"},
        level: Level.warning,
        module: "LibrarySourceManager",
      );
      playlist.error = sourceFailureOf(error);
    } finally {
      if (connection != null) {
        await _keepRefreshed(id, connection);
        connection.close();
      }
      if (!_disposed) notifyListeners();
    }
  }

  /// Fills [library] with what [producer] hands over, page by page.
  /// [quietly], for a try nobody asked for, it changes only once all of it is
  /// there, and [outage] is shown until then; otherwise until there is
  /// something to show in its place.
  Future<void> _fill(
    MediaLibrary library,
    _Outage outage,
    Future<void> Function(
      void Function(List<TrackTags> tracks) add,
      bool Function() isCancelled,
    )
    producer, {
    required bool quietly,
    required bool Function() isStale,
  }) async {
    if (quietly) {
      final found = <TrackTags>[];
      await producer(found.addAll, () => _disposed || isStale());
      if (!_disposed && !isStale()) library.replaceWith(found);
      return;
    }
    await library.fill(
      (add, isCancelled) => producer((tracks) {
        add(tracks);
        if (outage.error == null || tracks.isEmpty || _disposed) return;
        outage
          ..error = null
          ..needsLogin = false;
        notifyListeners();
      }, isCancelled),
    );
  }

  /// Keeps why something of [remote] could not be read in its [outage], to be
  /// shown, and reads it [again] later, unless that takes a login.
  void _failed(
    _Remote remote,
    _Outage outage,
    Object error,
    Future<void> Function(_Remote remote, {bool quietly}) again,
  ) {
    outage
      ..cancelRetry()
      ..needsLogin = error is RemoteAuthException
      ..error = switch (error) {
        TimeoutException() => const SourceFailure.problem(
          SourceProblem.noAnswer,
        ),
        SocketException(:final message) => SourceFailure.text(message),
        _ => sourceFailureOf(error),
      };
    if (!outage.needsLogin) _retryLater(remote, outage, again);
  }

  /// Reads what [outage] is of [again] in a while, if it is still missing.
  void _retryLater(
    _Remote remote,
    _Outage outage,
    Future<void> Function(_Remote remote, {bool quietly}) again,
  ) {
    outage.cancelRetry();
    if (_disposed || !_remotes.contains(remote)) return;
    outage.retry = Timer(outage.failures++ == 0 ? retryAfter : retryEvery, () {
      outage.retry = null;
      if (_disposed || !_remotes.contains(remote)) return;
      if (outage.error == null) return;
      unawaited(again(remote, quietly: true));
    });
  }

  /// The login to read [remote] with, or null when it can't be read now:
  /// [outage] then says why, unless [isStale].
  Future<RemoteLogin?> _loginToRead(
    _Remote remote,
    _Outage outage,
    Future<void> Function(_Remote remote, {bool quietly}) again, {
    required bool quietly,
    required bool Function() isStale,
  }) async {
    RemoteLogin? login;
    Object? failure;
    try {
      login = await _login(remote.config.id);
    } on Object catch (error) {
      failure = error;
    }
    if (isStale()) return null;
    if (login != null) return login;
    if (quietly) {
      // There was one before, or it would not be tried again by itself: the
      // store of logins can't be read just now.
      _retryLater(remote, outage, again);
    } else if (failure != null) {
      _failed(remote, outage, failure, again);
      if (!_disposed) notifyListeners();
    } else {
      _noLogin(outage, remote.config);
    }
    return null;
  }

  void _noLogin(_Outage outage, RemoteSourceConfig config) {
    outage
      ..cancelRetry()
      ..error = SourceFailure.problem(
        SourceProblem.noSavedPassword,
        subject: config.name,
      )
      ..needsLogin = true;
    notifyListeners();
  }

  /// Tries again, now, what the source with [id] of the tree lists, after it
  /// could not be read.
  Future<void> retry(String id) {
    final server = _serverOf(id)?.config.id;
    if (server == null) return Future.value();
    if (id.startsWith(bookSourcePrefix)) return openBooks(server);
    if (id.startsWith(videoSourcePrefix)) return openVideos(server);
    return open(server);
  }

  /// The connection to [remote], told what a share's names need.
  RemoteLibrarySource _connectionTo(_Remote remote, String password) {
    final connection = remoteFactory(remote.config, password);
    if (connection case final ShareSource share) {
      share.seasonLabel = _seasonLabel;
    }
    return connection;
  }

  String Function(int season) _seasonLabel = (season) => "Season $season";

  /// Loads the videos (movies, episodes) of the source with [id], unless that
  /// was done already or the app lists no videos ([localVideos]). Kept apart
  /// from [open] so that browsing a server's music never waits for its movies,
  /// nor is affected by a failure, after which they are tried again.
  Future<void> openVideos(String id) {
    final remote = _find(id);
    if (remote == null || localVideos == null) return Future.value();
    return _startOpeningVideos(remote);
  }

  /// Runs [_openVideos], or joins the one that is running.
  Future<void> _startOpeningVideos(_Remote remote, {bool quietly = false}) {
    if (remote.openingVideos case final running?) return running;
    late final Future<void> load;
    load = _openVideos(remote, quietly: quietly).whenComplete(() {
      if (identical(remote.openingVideos, load)) remote.openingVideos = null;
    });
    return remote.openingVideos = load;
  }

  Future<void> _openVideos(_Remote remote, {required bool quietly}) async {
    final id = remote.config.id;
    if (remote.videosLoaded ||
        remote.videos.scanning ||
        !remote.config.holdsVideos) {
      return;
    }
    final generation = remote.generation;
    bool stale() => generation != remote.generation;
    final login = await _loginToRead(
      remote,
      remote.videosOutage,
      _startOpeningVideos,
      quietly: quietly,
      isStale: stale,
    );
    if (login == null) return;
    final connection = _connectionTo(remote, login.password);
    // A refresh may have read it meanwhile; it is emptied for this now.
    if (!quietly) remote.videosLoaded = false;
    try {
      await _fill(
        remote.videos,
        remote.videosOutage,
        quietly: quietly,
        isStale: stale,
        (add, isCancelled) => connection.loadVideos((videos) {
          if (stale()) return;
          add(videos);
          onTracks?.call(videos);
        }, isCancelled),
      );
      if (stale()) return;
      remote.videosLoaded = true;
      remote.videosOutage.end();
      try {
        if (connection is HasVideoPlaylists) {
          final playlists = await (connection as HasVideoPlaylists)
              .loadVideoPlaylists();
          if (!stale()) remote.videoPlaylists = playlists;
        }
      } on Object catch (error) {
        Arcane.log(
          "Could not load the playlists",
          metadata: {"source": remote.config.name, "error": "$error"},
          level: Level.warning,
          module: "LibrarySourceManager",
        );
      }
    } on Object catch (error) {
      Arcane.log(
        "Could not load the videos",
        metadata: {"source": remote.config.name, "error": "$error"},
        level: Level.warning,
        module: "LibrarySourceManager",
      );
      if (!stale() && !remote.videosLoaded) {
        _failed(remote, remote.videosOutage, error, _startOpeningVideos);
      }
    } finally {
      await _keepRefreshed(id, connection);
      connection.close();
      if (!_disposed) notifyListeners();
    }
  }

  /// Loads the audiobooks of the source with [id] (a server that has them),
  /// unless that was done already. A failure is shown in their place and does
  /// not affect the podcasts of the source.
  Future<void> openBooks(String id) {
    final remote = _find(id);
    if (remote == null) return Future.value();
    return _startOpeningBooks(remote);
  }

  /// Runs [_openBooks], or joins the one that is running.
  Future<void> _startOpeningBooks(_Remote remote, {bool quietly = false}) {
    if (remote.openingBooks case final running?) return running;
    late final Future<void> load;
    load = _openBooks(remote, quietly: quietly).whenComplete(() {
      if (identical(remote.openingBooks, load)) remote.openingBooks = null;
    });
    return remote.openingBooks = load;
  }

  Future<void> _openBooks(_Remote remote, {required bool quietly}) async {
    final id = remote.config.id;
    if (remote.booksLoaded || remote.books.scanning) return;
    final generation = remote.generation;
    bool stale() => generation != remote.generation;
    final login = await _loginToRead(
      remote,
      remote.booksOutage,
      _startOpeningBooks,
      quietly: quietly,
      isStale: stale,
    );
    if (login == null) return;
    final connection = _connectionTo(remote, login.password);
    if (connection is! HasBooks) {
      connection.close();
      return;
    }
    final saved = await _savedProgress(id);
    if (stale()) return connection.close();
    // A refresh may have read it meanwhile; it is emptied for this now.
    if (!quietly) remote.booksLoaded = false;
    try {
      await _fill(
        remote.books,
        remote.booksOutage,
        quietly: quietly,
        isStale: stale,
        (add, isCancelled) => (connection as HasBooks).loadBooks((tracks) {
          if (stale()) return;
          final shown = _withSaved(tracks, saved);
          add(shown);
          onTracks?.call(shown);
        }, isCancelled),
      );
      if (stale()) return;
      remote.booksLoaded = true;
      remote.booksOutage.end();
      _tellLoaded(id);
    } on Object catch (error) {
      Arcane.log(
        "Could not load the books",
        metadata: {"source": remote.config.name, "error": "$error"},
        level: Level.warning,
        module: "LibrarySourceManager",
      );
      if (!stale() && !remote.booksLoaded) {
        _failed(remote, remote.booksOutage, error, _startOpeningBooks);
      }
    } finally {
      await _keepRefreshed(id, connection);
      connection.close();
      if (!_disposed) notifyListeners();
    }
  }

  /// [tracks] with the progress that was saved here for those the server
  /// gave none for.
  static List<TrackTags> _withSaved(
    List<TrackTags> tracks,
    Map<String, PlaybackProgress> saved,
  ) => saved.isEmpty
      ? tracks
      : [
          for (final track in tracks)
            track.progress == null && saved[track.path] != null
                ? track.withProgress(saved[track.path]!.fraction)
                : track,
        ];

  /// The URL to play for the source location [location]: signed with the
  /// saved login, fresh every time. Throws when the source was removed or
  /// has no saved login.
  Future<String> resolve(String location) async {
    final offline = downloads?.localPathOf(location);
    if (offline != null) return offline;
    final parsed = SourceLocation.parse(location);
    final remote = parsed == null ? null : _find(parsed.sourceId);
    if (parsed == null || remote == null) {
      throw SubsonicException.problem(
        SourceProblem.sourceRemoved,
        subject: location,
      );
    }
    final login = await _login(parsed.sourceId);
    if (login == null) {
      throw RemoteAuthException.problem(
        SourceProblem.noSavedPassword,
        subject: remote.config.name,
      );
    }
    final connection = remoteFactory(remote.config, login.password);
    try {
      return await connection.streamUrl(parsed.itemId);
    } finally {
      await _keepRefreshed(parsed.sourceId, connection);
      connection.close();
    }
  }

  /// What [use] makes of a connection to the source [sourceId], closed after
  /// it. Null, with [use] not called, when there is no such source or no saved
  /// login for it; nobody is asked for one. Throws what [use] does.
  Future<T?> withRemote<T>(
    String sourceId,
    Future<T> Function(RemoteLibrarySource remote) use,
  ) async {
    final login = _disposed || _find(sourceId) == null
        ? null
        : await _login(sourceId);
    // It may have been removed or edited meanwhile.
    final remote = _find(sourceId);
    if (login == null || remote == null) return null;
    final connection = remoteFactory(remote.config, login.password);
    try {
      return await use(connection);
    } finally {
      await _keepRefreshed(sourceId, connection);
      connection.close();
    }
  }

  /// What was saved of how far the user got in the tracks of the source
  /// [sourceId], by location.
  Future<Map<String, PlaybackProgress>> _savedProgress(String sourceId) async {
    try {
      return await progressStore?.call()?.progressWithPrefix(
            SourceLocation.build(sourceId, ""),
          ) ??
          const {};
    } on Object catch (error) {
      Arcane.log(
        "Could not read the saved progress",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "LibrarySourceManager",
      );
      return const {};
    }
  }

  /// Notes that the user got to [position] of the [duration] long source
  /// track [location], or finished it: kept here, shown in the library and,
  /// for a server that wants to know, sent to it. Never throws.
  Future<void> saveProgress(
    String location,
    Duration position,
    Duration duration, {
    bool finished = false,
  }) async {
    final parsed = SourceLocation.parse(location);
    final remote = parsed == null ? null : _find(parsed.sourceId);
    if (duration <= Duration.zero) return;
    // The last seconds of an episode are its credits: it counts as heard.
    final done = finished || duration - position <= const Duration(seconds: 10);
    final progress = PlaybackProgress(position, duration, finished: done);
    if (parsed == null) {
      final views = localFolders;
      if (views != null && views.keepsProgress(location)) {
        await views.saveProgress(location, progress);
      }
      return;
    }
    if (remote == null) return;
    try {
      await progressStore?.call()?.saveProgress(location, progress);
    } on Object catch (error) {
      Arcane.log(
        "Could not save the progress",
        metadata: {"location": location, "error": "$error"},
        level: Level.warning,
        module: "LibrarySourceManager",
      );
    }
    if (_disposed) return;
    if (remote.tagsOf(location) case final tags?) {
      remote.update(tags.withProgress(progress.fraction));
    }
    final settings = remote.config.settings;
    if (settings.deleteListened &&
        remote.config.holdsPodcasts &&
        (done ||
            settings.completion.isCompleted(
              position: position,
              duration: duration,
            )) &&
        downloads?.recordOf(location) != null) {
      await downloads!.remove([location]);
    }
    try {
      final login = await _login(parsed.sourceId);
      if (login == null) return;
      final connection = remoteFactory(remote.config, login.password);
      try {
        if (connection is ReportsProgress) {
          await (connection as ReportsProgress).reportProgress(
            parsed.itemId,
            position,
            duration,
            finished: done,
          );
        }
      } finally {
        await _keepRefreshed(parsed.sourceId, connection);
        connection.close();
      }
    } on Object catch (error) {
      Arcane.log(
        "Could not report the progress",
        metadata: {"location": location, "error": "$error"},
        level: Level.warning,
        module: "LibrarySourceManager",
      );
    }
  }

  /// What the loaded source knows of its track at [location], or null (the
  /// source was not loaded, or has no such track).
  TrackTags? tagsOf(String location) {
    final parsed = SourceLocation.parse(location);
    final remote = parsed == null ? null : _find(parsed.sourceId);
    return remote?.tagsOf(location);
  }

  /// What is known of the item at [location], movies and episodes of shows
  /// included, which [tagsOf] has nothing of.
  TrackTags? itemOf(String location) {
    final parsed = SourceLocation.parse(location);
    final remote = parsed == null ? null : _find(parsed.sourceId);
    return remote?.itemAt(location);
  }

  /// Whether [location] has an offline copy.
  bool isDownloaded(String location) =>
      downloads?.isDownloaded(location) ?? false;

  /// The download of [location] that is not finished, or null: queued,
  /// running, paused or failed.
  DownloadRecord? downloadingOf(String location) {
    final record = downloads?.recordOf(location);
    return record == null || record.isDone ? null : record;
  }

  /// Tries the failed download of [location] again.
  Future<void> retryDownload(String location) async =>
      downloads?.retry(location);

  /// Drops the download of [location] from the queue.
  Future<void> removeDownload(String location) async =>
      downloads?.remove([location]);

  /// Pauses the download of [location] if it runs, or continues it if paused.
  Future<void> toggleDownload(String location) async {
    final service = downloads;
    final record = service?.recordOf(location);
    if (service == null || record == null) return;
    if (record.status == DownloadStatus.paused) {
      await service.resume(location);
    } else if (!record.isDone && record.status != DownloadStatus.failed) {
      await service.pause(location);
    }
  }

  /// Whether [location] can be downloaded: it is an item of a source, and not
  /// of a share.
  bool canDownload(String location) =>
      downloads != null &&
      SourceLocation.isSource(location) &&
      !(_remoteOf(location)?.config.type.isShare ?? false);

  /// Queues the items at [locations] for download. [auto] marks the ones
  /// that a podcast's automatic downloading may delete again.
  Future<void> download(Iterable<String> locations, {bool auto = false}) async {
    final service = downloads;
    if (service == null) return;
    final requests = <DownloadRequest>[];
    for (final location in locations) {
      final parsed = SourceLocation.parse(location);
      if (parsed == null || !canDownload(location)) continue;
      final tags = tagsOf(location);
      requests.add(
        DownloadRequest(
          location: location,
          title: tags?.title ?? parsed.itemId,
          group: parsed.sourceId,
          groupName: nameOf(parsed.sourceId),
          extension: SourceLocation.extensionOfItem(parsed.itemId),
          auto: auto,
          podcast:
              _find(parsed.sourceId)?.config.type == RemoteSourceType.podcast,
        ),
      );
    }
    await service.enqueue(requests);
  }

  /// How much space downloading [locations] would take, in bytes, as far as
  /// the sources say (a file's size, else its length at its bitrate), and
  /// how many of them have no such figure. Items already downloaded count
  /// for nothing.
  ({int bytes, int unknown}) downloadSizeOf(Iterable<String> locations) {
    var bytes = 0;
    var unknown = 0;
    for (final location in locations) {
      if (isDownloaded(location)) continue;
      final tags = tagsOf(location);
      final size = tags?.size;
      final duration = tags?.duration;
      final bitrate = tags?.bitrate;
      if (size != null) {
        bytes += size;
      } else if (duration != null && bitrate != null) {
        bytes += duration.inSeconds * bitrate * 125;
      } else {
        unknown++;
      }
    }
    return (bytes: bytes, unknown: unknown);
  }

  /// Deletes the offline copies of [locations].
  Future<void> removeDownloads(Iterable<String> locations) async =>
      downloads?.remove(locations);

  /// Downloads the episodes that [added] to a podcast whose settings ask for
  /// it, and deletes the older automatic downloads beyond the number to keep.
  Future<void> _autoDownload(
    _Remote remote,
    List<TrackTags> all,
    List<TrackTags> added,
  ) async {
    final settings = remote.config.settings;
    if (downloads == null || !settings.autoDownload) return;
    await download([for (final track in added) track.path], auto: true);
    final keep = settings.keepEpisodes;
    if (keep == SourceSettings.keepAllEpisodes) return;
    final newest = [...all]
      ..sort(
        (a, b) => (b.published ?? DateTime(0)).compareTo(
          a.published ?? DateTime(0),
        ),
      );
    await downloads!.keepNewest(remote.config.id, keep, [
      for (final track in newest) track.path,
    ]);
  }

  /// Whether how far the local file at [location] was played is kept.
  bool keepsProgress(String location) =>
      localFolders?.keepsProgress(location) ?? false;

  /// Whether [location] is an episode of a podcast source.
  bool isPodcast(String location) {
    if (localFolders?.podcasts.tagsOf(location) != null) return true;
    final parsed = SourceLocation.parse(location);
    final remote = parsed == null ? null : _find(parsed.sourceId);
    return remote != null && remote.config.holdsPodcasts;
  }

  /// Whether [location] is a video of a server.
  bool isVideo(String location) {
    final parsed = SourceLocation.parse(location);
    final remote = parsed == null ? null : _find(parsed.sourceId);
    return remote?.videos.tagsOf(location) != null;
  }

  /// Whether [location] is a movie of a server (not an episode of a show).
  bool isMovie(String location) {
    final parsed = SourceLocation.parse(location);
    final remote = parsed == null ? null : _find(parsed.sourceId);
    return remote?.movies.tagsOf(location) != null;
  }

  /// Whether [location] is an audiobook (not a podcast episode): one that was
  /// read, or anything of a share of nothing but books.
  bool isBook(String location) {
    if (localFolders?.books.tagsOf(location) != null) return true;
    final parsed = SourceLocation.parse(location);
    final remote = parsed == null ? null : _find(parsed.sourceId);
    return remote != null &&
        (remote.config.onlyBooks || remote.books.tagsOf(location) != null);
  }

  /// Marks the episodes at [locations] as played (all of it heard) or as
  /// not played (not started), here and on the server that keeps progress.
  Future<void> markPlayed(
    Iterable<String> locations, {
    required bool played,
  }) async {
    for (final location in locations) {
      final parsed = SourceLocation.parse(location);
      final remote = parsed == null ? null : _find(parsed.sourceId);
      if (parsed == null) {
        final tags =
            localFolders?.books.tagsOf(location) ??
            localFolders?.podcasts.tagsOf(location);
        if (tags == null) continue;
        final length = tags.duration ?? const Duration(seconds: 1);
        await localFolders!.saveProgress(
          location,
          PlaybackProgress(
            played ? length : Duration.zero,
            length,
            finished: played,
          ),
        );
        continue;
      }
      if (remote == null) continue;
      // Without a known length, any will do to say "all of it".
      final length =
          remote.tagsOf(location)?.duration ?? const Duration(seconds: 1);
      await saveProgress(
        location,
        played ? length : Duration.zero,
        length,
        finished: played,
      );
    }
  }

  /// The types of source whose server keeps ratings.
  static const _ratingTypes = {
    RemoteSourceType.navidrome,
    RemoteSourceType.plex,
    RemoteSourceType.jellyfin,
  };

  _Remote? _remoteOf(String location) {
    final parsed = SourceLocation.parse(location);
    return parsed == null ? null : _find(parsed.sourceId);
  }

  @override
  bool keepsRatings(String location) =>
      _ratingTypes.contains(_remoteOf(location)?.config.type);

  @override
  int ratingOf(String location) =>
      _remoteOf(location)?.itemAt(location)?.rating ?? 0;

  @override
  Future<void> setRatings(Iterable<String> locations, int stars) {
    final bySource = <_Remote, List<String>>{};
    for (final location in locations) {
      if (_remoteOf(location) case final remote? when keepsRatings(location)) {
        (bySource[remote] ??= []).add(location);
      }
    }
    return Future.wait([
      for (final MapEntry(key: remote, value: items) in bySource.entries)
        remote.rated = remote.rated.then(
          (_) => _writeRatings(remote, items, stars),
        ),
    ]);
  }

  /// The locations of at most [limit] tracks the servers of [seeds] say
  /// sound like them, the closest first, or none for seeds whose server
  /// can't say. Never throws.
  Future<List<String>> similarTo(List<String> seeds, {int limit = 50}) async {
    final found = <String>[];
    for (final seed in seeds) {
      final parsed = SourceLocation.parse(seed);
      final remote = _remoteOf(seed);
      if (parsed == null || remote == null) continue;
      try {
        final login = await _login(parsed.sourceId);
        if (login == null) continue;
        final connection = remoteFactory(remote.config, login.password);
        try {
          if (connection is! SuggestsSimilarTracks) continue;
          await _know(remote, [seed]);
          final ids = await (connection as SuggestsSimilarTracks).similarTo(
            parsed.itemId,
            ratingId: remote.itemAt(seed)?.ratingId,
            limit: limit,
          );
          found.addAll([
            for (final id in ids) SourceLocation.build(parsed.sourceId, id),
          ]);
        } finally {
          connection.close();
        }
      } on Object catch (error) {
        Arcane.log(
          "Could not ask the server for similar tracks",
          metadata: {"source": remote.config.name, "error": "$error"},
          level: Level.warning,
          module: "LibrarySourceManager",
        );
      }
    }
    return found;
  }

  /// The library of the source whose track or audiobook is at [location],
  /// loading it when it isn't known yet. Null for anything else.
  Future<MediaLibrary?> libraryFor(String location) async {
    final remote = _remoteOf(location);
    if (remote == null) return null;
    await _know(remote, [location]);
    if (remote.library.tagsOf(location) != null) return remote.library;
    return remote.books.tagsOf(location) != null ? remote.books : null;
  }

  /// Loads the source of [location], when its server keeps ratings and
  /// the item isn't known yet, so that its rating can be shown. For an
  /// item that plays from a playlist before its source was looked at.
  Future<void> loadRating(String location) async {
    final remote = _remoteOf(location);
    if (remote != null &&
        keepsRatings(location) &&
        remote.itemAt(location) == null) {
      await _know(remote, [location]);
    }
  }

  /// Loads what is needed to know the items at [locations].
  Future<void> _know(_Remote remote, List<String> locations) async {
    bool unknown() =>
        !_disposed &&
        locations.any((location) => remote.itemAt(location) == null);
    if (unknown()) await open(remote.config.id);
    if (unknown()) await openVideos(remote.config.id);
    if (!_disposed) notifyListeners();
  }

  void _showRating(_Remote remote, String location, int? stars) {
    if (_disposed) return;
    if (remote.itemAt(location) case final tags?) {
      remote.update(tags.withRating(stars));
    }
  }

  /// Rates [locations] of [remote] with [stars], showing it at once and
  /// taking it back for those the server doesn't take. Never throws.
  Future<void> _writeRatings(
    _Remote remote,
    List<String> locations,
    int stars,
  ) async {
    final id = remote.config.id;
    void failed(Object error) => Arcane.log(
      "Could not save the rating on the server",
      metadata: {"source": remote.config.name, "error": "$error"},
      level: Level.warning,
      module: "LibrarySourceManager",
    );
    // What each had, to put back; taken out once the server has the new one.
    final before = <String, int?>{};
    try {
      // Some servers rate by an id only the loaded item has.
      await _know(remote, locations);
      if (_disposed || !_remotes.contains(remote)) return;
      for (final location in locations) {
        before[location] = remote.itemAt(location)?.rating;
        _showRating(remote, location, stars > 0 ? stars : null);
      }
      notifyListeners();
      final login = await _login(id);
      if (login == null) {
        throw const RemoteAuthException(
          "No saved password for the source.",
        );
      }
      final connection = remoteFactory(remote.config, login.password);
      try {
        if (connection is! StoresRatings) {
          throw StateError("The source keeps no ratings.");
        }
        for (final location in locations) {
          try {
            await (connection as StoresRatings).setRating(
              SourceLocation.parse(location)!.itemId,
              stars,
              ratingId: remote.itemAt(location)?.ratingId,
            );
            before.remove(location);
          } on Object catch (error) {
            failed(error);
          }
        }
      } finally {
        await _keepRefreshed(id, connection);
        connection.close();
      }
    } on Object catch (error) {
      failed(error);
    }
    if (before.isEmpty || _disposed) return;
    for (final MapEntry(key: location, value: was) in before.entries) {
      _showRating(remote, location, was);
    }
    notifyListeners();
  }

  /// The ids of the sources the tracks at [locations] belong to.
  static Set<String> sourcesOf(Iterable<String> locations) => {
    for (final location in locations)
      if (SourceLocation.parse(location) case final parsed?) parsed.sourceId,
  };

  /// Where the user stopped playing the source track [location]: what its
  /// server says, or for a source whose server keeps none, what was saved
  /// here. Null when the track was not started, is finished or counts as
  /// played (as the source's settings say), or the server can't be reached.
  Future<Duration?> resumePosition(String location) async {
    final parsed = SourceLocation.parse(location);
    if (parsed == null) return _localResumePosition(location);
    final remote = _find(parsed.sourceId);
    if (remote == null) return null;
    try {
      final login = await _login(parsed.sourceId);
      if (login == null) return null;
      final connection = remoteFactory(remote.config, login.password);
      Duration? position;
      Duration? duration = remote.tagsOf(location)?.duration;
      try {
        if (connection is ResumesPlayback) {
          position = await (connection as ResumesPlayback).resumePosition(
            parsed.itemId,
          );
        } else {
          final saved = (await progressStore?.call()?.progressWithPrefix(
            location,
          ))?[location];
          if (saved != null && !saved.finished) position = saved.position;
          duration ??= saved?.duration;
        }
      } finally {
        await _keepRefreshed(parsed.sourceId, connection);
        connection.close();
      }
      // Played as far as this source counts as played: nothing to resume.
      if (position != null &&
          duration != null &&
          remote.config.settings.completion.isCompleted(
            position: position,
            duration: duration,
          )) {
        return null;
      }
      return position;
    } on Object catch (error) {
      Arcane.log(
        "Could not get the progress",
        metadata: {"location": location, "error": "$error"},
        level: Level.warning,
        module: "LibrarySourceManager",
      );
      return null;
    }
  }

  /// Where the user stopped playing the local book or episode at [path].
  Future<Duration?> _localResumePosition(String path) async {
    final views = localFolders;
    if (views == null || !views.keepsProgress(path)) return null;
    try {
      final saved = await views.progressOf(path);
      if (saved == null ||
          saved.finished ||
          const PodcastCompletion().isCompleted(
            position: saved.position,
            duration: saved.duration,
          )) {
        return null;
      }
      return saved.position;
    } on Object catch (error) {
      Arcane.log(
        "Could not get the progress",
        metadata: {"location": path, "error": "$error"},
        level: Level.warning,
        module: "LibrarySourceManager",
      );
      return null;
    }
  }

  /// The cover of the source track [location], downloaded from its server,
  /// or null when it has none or the server can't be reached. The picture
  /// the library holds for the track is used when it has one; otherwise the
  /// server is asked for it by id.
  Future<Uint8List?> artwork(String location) async {
    final parsed = SourceLocation.parse(location);
    final remote = parsed == null ? null : _find(parsed.sourceId);
    if (parsed == null || remote == null) return null;
    final cached = _artwork[location];
    if (cached != null) return cached;
    try {
      var url =
          (remote.tagsOf(location) ?? remote.videos.tagsOf(location))?.imageUrl;
      if (url == null) {
        final login = await _login(parsed.sourceId);
        if (login == null) return null;
        final connection = remoteFactory(remote.config, login.password);
        try {
          url = await connection.coverUrl(parsed.itemId);
        } finally {
          await _keepRefreshed(parsed.sourceId, connection);
          connection.close();
        }
      }
      if (url == null) return null;
      final bytes = await artworkGet(Uri.parse(url));
      if (bytes == null) return null;
      if (_artwork.length >= _artworkKept) _artwork.remove(_artwork.keys.first);
      return _artwork[location] = bytes;
    } on Object catch (error) {
      Arcane.log(
        "Could not get the cover",
        metadata: {"location": location, "error": "$error"},
        level: Level.warning,
        module: "LibrarySourceManager",
      );
      return null;
    }
  }

  /// The picture of the show behind the podcast source [id], or null when it
  /// has none yet (its episodes aren't loaded) or it can't be fetched.
  Future<Uint8List?> sourceCover(String id) async {
    final remote = _find(id);
    if (remote == null || remote.config.type != RemoteSourceType.podcast) {
      return null;
    }
    final cached = _sourceCovers[id];
    if (cached != null) return cached;
    final url = remote.library.tracks
        .map((track) => track.imageUrl)
        .whereType<String>()
        .firstOrNull;
    if (url == null) return null;
    try {
      final bytes = await artworkGet(Uri.parse(url));
      if (bytes != null) _sourceCovers[id] = bytes;
      return bytes;
    } on Object catch (error) {
      Arcane.log(
        "Could not get the show's cover",
        metadata: {"source": id, "error": "$error"},
        level: Level.warning,
        module: "LibrarySourceManager",
      );
      return null;
    }
  }

  final Map<String, Uint8List> _sourceCovers = {};

  /// The covers fetched last, by location, so a track's cover isn't
  /// downloaded again for each window and notification that shows it.
  final Map<String, Uint8List> _artwork = {};
  static const _artworkKept = 20;

  final Map<String, Timer> _refreshTimers = {};

  /// How long after a failed load, other than for a login that was refused,
  /// the source is tried again: the network may only be down for a moment.
  Duration retryAfter = const Duration(seconds: 15);

  /// How long after each failure that follows.
  Duration retryEvery = const Duration(seconds: 30);

  final Set<String> _refreshingIds = {};
  bool _refreshStarted = false;

  /// Starts refreshing the sources in the background as each one's settings
  /// say: the first time after its first delay, then at its interval, until
  /// [dispose] or the next call. [firstAfter] and [every] stand in for the
  /// settings of every source when given.
  void startRefreshing({Duration? firstAfter, Duration? every}) {
    _refreshStarted = true;
    for (final remote in _remotes) {
      _scheduleRefresh(remote, firstAfter: firstAfter, every: every);
      // Videos are listed once there are some, so they are looked for now.
      unawaited(openVideos(remote.config.id));
      // The playlists are in the tree, so they are asked for now too.
      unawaited(listPlaylists(remote.config.id));
    }
  }

  /// A source that was added or restored: refreshed from now on, if the
  /// refreshing was started.
  _Remote _track(_Remote remote) {
    remote.library.addListener(_combine);
    remote.books.addListener(_combine);
    _combine();
    if (_refreshStarted) {
      _scheduleRefresh(remote);
      unawaited(openVideos(remote.config.id));
      unawaited(listPlaylists(remote.config.id));
    }
    return remote;
  }

  /// Schedules, or cancels, the background refresh of [remote] as its
  /// settings say.
  void _scheduleRefresh(
    _Remote remote, {
    Duration? firstAfter,
    Duration? every,
    bool atStart = true,
  }) {
    final id = remote.config.id;
    _refreshTimers.remove(id)?.cancel();
    if (_disposed) return;
    final settings = remote.config.settings;
    // Given [every], as the tests do, both.
    final startup = every != null || (atStart && settings.refreshAtStartup);
    final repeat = every != null || settings.refreshWhileRunning;
    if (!startup && !repeat) return;
    final interval = every ?? settings.refreshEvery;
    final delay = startup
        ? (firstAfter ?? settings.refreshFirst)
        : (firstAfter ?? interval);
    _refreshTimers[id] = Timer(delay, () {
      unawaited(_refresh(remote));
      if (!repeat) {
        _refreshTimers.remove(id);
        return;
      }
      _refreshTimers[id] = Timer.periodic(
        interval,
        (_) => unawaited(_refresh(remote)),
      );
    });
  }

  static const _refreshedKey = "amped.library_refreshed";

  /// When each source was last refreshed, by id, in milliseconds since the
  /// epoch: kept so that a refresh run by the system knows what is due.
  Future<Map<String, int>> _lastRefreshed() async {
    try {
      await store.reload();
      final saved = store.getString(_refreshedKey);
      if (saved == null) return {};
      return {
        for (final entry in (jsonDecode(saved) as Map<String, dynamic>).entries)
          if (entry.value is int) entry.key: entry.value as int,
      };
    } on Object {
      return {};
    }
  }

  Future<void> _markRefreshed(String id) async {
    try {
      final times = await _lastRefreshed();
      times[id] = DateTime.now().millisecondsSinceEpoch;
      times.removeWhere((key, _) => _find(key) == null);
      await store.setString(_refreshedKey, jsonEncode(times));
    } on Object {
      // Only a later refresh is then too early.
    }
  }

  /// The sources the system should refresh when the app isn't running.
  List<RemoteSourceConfig> get backgroundRefreshed => [
    for (final remote in _remotes)
      if (remote.config.settings.refreshInBackground) remote.config,
  ];

  /// Refreshes the sources that are set to be refreshed in the background
  /// and haven't been for as long as their interval (a little less, as the
  /// system never wakes the app up to the minute). Returns how many were.
  Future<int> refreshDue({DateTime? now}) async {
    final at = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final last = await _lastRefreshed();
    var count = 0;
    for (final remote in [..._remotes]) {
      if (_disposed) break;
      final settings = remote.config.settings;
      if (!settings.refreshInBackground) continue;
      final before = last[remote.config.id];
      final slack = settings.refreshEvery.inMilliseconds ~/ 10;
      if (before != null &&
          at - before < settings.refreshEvery.inMilliseconds - slack) {
        continue;
      }
      await _refresh(remote);
      count++;
    }
    return count;
  }

  /// Looks at each podcast source again now, quietly (see [_refresh]).
  Future<void> refreshPodcasts() async {
    for (final remote in [..._remotes]) {
      if (_disposed) return;
      if (remote.config.holdsPodcasts) await _refresh(remote);
    }
  }

  /// Looks at [remote] again, quietly: the list on screen changes only when
  /// the server's has, nothing flashes or goes empty, and [onNewEpisodes]
  /// hears of the episodes of a podcast that were not there before. A source
  /// that was never loaded is loaded now, without saying that everything in
  /// it is new. A failure is only logged, and the source is left as it was.
  Future<void> _refresh(_Remote remote) async {
    final id = remote.config.id;
    if (_disposed || (remote.config.onlyVideos && localVideos == null)) return;
    // It is being loaded; that is as good as a refresh.
    if (remote.openingMain != null || !_refreshingIds.add(id)) return;
    final generation = remote.generation;
    bool stale() => generation != remote.generation;
    try {
      final login = await _loginIfReadable(id);
      if (login == null || _disposed || !_remotes.contains(remote)) return;
      if (stale()) return;
      final connection = _connectionTo(remote, login.password);
      try {
        if (remote.config.onlyBooks || remote.config.onlyVideos) {
          await _refreshOnly(remote, connection);
          return;
        }
        final saved = await _savedProgress(id);
        final fresh = <TrackTags>[];
        await connection.load(
          (tracks) => fresh.addAll([
            for (final track in tracks)
              track.progress == null && saved[track.path] != null
                  ? track.withProgress(saved[track.path]!.fraction)
                  : track,
          ]),
          () => _disposed,
        );
        if (_disposed || !_remotes.contains(remote) || stale()) return;
        // Looked at again meanwhile by the user: theirs is the newer.
        if (remote.library.scanning) return;
        final first = !remote.loaded;
        final added = first
            ? const <TrackTags>[]
            : [
                for (final track in fresh)
                  if (remote.library.tagsOf(track.path) == null) track,
              ];
        final changed =
            first ||
            added.isNotEmpty ||
            fresh.length != remote.library.tracks.length ||
            fresh.any((track) => remote.library.tagsOf(track.path) != track);
        if (changed) {
          remote.library.replaceWith(fresh);
          onTracks?.call(fresh);
        }
        remote.loaded = true;
        remote.outage.end();
        _tellLoaded(id);
        final listed = remote.playlists;
        await _listPlaylists(remote, connection, isStale: stale);
        await _markRefreshed(id);
        if (changed || !identical(listed, remote.playlists)) notifyListeners();
        if (added.isNotEmpty && remote.config.holdsPodcasts) {
          final notify = remote.config.settings.notifyNewEpisodes;
          Arcane.log(
            notify
                ? "Refresh found new episodes"
                : "Refresh found new episodes; this source is set not to "
                      "notify",
            metadata: {"source": remote.config.name, "episodes": added.length},
            level: Level.info,
            module: "LibrarySourceManager",
          );
          if (notify) onNewEpisodes?.call(remote.config.name, added);
        }
        if (remote.config.holdsPodcasts) {
          unawaited(_autoDownload(remote, fresh, added));
        }
        // The audiobooks, if they were looked at, are kept up to date too.
        if (remote.booksLoaded &&
            remote.openingBooks == null &&
            connection is HasBooks) {
          final books = <TrackTags>[];
          await (connection as HasBooks).loadBooks(
            (tracks) => books.addAll(_withSaved(tracks, saved)),
            () => _disposed,
          );
          if (stale()) return;
          if (!_disposed && remote.books.tracks.length != books.length ||
              books.any((track) => remote.books.tagsOf(track.path) != track)) {
            remote.books.replaceWith(books);
            onTracks?.call(books);
            if (!_disposed) notifyListeners();
          }
        }
      } on Object catch (error) {
        Arcane.log(
          "Could not refresh the source",
          metadata: {"source": remote.config.name, "error": "$error"},
          level: Level.warning,
          module: "LibrarySourceManager",
        );
      } finally {
        await _keepRefreshed(id, connection);
        connection.close();
      }
    } finally {
      _refreshingIds.remove(id);
    }
  }

  /// [_refresh] for a share of nothing but books or videos. Throws what the
  /// share does.
  Future<void> _refreshOnly(
    _Remote remote,
    RemoteLibrarySource connection,
  ) async {
    final books = remote.config.onlyBooks;
    final library = books ? remote.books : remote.videos;
    final generation = remote.generation;
    final saved = await _savedProgress(remote.config.id);
    final fresh = <TrackTags>[];
    void add(List<TrackTags> tracks) => fresh.addAll(_withSaved(tracks, saved));
    if (books) {
      await (connection as HasBooks).loadBooks(add, () => _disposed);
    } else {
      await connection.loadVideos(add, () => _disposed);
    }
    if (_disposed || !_remotes.contains(remote) || library.scanning) return;
    if (generation != remote.generation) return;
    final changed =
        !(books ? remote.booksLoaded : remote.videosLoaded) ||
        fresh.length != library.tracks.length ||
        fresh.any((track) => library.tagsOf(track.path) != track);
    if (changed) {
      library.replaceWith(fresh);
      onTracks?.call(fresh);
    }
    books ? remote.booksLoaded = true : remote.videosLoaded = true;
    final failed = remote.outage.error != null;
    remote.outage.end();
    await _markRefreshed(remote.config.id);
    if (changed || failed) notifyListeners();
  }

  /// Loads the source again, from the server.
  Future<void> reload(String id) async {
    final remote = _find(id);
    if (remote == null) return;
    final config = remote.config;
    if (config.onlyBooks) remote.booksLoaded = false;
    if (config.onlyVideos) remote.videosLoaded = false;
    remote.loaded = false;
    await open(id);
    if (config.onlyBooks) return;
    if (remote.booksLoaded) {
      remote.booksLoaded = false;
      await openBooks(id);
    }
    if (!config.onlyVideos && remote.videosLoaded) {
      remote.videosLoaded = false;
      await openVideos(id);
    }
  }

  /// Whether [remote] has a source for [library], its movies or its shows
  /// ([kind] says which): once there is something to show, or while the server
  /// can't be reached, or at once for a share of that kind.
  static bool _listsVideos(
    _Remote remote,
    MediaLibrary library,
    FolderKind kind,
  ) => remote.config.onlyVideos
      ? remote.config.kind == kind
      : !library.isEmpty ||
            (!remote.videosLoaded && remote.outage.error != null);

  static String _moviesOf(String name) => "$name - Movies";
  static String _showsOf(String name) => "$name - TV shows";

  /// The tree: the local library, then the remote sources.
  List<LibrarySourceSection> sections({
    required String localLabel,
    String allMoviesLabel = "All movies",
    String allShowsLabel = "All TV shows",
    String allLabel = "All",
    String Function(String name) moviesLabel = _moviesOf,
    String Function(String name) showsLabel = _showsOf,
    String Function(int season)? seasonLabel,
  }) {
    localSourceLabel = localLabel;
    if (seasonLabel != null) _seasonLabel = seasonLabel;
    final views = localFolders;
    if (views != null && seasonLabel != null) views.seasonLabel = seasonLabel;
    final localBooks = views != null && !views.books.isEmpty;
    final localPodcasts = views != null && !views.podcasts.isEmpty;
    final base = librarySections(localMusic, localLabel: localLabel);
    // An "All" source is there when more than one source has the kind.
    LibrarySource all(
      String id,
      MediaLibrary library,
      Iterable<_Remote> of, {
      bool podcast = false,
      bool audiobooks = false,
      bool books = false,
    }) => LibrarySource(
      id: id,
      label: allLabel,
      library: library,
      icon: Icons.library_music_outlined,
      podcast: podcast,
      audiobooks: audiobooks,
      onOpen: () {
        _combineWanted = true;
        _combineNow();
        for (final remote in of) {
          unawaited(
            books ? openBooks(remote.config.id) : open(remote.config.id),
          );
        }
      },
    );
    final musicRemotes = [
      for (final remote in _remotes)
        if (remote.config.holdsMusic) remote,
    ];
    final podcastRemotes = [
      for (final remote in _remotes)
        if (remote.config.holdsPodcasts) remote,
    ];
    // The servers that have audiobooks, each as a source of its own.
    final bookRemotes = [
      for (final remote in _remotes)
        if (remote.config.holdsBooks) remote,
    ];
    if (musicRemotes.isNotEmpty) {
      final localSection = base.first;
      base[0] = LibrarySourceSection(
        id: localSection.id,
        kind: localSection.kind,
        label: localSection.label,
        actions: localSection.actions,
        sources: [
          all(allMusicSourceId, allMusic, musicRemotes),
          ...localSection.sources,
        ],
      );
    }
    final video = localVideos;
    final other = views?.otherVideos ?? video;
    // A source with no videos is left out until it has some.
    final videoSources = <LibrarySource>[
      for (final (id, label, library, movies) in [
        (allMoviesSourceId, allMoviesLabel, allMovies, true),
        (allShowsSourceId, allShowsLabel, allShows, false),
      ])
        if (!library.isEmpty)
          LibrarySource(
            id: id,
            label: label,
            library: library,
            movies: movies,
            shows: !movies,
            lists: movies
                ? {
                    for (final remote in _remotes) ...remote.videoPlaylists,
                  }
                : const {},
            onOpen: () {
              _mergeVideos();
              for (final remote in _remotes) {
                unawaited(openVideos(remote.config.id));
              }
            },
          ),
      if (views != null && !views.movies.isEmpty)
        LibrarySource(
          id: "$videoSourcePrefix$localSourceId:movies",
          label: moviesLabel(localLabel),
          library: views.movies,
          movies: true,
        ),
      if (views != null && !views.shows.isEmpty)
        LibrarySource(
          id: "$videoSourcePrefix$localSourceId:shows",
          label: showsLabel(localLabel),
          library: views.shows,
          shows: true,
        ),
      if (other != null && !other.isEmpty)
        LibrarySource(
          id: "$videoSourcePrefix$localSourceId",
          label: localLabel,
          library: other,
          plainVideos: true,
        ),
      for (final remote in _remotes)
        if (remote.config.holdsVideos) ...[
          // A share of movies or shows is listed to be opened: nothing else
          // would read it.
          if (_listsVideos(remote, remote.movies, FolderKind.movies))
            LibrarySource(
              id: "$videoSourcePrefix${remote.config.id}:movies",
              label: moviesLabel(remote.config.name),
              library: _videoTrouble(remote)?.error == null
                  ? remote.movies
                  : null,
              error: _videoTrouble(remote)?.error,
              type: remote.config.type,
              movies: true,
              needsLogin: _videoTrouble(remote)?.needsLogin ?? false,
              lists: remote.videoPlaylists,
              onOpen: () => unawaited(openVideos(remote.config.id)),
            ),
          if (_listsVideos(remote, remote.shows, FolderKind.shows))
            LibrarySource(
              id: "$videoSourcePrefix${remote.config.id}:shows",
              label: showsLabel(remote.config.name),
              library: _videoTrouble(remote)?.error == null
                  ? remote.shows
                  : null,
              error: _videoTrouble(remote)?.error,
              type: remote.config.type,
              shows: true,
              needsLogin: _videoTrouble(remote)?.needsLogin ?? false,
              onOpen: () => unawaited(openVideos(remote.config.id)),
            ),
        ],
    ];
    final videoSection = video == null || videoSources.isEmpty
        ? null
        : LibrarySourceSection(
            id: videosSectionId,
            kind: LibrarySourceKind.videos,
            sources: videoSources,
          );
    if (videoSection != null) base.insert(1, videoSection);
    LibrarySourceSection? section(
      String id,
      LibrarySourceKind kind,
      List<_Remote> remotes,
    ) {
      final here = kind == LibrarySourceKind.podcasts && localPodcasts;
      if (remotes.isEmpty && !here) return null;
      return LibrarySourceSection(
        id: id,
        kind: kind,
        sources: [
          if (kind == LibrarySourceKind.podcasts &&
              remotes.length + (here ? 1 : 0) > 1)
            all(
              allPodcastsSourceId,
              allPodcasts,
              podcastRemotes,
              podcast: true,
            ),
          if (here)
            LibrarySource(
              id: localPodcastsSourceId,
              label: localLabel,
              library: views.podcasts,
              podcast: true,
              onOpen: () => unawaited(views.loadProgress()),
            ),
          for (final remote in remotes)
            LibrarySource(
              id: remote.config.id,
              label: remote.config.name,
              library: remote.outage.error == null ? remote.library : null,
              error: remote.outage.error,
              needsLogin: remote.outage.needsLogin,
              type: remote.config.type,
              onOpen: () => unawaited(open(remote.config.id)),
              podcast: kind == LibrarySourceKind.podcasts,
              completion: remote.config.settings.completion,
            ),
        ],
      );
    }

    final playlists = [
      for (final remote in musicRemotes)
        if (remote.outage.error == null)
          for (final MapEntry(key: playlistId, value: playlist)
              in remote.playlists.entries)
            LibrarySource(
              id: "$serverPlaylistSourcePrefix${remote.config.id}:$playlistId",
              label: _remotes.length > 1
                  ? "${playlist.name} · ${remote.config.name}"
                  : playlist.name,
              type: remote.config.type,
              error: playlist.error,
              serverPlaylist: ServerPlaylistView(
                name: playlist.name,
                sourceId: remote.config.id,
                playlistId: playlistId,
                editable: !playlist.smart,
                tracks: playlist.tracks,
                read: () => openPlaylist(remote.config.id, playlistId),
              ),
              onOpen: () =>
                  unawaited(openPlaylist(remote.config.id, playlistId)),
            ),
    ];

    return [
      ...base,
      if (playlists.isNotEmpty)
        LibrarySourceSection(
          id: playlistsSectionId,
          kind: LibrarySourceKind.playlists,
          sources: playlists,
        ),
      ?section(remoteSectionId, LibrarySourceKind.remote, musicRemotes),
      ?section(
        podcastsSectionId,
        LibrarySourceKind.podcasts,
        podcastRemotes,
      ),
      if (bookRemotes.isNotEmpty || localBooks)
        LibrarySourceSection(
          id: audiobooksSectionId,
          kind: LibrarySourceKind.audiobooks,
          sources: [
            if (bookRemotes.length + (localBooks ? 1 : 0) > 1)
              all(
                allBooksSourceId,
                allBooks,
                bookRemotes,
                podcast: true,
                audiobooks: true,
                books: true,
              ),
            if (localBooks)
              LibrarySource(
                id: localBooksSourceId,
                label: localLabel,
                library: views.books,
                podcast: true,
                audiobooks: true,
                onOpen: () => unawaited(views.loadProgress()),
              ),
            for (final remote in bookRemotes)
              LibrarySource(
                id: "$bookSourcePrefix${remote.config.id}",
                label: remote.config.name,
                library: remote.booksOutage.error == null ? remote.books : null,
                error: remote.booksOutage.error,
                needsLogin: remote.booksOutage.needsLogin,
                type: remote.config.type,
                podcast: true,
                audiobooks: true,
                completion: remote.config.settings.completion,
                onOpen: () => unawaited(openBooks(remote.config.id)),
              ),
          ],
        ),
    ];
  }

  @override
  void dispose() {
    _disposed = true;
    for (final timer in _refreshTimers.values) {
      timer.cancel();
    }
    _mergeTimer?.cancel();
    _combineTimer?.cancel();
    local.removeListener(_combine);
    localFolders?.dispose();
    allMusic.dispose();
    allPodcasts.dispose();
    allBooks.dispose();
    localVideos?.removeListener(_mergeVideos);
    for (final remote in _remotes) {
      for (final outage in remote.outages) {
        outage.cancelRetry();
      }
      remote.library.dispose();
      remote.videos.dispose();
      remote.books.dispose();
    }
    allMovies.dispose();
    allShows.dispose();
    super.dispose();
  }
}

/// The sign-in to one share source, and the requests that wait for it.
class _SignIn {
  late final Future<ShareSignIn> result;

  final List<bool Function()?> _wanted = [];
  final List<void Function({required bool checking})> _listeners = [];
  bool _checking = false;

  void join(
    bool Function()? isWanted,
    void Function({required bool checking})? onChecking,
  ) {
    _wanted.add(isWanted);
    if (onChecking == null) return;
    _listeners.add(onChecking);
    if (_checking) onChecking(checking: true);
  }

  /// Whether any of the requests still wants the login.
  bool get isWanted => _wanted.any((wanted) => wanted?.call() ?? true);

  /// Runs [check], which tries a login on the server, telling the requests.
  Future<void> checking(Future<void> Function() check) async {
    _tell(checking: true);
    try {
      await check();
    } finally {
      _tell(checking: false);
    }
  }

  void _tell({required bool checking}) {
    _checking = checking;
    for (final listener in _listeners) {
      listener(checking: checking);
    }
  }
}

/// What kind of whole an item of a server is part of.
enum SourceCollectionKind { podcast, book, show }

/// A podcast, an audiobook or a TV show of a server, with all its tracks.
class SourceCollection {
  const SourceCollection({
    required this.kind,
    required this.sourceId,
    required this.title,
    required this.tracks,
    this.author,
    this.description,
  });

  final SourceCollectionKind kind;
  final String sourceId;
  final String title;

  /// Who made it: a podcast's publisher or a book's author.
  final String? author;
  final String? description;

  /// Its episodes, parts or episodes of the show, none empty.
  final List<TrackTags> tracks;

  /// Its length, when all its tracks have one.
  Duration? get length {
    var total = Duration.zero;
    for (final track in tracks) {
      final duration = track.duration;
      if (duration == null) return null;
      total += duration;
    }
    return total;
  }
}
