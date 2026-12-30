import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:flutter/foundation.dart";

import "../player/player_state.dart";
import "../player/player_tag_cache.dart";
import "../player/player_vis_source.dart";
import "artist_check_setup.dart";
import "download_setup.dart";
import "playlist_persistence.dart";
import "playlist_recovery.dart";

/// Builds the services the desktop app shares and registers them with the
/// injector, so nothing has to be handed from one object to the next to
/// reach them. The shell and, as they move out of it, the features ask the
/// injector.
abstract final class DesktopServices {
  /// The name of the Media Library that holds the video files, which is a
  /// second [MediaLibrary] beside the one that holds the tracks.
  static const String videosName = "videos";

  /// Registers [player] and [skins], which the app loads before anything
  /// else, and the services built on them. Safe to call again: what is
  /// registered stays.
  static void register({
    required PlayerState player,
    required SkinManager skins,
  }) {
    if (Injector.instance.isRegistered<PlayerState>()) return;

    final MediaLibrary library = MediaLibrary();
    final MediaLibrary videoLibrary = MediaLibrary.videos();
    final KeyValueStore store = Injector.instance<KeyValueStore>();
    final Directory directory = Injector.instance<AppDirectories>().amped;
    final WatchFolders watchFolders = WatchFolders(
      library: library,
      store: store,
      videos: videoLibrary,
    );
    final SavedPlaylists savedPlaylists = SavedPlaylists();
    final LibrarySourceManager sources = LibrarySourceManager(
      local: library,
      localVideos: videoLibrary,
      folders: watchFolders,
      credentials: RemoteFiles.shared.store ?? SecureCredentialStore(),
      store: store,
      // The playlist takes the titles of source tracks from the tag cache.
      onTracks: (tracks) => player.keepSourceTags(tracks),
      // Where the user left off in episodes is kept beside the tags.
      progressStore: player.tagCacheAs<ProgressStore>,
    );

    final PlaylistRecovery recovery = PlaylistRecovery(
      playlist: player.playlist,
      store: store,
      directory: directory,
    );

    setUpDownloads(sources, store);
    setUpArtistCheck(player);
    final Bookmarks bookmarks = Bookmarks(
      player.tagCacheAs<BookmarkStore>,
      sources: sources,
    );

    Injector.instance
      ..registerSingleton<AppearanceService>(AppearanceService(store))
      ..registerSingleton<StudioSettings>(
        StudioSettings(store, fonts: kIsWeb ? null : SupportFontStore()),
      )
      ..registerSingleton<PlayerState>(player)
      ..registerSingleton<SkinManager>(skins)
      ..registerSingleton<MediaLibrary>(library)
      ..registerSingleton<MediaLibrary>(videoLibrary, instanceName: videosName)
      ..registerSingleton<WatchFolders>(watchFolders)
      ..registerSingleton<SavedPlaylists>(savedPlaylists)
      ..registerSingleton<LibrarySourceManager>(sources)
      ..registerSingleton<PlayStats>(
        PlayStats(player.tagCacheAs<PlayStatsStore>),
      )
      ..registerSingleton<Ratings>(
        Ratings(player.tagCacheAs<RatingStore>, servers: sources),
      )
      ..registerSingleton<Bookmarks>(bookmarks)
      ..registerSingleton<BookmarkSync>(BookmarkSync(bookmarks, sources))
      ..registerSingleton<PlaylistRecovery>(recovery)
      ..registerSingleton<PlaylistPersistence>(
        PlaylistPersistence(
          playlist: player.playlist,
          store: store,
          directory: directory,
          openTagCache: () =>
              SqliteTagCache.tryOpen("${directory.path}/tags.sqlite"),
          library: library,
          videoLibrary: videoLibrary,
          savedPlaylists: savedPlaylists,
          watchFolders: watchFolders,
          recovery: recovery,
        ),
      )
      ..registerSingleton<VisHost>(
        VisHost(
          PlayerVisSource(player),
          store: Injector.instance<KeyValueStore>(),
        ),
      );
    // The studios in a browser keep Amped's own look.
    if (!kIsWeb) StudioSettings.shared = Injector.instance<StudioSettings>();
  }

  /// The services widgets read from the context, in `ArcaneApp`.
  static List<ArcaneService> get services => [
    Injector.instance<PlayerState>(),
    Injector.instance<SkinManager>(),
    Injector.instance<MediaLibrary>(),
    Injector.instance<WatchFolders>(),
    Injector.instance<SavedPlaylists>(),
    Injector.instance<LibrarySourceManager>(),
    Injector.instance<PlayStats>(),
    Injector.instance<Ratings>(),
    Injector.instance<Bookmarks>(),
    Injector.instance<VisHost>(),
  ];
}
