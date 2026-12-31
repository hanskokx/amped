import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/foundation.dart";
import "package:path_provider/path_provider.dart";

import "../app/artist_check_setup.dart";
import "../app/download_setup.dart";
import "../player/player_state.dart";
import "../player/player_tag_cache.dart";
import "device_bridge.dart";
import "mobile_files.dart";
import "mobile_home_widget.dart";

/// Builds the services the phone app shares and registers them with the
/// injector, as `DesktopServices` does for the desktop, so the shell asks for
/// them and does not build its own.
abstract final class MobileServices {
  /// Registers [player] and the services built on it, in place of any that
  /// were registered before (a test starts each case anew; the app calls this
  /// once). [sources] is a test's own source manager.
  static void register({
    required PlayerState player,
    @visibleForTesting LibrarySourceManager? sources,
  }) {
    _replace<PlayerState>(player);
    _replace<AppearanceService>(
      AppearanceService(Injector.instance<KeyValueStore>()),
    );
    _replace<HomeWidgetStyleSetting>(
      HomeWidgetStyleSetting(Injector.instance<KeyValueStore>()),
    );
    _replace<StudioSettings>(
      StudioSettings(Injector.instance<KeyValueStore>()),
    );
    // The studios in a browser keep Amped's own look.
    if (!kIsWeb) StudioSettings.shared = Injector.instance<StudioSettings>();
    final MediaLibrary library = MediaLibrary();
    _replace<MediaLibrary>(library);
    _replace<SavedPlaylists>(SavedPlaylists());
    final LibrarySourceManager manager =
        sources ??
        LibrarySourceManager(
          local: library,
          credentials: SecureCredentialStore(),
          store: Injector.instance<KeyValueStore>(),
          // The phone's Videos section lists the videos of its servers;
          // the empty library is the phone's own videos, of which it has
          // none outside the folders the section lists as sources of their
          // own. It opens the reading of the servers' videos.
          localVideos: MediaLibrary.videos(),
          // The playlist takes the titles of source tracks from the tag cache.
          onTracks: (tracks) => player.keepSourceTags(tracks),
          // Where the user left off in episodes is kept beside the tags.
          progressStore: player.tagCacheAs<ProgressStore>,
        );
    _replace<LibrarySourceManager>(manager);
    if (sources == null) {
      setUpDownloads(
        manager,
        Injector.instance<KeyValueStore>(),
        isMetered: DeviceBridge().isMetered,
      );
    }
    _replace<PlayStats>(PlayStats(player.tagCacheAs<PlayStatsStore>));
    _replace<Ratings>(
      Ratings(player.tagCacheAs<RatingStore>, servers: manager),
    );
    final Bookmarks bookmarks = Bookmarks(
      player.tagCacheAs<BookmarkStore>,
      sources: manager,
      relocation: () async {
        final support = (await getApplicationSupportDirectory()).path;
        return (String location) => relocatedLocation(location, support);
      },
    );
    _replace<Bookmarks>(bookmarks);
    _replace<BookmarkSync>(BookmarkSync(bookmarks, manager));
    setUpArtistCheck(player);
  }

  /// The services widgets read from the context, in `ArcaneApp`.
  static List<ArcaneService> get services => [
    Injector.instance<PlayerState>(),
    Injector.instance<MediaLibrary>(),
    Injector.instance<SavedPlaylists>(),
    Injector.instance<LibrarySourceManager>(),
    Injector.instance<PlayStats>(),
    Injector.instance<Ratings>(),
    Injector.instance<Bookmarks>(),
  ];

  static void _replace<T extends Object>(T service) {
    if (Injector.instance.isRegistered<T>()) Injector.instance.unregister<T>();
    Injector.instance.registerSingleton<T>(service);
  }
}
