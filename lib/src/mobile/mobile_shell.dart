import "dart:async";
import "dart:io";
import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:file_selector/file_selector.dart" as picker;
import "package:flutter/foundation.dart" show Uint8List;
import "package:material_ui/material_ui.dart";
import "package:path_provider/path_provider.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../app/amped_menus.dart";
import "../app/playlist_persistence.dart";
import "../common/content_width.dart";
import "../dialogs/resume_page.dart";
import "../library/library_source_manager.dart";
import "../library/library_view_settings.dart";
import "../library/media_library.dart";
import "../library/play_stats.dart";
import "../library/ratings.dart";
import "../library/saved_playlists.dart";
import "../player/album_art.dart";
import "../player/cover_files.dart";
import "../player/eq_presets.dart";
import "../player/player_state.dart";
import "../player/player_vis_source.dart";
import "../player/playlist.dart";
import "../player/tag_cache.dart";
import "../remote/remote_credentials.dart";
import "../skin/skin_manager.dart";
import "../skin/skin_views.dart";
import "background_refresh.dart";
import "device_bridge.dart";
import "device_music.dart";
import "eq_preview.dart";
import "mobile_about_page.dart";
import "mobile_file_info.dart";
import "mobile_files.dart";
import "mobile_menu_sheet.dart";
import "mobile_playlists_page.dart";
import "mobile_preferences_page.dart";
import "mobile_presets.dart";
import "mobile_skins_page.dart";
import "mobile_visualizer.dart";
import "mobile_window_stack.dart";

/// The app on a phone or tablet: the player's windows on one screen. It is what the classic windows ask things
/// of, as the desktop's shell is.
class MobileShell extends ChangeNotifier implements ClassicHost {
  MobileShell({
    required this.player,
    required this.skins,
    required this.localizations,
    PlaylistPersistence? persistence,
    LibrarySourceManager? sources,
    DeviceBridge? bridge,
    DeviceMusic? music,
    this._presetStore,
  }) : bridge = bridge ?? DeviceBridge(),
       persistence = persistence ?? PlaylistPersistence.playlistOnly(player) {
    this.sources = sources ?? _makeSources();
    this.music = music ?? _makeMusic();
    skins.followShades(isShaded);
    player.addListener(notifyListeners);
    player.addListener(_loadPlayingRating);
    if (Platform.isAndroid) player.onUnreadable = _recoverAccess;
  }

  /// Where the visualizer's presets are, when not the app's own folder.
  final PresetStore? _presetStore;

  /// Counts each time the feature guide is asked for again; the guide shows
  /// itself from the start whenever this changes.
  final ValueNotifier<int> guideReplays = ValueNotifier(0);

  /// Shows the whole feature guide again, whatever was seen before.
  void replayGuide() => guideReplays.value++;

  @override
  final PlayerState player;
  final SkinManager skins;
  final AppLocalizations localizations;
  final PlaylistPersistence persistence;

  /// The remote sources (Plex, Jellyfin...) of the Media Library.
  late final LibrarySourceManager sources;

  /// The star ratings: those of a server that keeps them are on it, the
  /// rest beside the tags.
  late final Ratings ratings = Ratings(
    () => switch (player.playlist.tagCache) {
      final RatingStore store => store,
      _ => null,
    },
    servers: sources,
  );

  /// The playlists kept by name, in the tag cache's database.
  final SavedPlaylists savedPlaylists = SavedPlaylists();

  /// How often things were played, for the Media Library's statistics.
  late final PlayStats playStats = PlayStats(
    () => switch (player.playlist.tagCache) {
      final PlayStatsStore store => store,
      _ => null,
    },
  );

  /// How the Media Library was left; null if it never was.
  LibraryViewSettings? libraryViewSettings;
  Future<void>? _librarySettings;

  /// Whether [libraryViewSettings] has been read.
  bool get libraryViewSettingsRead => _librarySettingsRead;
  bool _librarySettingsRead = false;

  /// Reads [libraryViewSettings], once.
  Future<void> readLibraryViewSettings() => _librarySettings ??= () async {
    final prefs = await SharedPreferences.getInstance();
    if (LibraryViewSettings.saved(prefs)) {
      libraryViewSettings ??= LibraryViewSettings.load(prefs);
    }
    _librarySettingsRead = true;
  }();

  void saveLibraryViewSettings(LibraryViewSettings settings) {
    libraryViewSettings = settings;
    unawaited(SharedPreferences.getInstance().then(settings.save));
  }

  /// Counts a play of [entry] in the statistics: a song or a podcast episode
  /// (audiobooks are not counted).
  void _countPlay(PlaylistEntry entry) {
    final location = entry.location;
    if (sources.isBook(location)) return;
    unawaited(
      playStats.record(
        location,
        sources.isPodcast(location) ? PlayKind.podcast : PlayKind.music,
        title: entry.trackTitle ?? entry.title,
        artist: entry.artist,
        album: entry.album,
      ),
    );
  }

  /// Asks for a name, offering [value]; null when cancelled.
  Future<String?> askName(String title, String value) =>
      _promptName(title, value);

  /// Saves the playlist under a name that is asked for, in place of any
  /// saved under it before.
  @override
  Future<void> saveList() async {
    if (player.playlist.isEmpty) {
      showMessage(localizations.mobilePlaylistEmpty);
      return;
    }
    final name = await _promptName(
      localizations.mlPlaylistNamePrompt,
      localizations.mlPlaylistDefaultName,
    );
    if (name != null) await savePlaylistAs(name);
  }

  /// Saves the playlist as [name].
  Future<void> savePlaylistAs(String name) async {
    final replaced = [
      for (final saved in savedPlaylists.playlists)
        if (saved.name == name) saved.id,
    ];
    await savedPlaylists.create(name, [
      for (final entry in player.playlist.entries)
        SavedPlaylistItem(
          entry.location,
          title: entry.title,
          duration: entry.duration,
        ),
    ]);
    for (final id in replaced) {
      await savedPlaylists.delete(id);
    }
    showMessage(localizations.mobilePlaylistSaved(name));
  }

  /// The saved playlists, to load one.
  @override
  Future<void> loadList() async =>
      _push((_) => MobilePlaylistsPage(shell: this));

  /// Puts [saved] in place of the playlist and goes back to the player.
  Future<void> loadPlaylist(SavedPlaylist saved) async {
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
    final support = await supportFolder();
    // Through a list file, which keeps the titles it was saved with.
    final folder = await Directory(support).createTemp("amped-list");
    try {
      final path = "${folder.path}/list.m3u8";
      await savedPlaylists.export(
        SavedPlaylist(saved.id, saved.name, [
          for (final item in saved.items)
            SavedPlaylistItem(
              relocatedLocation(item.location, support),
              title: item.title,
              duration: item.duration,
            ),
        ]),
        path,
      );
      player.stop();
      if (saved.items.isEmpty) {
        player.playlist.clear();
      } else {
        await player.playlist.replace([path], trustListTitles: false);
      }
    } finally {
      await folder.delete(recursive: true);
    }
  }

  Future<void> renamePlaylist(SavedPlaylist saved) async {
    final name = await _promptName(
      localizations.mlRenamePlaylistTitle,
      saved.name,
    );
    if (name != null) await savedPlaylists.rename(saved.id, name);
  }

  /// Keeps the playlist file at [path], called [fileName], as a saved
  /// playlist and loads it (unless [load] is false). Of its entries, those
  /// that can be reached from here are kept: addresses, and files the app can
  /// read. Returns whether there were any.
  Future<bool> importPlaylist(
    String path,
    String fileName, {
    bool load = true,
  }) async {
    final listed = await Playlist.readList(path);
    final items = [
      for (final item in listed)
        if (item.location.contains("://") || File(item.location).existsSync())
          SavedPlaylistItem(
            item.location,
            title: item.title,
            duration: item.duration,
          ),
    ];
    if (items.isEmpty) {
      showMessage(localizations.mobileNothingInPlaylist);
      return false;
    }
    final dot = fileName.lastIndexOf(".");
    final saved = await savedPlaylists.create(
      dot > 0 ? fileName.substring(0, dot) : fileName,
      items,
    );
    if (load) await loadPlaylist(saved);
    if (items.length < listed.length) {
      showMessage(
        localizations.mobileSkippedEntries(listed.length - items.length),
      );
    }
    return true;
  }

  /// The app's own folder, where its files are.
  Future<String> Function() supportFolder = () async =>
      (await getApplicationSupportDirectory()).path;

  Future<String?> _promptName(String title, String value) async {
    final context = _context;
    if (context == null) return null;
    final name = await showDialog<String>(
      context: context,
      builder: (_) =>
          _NameDialog(title: title, value: value, text: localizations),
    );
    final trimmed = name?.trim() ?? "";
    return trimmed.isEmpty ? null : trimmed;
  }

  /// What the app asks of the phone's system.
  final DeviceBridge bridge;

  /// The music on the phone itself: the Music library on iOS, folders on
  /// Android; null elsewhere.
  late final DeviceMusic? music;

  DeviceMusic? _makeMusic() => Platform.isIOS
      ? MusicAppLibrary(
          bridge,
          exportFolder: () async =>
              "${(await getTemporaryDirectory()).path}/amped_music",
          onTracks: (tracks) => unawaited(_keepSourceTags(tracks)),
        )
      : Platform.isAndroid
      ? FolderMusic(bridge)
      : null;

  /// The song of the Music library [location] names, or null.
  (MusicAppLibrary, String)? _song(String location) {
    final library = music;
    final parsed = SourceLocation.parse(location);
    return library is MusicAppLibrary && parsed?.sourceId == musicSourceId
        ? (library, parsed!.itemId)
        : null;
  }

  /// The address to play [location] from: a file of a Music library song, or
  /// what a remote source gives.
  Future<String> resolveLocation(String location) async {
    if (_song(location) case (final library, final id)) {
      return library.resolve(id);
    }
    return sources.resolve(location);
  }

  /// The cover of the source track [location].
  Future<Uint8List?> artworkOf(String location) async {
    if (_song(location) case (final library, final id)) {
      return library.artwork(id);
    }
    return sources.artwork(location);
  }

  /// Tracks that were tried again after asking for access.
  final Set<String> _askedFor = {};

  /// Android: a track that won't open may only be one Amped is not allowed
  /// to read, such as when the permission was refused or taken back. Asks
  /// for it and plays the track again, or says what to do. Returns whether
  /// that was the trouble.
  Future<bool> _recoverAccess(PlaylistEntry entry, int index) async {
    if (entry.isUrl) return false;
    try {
      final file = await File(entry.location).open();
      await file.close();
      return false;
    } on FileSystemException catch (error) {
      // EACCES: the file is there, and Android won't let Amped read it.
      if (error.osError?.errorCode != 13) return false;
    } on Object {
      return false;
    }
    if (_askedFor.add(entry.location) && await bridge.audioAccess()) {
      unawaited(player.playIndex(index));
    } else {
      _accessNeeded();
    }
    return true;
  }

  void _accessNeeded() => _showBar(
    localizations.mobileNeedsAccess,
    action: SnackBarAction(
      label: localizations.mobileSettings,
      onPressed: () => unawaited(bridge.openSettings()),
    ),
  );

  /// Shows [message] at the bottom, in place of the one that is there. On a
  /// wide screen it floats, no wider than a dialog.
  void _showBar(String message, {SnackBarAction? action}) {
    final context = messengerKey.currentContext;
    final wide =
        context != null && MediaQuery.sizeOf(context).width > maxContentWidth;
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: action,
          behavior: wide ? SnackBarBehavior.floating : null,
          width: wide ? maxSnackBarWidth : null,
        ),
      );
  }

  /// The widest a message at the bottom gets.
  static const maxSnackBarWidth = 560.0;

  /// Android's folder picker, once the app may read audio files.
  Future<String?> _pickAndroidFolder() async {
    if (!await bridge.audioAccess()) {
      _accessNeeded();
      return null;
    }
    try {
      return await picker.getDirectoryPath();
    } on Object catch (error) {
      // One that is no path, such as on a card or in the cloud.
      Arcane.log(
        "Could not pick the folder",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "MobileShell",
      );
      showMessage(localizations.mobileFolderUnreadable);
      return null;
    }
  }

  /// The tracks of a folder the user picks, to put on the playlist. Android
  /// plays them where they are; iOS only lends a folder for a moment, so
  /// they are copied into the app.
  Future<List<String>> pickFolderTracks() async {
    try {
      final List<String> found;
      if (Platform.isIOS) {
        final picked = await bridge.pickFolder(
          "${await supportFolder()}/amped/Music",
          handheldExtensions,
        );
        if (picked == null) return const [];
        if (picked.failed > 0) {
          showMessage(localizations.mobileFilesFailed(picked.failed));
        }
        found = picked.paths;
      } else {
        final folder = await _pickAndroidFolder();
        if (folder == null) return const [];
        found = await playableFilesIn(folder);
      }
      final tracks = [
        for (final path in found)
          if (isHandheldPlayable(path)) path,
      ];
      if (tracks.isEmpty) showMessage(localizations.mobileNoMusicInFolder);
      return tracks;
    } on Object catch (error) {
      Arcane.log(
        "Could not add the folder",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "MobileShell",
      );
      showMessage(localizations.mobileImportFailed);
      return const [];
    }
  }

  /// Android: adds a folder to the Media Library, watched for changes.
  Future<void> addMusicFolder() async {
    final folders = music;
    if (folders is! FolderMusic) return;
    final folder = await _pickAndroidFolder();
    if (folder != null) await folders.add(folder);
  }

  /// A rating as stars: `★★★`.
  static String starsOf(int stars) => "★" * stars;

  /// The choices of a "Rate" menu for the items at [locations].
  List<NativeMenuItem> ratingItems(List<String> locations) =>
      AmpedMenus.ratingItems(
        ratings,
        localizations,
        locations,
        starsLabel: starsOf,
        onRate: rate,
      );

  /// Rates [locations] with [stars], 0 for none, and says so when a server
  /// didn't take it.
  Future<void> rate(List<String> locations, int stars) async {
    await ratings.rate(locations, stars);
    if (locations.any((location) => ratings.ratingOf(location) != stars)) {
      showMessage(localizations.mobileRatingFailed);
    }
  }

  /// Fetches what is needed to show the server's ratings of [locations]:
  /// items of the playlist whose source wasn't looked at yet in this run.
  Future<void> loadRatings(Iterable<String> locations) => Future.wait([
    for (final location in locations) sources.loadRating(location),
  ]);

  /// How long the playlist's track menu waits for a server before it opens
  /// without knowing the ratings.
  static const Duration ratingWait = Duration(seconds: 2);

  /// Opens the playlist's track menu, with the ratings the tracks have: a
  /// menu opened before they are known would tick "No rating".
  Future<void> _showTrackMenu() async {
    final playlist = player.playlist;
    await loadRatings([
      for (final index in playlist.selected) playlist.entries[index].location,
    ]).timeout(ratingWait, onTimeout: () => const []);
    await showItems(_trackMenu());
  }

  /// The item whose rating was last asked for.
  String? _ratingAskedFor;

  void _loadPlayingRating() {
    final location = player.playing
        ? player.playlist.currentEntry?.location
        : null;
    if (location == null || location == _ratingAskedFor) return;
    _ratingAskedFor = location;
    unawaited(loadRatings([location]));
  }

  LibrarySourceManager _makeSources() => LibrarySourceManager(
    local: MediaLibrary(),
    credentials: SecureCredentialStore(),
    // The playlist takes the titles of source tracks from the tag cache.
    onTracks: (tracks) => unawaited(_keepSourceTags(tracks)),
    progressStore: () => switch (player.playlist.tagCache) {
      final ProgressStore store => store,
      _ => null,
    },
  );

  Future<void> _keepSourceTags(List<TrackTags> tracks) async {
    await player.playlist.tagCache?.store(tracks);
    await player.playlist.takeSourceTags();
  }

  /// Lets the player and playlist play what the sources hold: their
  /// addresses, covers and how far an episode was heard.
  void attachSources() {
    SourceLocation.resolver = resolveLocation;
    SourceLocation.artworkResolver = artworkOf;
    player.resumeOffer = _offerResume;
    player.playCounter = _countPlay;
    player.progressReporter = (entry, position, length, {required finished}) {
      // The Music library keeps no place in its songs for us.
      if (_song(entry.location) != null) return;
      unawaited(
        sources.saveProgress(
          entry.location,
          position,
          length,
          finished: finished,
        ),
      );
    };
  }

  Future<Duration?> _offerResume(PlaylistEntry entry) async {
    if (_song(entry.location) != null) return null;
    final position = await sources.resumePosition(entry.location);
    // Seconds into an episode are not worth a question.
    if (position == null || position < const Duration(seconds: 10)) {
      return null;
    }
    if (player.autoResume) return position;
    final context = _context;
    // In the background there is nobody to ask, and the music must go on:
    // it continues where it was left.
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (context == null ||
        !context.mounted ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed)) {
      return position;
    }
    final title = entry.title.isEmpty ? entry.location : entry.title;
    final resume = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizations.resumeTitle),
        content: Text(
          localizations.resumePrompt(title, ResumePage.clock(position)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(localizations.resumeStartOver),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(localizations.resumeContinue),
          ),
        ],
      ),
    );
    return resume ?? false ? position : null;
  }

  /// The cover of what is at [location], for the system's media controls.
  Future<Uint8List?> readCover(String location) async {
    if (SourceLocation.isSource(location)) return artworkOf(location);
    return await readArtwork(location) ?? await readCoverFile(location);
  }

  /// Replaces the playlist with [locations], plays the one at [start] and
  /// goes back to the player.
  Future<void> playTracks(List<String> locations, {int start = 0}) async {
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
    player.stop();
    player.playlist.clear();
    await player.playlist.add(locations);
    await player.playIndex(start);
  }

  Future<void> addToPlaylist(List<String> locations) async {
    await player.playlist.add(locations);
    showMessage(localizations.mobileAddedToPlaylist(locations.length));
  }

  /// Goes back to the player and shows the Media Library's window.
  void showLibrary() {
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
    setLibraryOpen(true);
    revealRequest
      ..value = null
      ..value = SkinWindow.library;
  }

  /// Where dialogs, sheets and pages open, and messages show.
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey();
  final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey();

  BuildContext? get _context => navigatorKey.currentContext;

  Timer? _saveTimer;

  Duration? _backgroundEvery;

  /// Tells the system when to wake the app up to refresh the sources, now and
  /// whenever a source is added, removed or set differently.
  void _watchBackgroundRefresh() {
    void update() {
      final every = BackgroundRefresh.frequencyFor(sources.remotes);
      if (every == _backgroundEvery && _backgroundScheduled) return;
      _backgroundEvery = every;
      _backgroundScheduled = true;
      unawaited(BackgroundRefresh.schedule(sources.remotes));
    }

    sources.addListener(update);
    update();
  }

  bool _backgroundScheduled = false;

  /// Loads what the last run left and starts keeping the playlist.
  Future<void> restore() async {
    // First: the playlist's source tracks need their sources.
    await sources.restore(await SharedPreferences.getInstance());
    _watchBackgroundRefresh();
    // Looks at the sources as their settings say while the app is open; the
    // system does it when it isn't (see BackgroundRefresh).
    sources.startRefreshing();
    await persistence.restorePlaylist();
    // The tag cache, which keeps them, is open now.
    unawaited(ratings.load());
    if (player.playlist.tagCache case final cache?) {
      await savedPlaylists.open(cache);
    }
    unawaited(playStats.load());
    // Android's folders. The Music library is asked for when the Media
    // Library is opened, as asking brings up the system's question.
    if (music case final FolderMusic folders) {
      if (player.playlist.tagCache case final cache?) {
        await folders.library.open(cache);
      }
      unawaited(folders.load());
    }
    player.playlist.addListener(_saveSoon);
  }

  /// A phone can end the app at any moment, so the playlist is saved soon
  /// after it changes.
  void _saveSoon() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 1), () => unawaited(save()));
  }

  Future<void> save() async {
    _saveTimer?.cancel();
    await persistence.savePlaylist(player.playlist);
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    player.playlist.removeListener(_saveSoon);
    player.removeListener(notifyListeners);
    player.removeListener(_loadPlayingRating);
    ratings.dispose();
    savedPlaylists.dispose();
    playStats.dispose();
    music?.dispose();
    _albumArt?.dispose();
    windows.dispose();
    revealRequest.dispose();
    visualizer.dispose();
    vis.dispose();
    super.dispose();
  }

  void showMessage(String message) => _showBar(message);

  void _notAvailable() => showMessage(localizations.mobileNotAvailable);

  // --- The classic windows' host ------------------------------------------

  @override
  ClassicSkinData? get skin => skins.current.classicData;

  @override
  final ValueNotifier<String?> songTitleOverride = ValueNotifier(null);

  @override
  PlaylistNavigator? playlistNavigator;

  /// The unscaled sizes of the windows whose places the screen sets.
  Size playlistSize = SkinWindow.pl.defaultSize;
  Size visSize = SkinWindow.vis.defaultSize;
  Size albumArtSize = SkinWindow.albumArt.defaultSize;
  Size librarySize = SkinWindow.library.defaultSize;

  /// Where the player's windows are.
  final WindowStack windows = WindowStack();

  /// A window to scroll into view.
  final ValueNotifier<SkinWindow?> revealRequest = ValueNotifier(null);

  /// The playing item's cover, for the Album Art window.
  NowPlayingArt get albumArt =>
      _albumArt ??= NowPlayingArt(player, read: readCover);
  NowPlayingArt? _albumArt;

  static const _libraryOpenKey = "amped.mobile_library_open";

  /// Whether the Media Library's window is open.
  bool get libraryOpen => _libraryOpen;
  bool _libraryOpen = false;

  void setLibraryOpen(bool value) {
    if (_libraryOpen == value) return;
    _libraryOpen = value;
    notifyListeners();
    unawaited(
      SharedPreferences.getInstance().then(
        (prefs) => prefs.setBool(_libraryOpenKey, value),
      ),
    );
  }

  /// Loads which of the app's own windows were open, and where they all were.
  Future<void> loadWindows() async {
    final prefs = await SharedPreferences.getInstance();
    _libraryOpen = prefs.getBool(_libraryOpenKey) ?? false;
    await loadVisOpen();
    await windows.load();
  }

  /// The visualization presets, and when they run.
  late final VisHost vis = VisHost(
    PlayerVisSource(player),
    store: injector<KeyValueStore>(),
    presets: _presetStore,
  );
  late final MobileVisualizer visualizer = MobileVisualizer(this);
  late final MobilePresets presets = MobilePresets(this);

  /// Goes back to the player and shows the visualizer's window.
  void showVisualizer() {
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
    setVisOpen(true);
    revealRequest
      ..value = null
      ..value = SkinWindow.vis;
  }

  static const _visOpenKey = "amped.mobile_vis_open";

  /// Whether the visualizer's window was opened. Only the user opens it.
  bool get visOpen => _visOpen;
  bool _visOpen = false;

  void setVisOpen(bool value) {
    if (_visOpen == value) return;
    _visOpen = value;
    notifyListeners();
    unawaited(
      SharedPreferences.getInstance().then(
        (prefs) => prefs.setBool(_visOpenKey, value),
      ),
    );
  }

  Future<void> loadVisOpen() async {
    final prefs = await SharedPreferences.getInstance();
    _visOpen = prefs.getBool(_visOpenKey) ?? false;
  }

  /// Whether [window] is in windowshade mode.
  bool isShaded(SkinWindow window) => switch (window) {
    SkinWindow.main => player.windowShade,
    SkinWindow.eq => player.eqShade,
    SkinWindow.pl => player.plShade,
    _ => false,
  };

  /// The shape the skin cuts [window] to (`region.txt`), in skin pixels, or
  /// null when it is a plain rectangle.
  Path? windowShape(SkinWindow window) {
    final key = skins.current.regionKey(window);
    return key == null ? null : skin?.region(key);
  }

  /// Shades or unshades [window].
  void toggleShade(SkinWindow window) {
    switch (window) {
      case SkinWindow.main:
        player.toggleWindowShade();
      case SkinWindow.eq:
        player.toggleEqShade();
      case SkinWindow.pl:
        player.togglePlShade();
      default:
        break;
    }
  }

  @override
  Size baseSize(SkinWindow window) {
    final full = fullSize(window);
    return isShaded(window) ? Size(full.width, SkinWindow.shadeHeight) : full;
  }

  @override
  Size fullSize(SkinWindow window) => switch (window) {
    SkinWindow.main => skin?.mainSize ?? window.defaultSize,
    SkinWindow.pl => playlistSize,
    SkinWindow.vis => visSize,
    SkinWindow.albumArt => albumArtSize,
    SkinWindow.library => librarySize,
    _ => window.defaultSize,
  };

  /// The windows are as big as the screen makes them.
  @override
  void resize(SkinWindow window, Size size) {}

  @override
  void setOpen(SkinWindow window, bool open) {
    switch (window) {
      case SkinWindow.eq:
        player.setEqOpen(open);
      case SkinWindow.pl:
        player.setPlOpen(open);
      case SkinWindow.vis:
        setVisOpen(open);
      case SkinWindow.albumArt:
        player.setAlbumArtOpen(open);
      case SkinWindow.library:
        setLibraryOpen(open);
      default:
        // The main window stays, and there are no other windows.
        break;
    }
  }

  @override
  bool isWindowVisible(SkinWindow window) => switch (window) {
    SkinWindow.main => true,
    SkinWindow.eq => player.eqOpen,
    SkinWindow.pl => player.plOpen,
    SkinWindow.vis => visOpen,
    SkinWindow.albumArt => player.albumArtOpen,
    SkinWindow.library => libraryOpen,
    _ => false,
  };

  @override
  void toggle(SkinWindow window) => setOpen(window, !isWindowVisible(window));

  /// Menus are sheets, which don't open at a point.
  @override
  Offset windowOrigin(SkinWindow window) => Offset.zero;

  @override
  Offset get cursorPosition => Offset.zero;

  @override
  Offset toGlobal(SkinWindow window, Offset skinPoint) => skinPoint;

  @override
  void showMenu(ClassicMenu menu, Offset? position) {
    if (menu == ClassicMenu.playlistContext) {
      unawaited(_showTrackMenu());
      return;
    }
    if (menu == ClassicMenu.eqPresets) {
      unawaited(_showEqPresets());
      return;
    }
    if (menu == ClassicMenu.playlistFileInfo) {
      unawaited(showSelectedFileInfo());
      return;
    }
    final isMain = menu == ClassicMenu.main || menu == ClassicMenu.options;
    final icons = switch (menu) {
      ClassicMenu.main || ClassicMenu.options => menuIcons,
      // MISC's own menu leads to the sort list.
      ClassicMenu.playlistSort || ClassicMenu.playlistMisc => sortIcons,
      _ => const <String, IconData>{},
    };
    unawaited(
      showItems(
        menuItems(menu),
        icons: icons,
        pages: isMain
            ? {localizations.skins, localizations.preferences}
            : const {},
      ),
    );
  }

  Future<void> showItems(
    List<NativeMenuItem> items, {
    Map<String, IconData> icons = const {},
    Set<String> pages = const {},
    Map<NativeMenuItem, TouchMenuDetail> details = const {},
    Map<NativeMenuItem, Widget> previews = const {},
    List<TouchMenuSection> sections = const [],
    Set<String>? folded,
    VoidCallback? onFold,
    Listenable? changes,
    TouchMenuContent Function()? latest,
    ({Color background, Color text})? colors,
    String? title,
  }) async {
    final context = _context;
    if (context == null) return;
    if (touchMenuItems(items).isEmpty) {
      _notAvailable();
      return;
    }
    await showTouchMenu(
      context,
      items,
      icons: icons,
      pages: pages,
      details: details,
      previews: previews,
      sections: sections,
      folded: folded,
      onFold: onFold,
      changes: changes,
      latest: latest,
      colors: colors,
      title: title,
    );
  }

  /// What [menu] holds on a phone.
  List<NativeMenuItem> menuItems(ClassicMenu menu) {
    final playlist = player.playlist;
    final text = localizations;
    return switch (menu) {
      ClassicMenu.main || ClassicMenu.options => _mainMenu(),
      ClassicMenu.visualization || ClassicMenu.eqPresets => const [],
      ClassicMenu.playlistContext => _trackMenu(),
      ClassicMenu.playlistAdd => [
        NativeMenuItem(
          label: text.addFiles,
          onSelected: () => unawaited(addFiles()),
        ),
        NativeMenuItem(
          label: text.addFolder,
          onSelected: () => unawaited(addFolder()),
        ),
        NativeMenuItem(
          label: text.addUrl,
          onSelected: () => unawaited(addUrl()),
        ),
      ],
      ClassicMenu.playlistRemove => AmpedMenus.playlistRemove(playlist, text),
      ClassicMenu.playlistRemoveMisc => AmpedMenus.playlistRemoveMisc(
        playlist,
        text,
      ),
      ClassicMenu.playlistSelect => AmpedMenus.playlistSelect(playlist, text),
      // File info has nothing to choose from on a phone: it opens at once.
      ClassicMenu.playlistMisc => [
        for (final item in AmpedMenus.playlistMisc(
          playlist,
          text,
          onFileInfo: () => unawaited(showSelectedFileInfo()),
          onRebuildTitles: _rebuildTitles,
        ))
          item.label == text.fileInfo
              ? NativeMenuItem(
                  label: text.fileInfoEllipsis,
                  onSelected: () => unawaited(showSelectedFileInfo()),
                )
              : item,
      ],
      ClassicMenu.playlistFileInfo => AmpedMenus.playlistFileInfo(
        text,
        onFileInfo: () => unawaited(showSelectedFileInfo()),
      ),
      ClassicMenu.playlistSort => AmpedMenus.playlistSort(playlist, text),
      ClassicMenu.playlistMiscOptions => AmpedMenus.playlistMiscOptions(
        playlist,
        text,
        onRebuildTitles: _rebuildTitles,
      ),
      ClassicMenu.playlistList => [
        NativeMenuItem(label: text.newPlaylist, onSelected: playlist.clear),
        NativeMenuItem(
          label: text.savePlaylist,
          onSelected: () => unawaited(saveList()),
        ),
        NativeMenuItem(
          label: text.openPlaylist,
          onSelected: () => unawaited(loadList()),
        ),
      ],
    };
  }

  /// The main menu. Adding to the playlist, and saving and opening one, are
  /// in the playlist window's own menus and the Media Library.
  List<NativeMenuItem> _mainMenu() {
    final text = localizations;
    return [
      NativeMenuItem(
        label: text.equalizer,
        checked: player.eqOpen,
        onSelected: () => toggle(SkinWindow.eq),
      ),
      NativeMenuItem(
        label: text.playlistEditor,
        checked: player.plOpen,
        onSelected: () => toggle(SkinWindow.pl),
      ),
      NativeMenuItem(
        label: text.albumArt,
        checked: player.albumArtOpen,
        onSelected: () => toggle(SkinWindow.albumArt),
      ),
      NativeMenuItem(
        label: text.visualizerTitle,
        checked: visOpen,
        onSelected: () => toggle(SkinWindow.vis),
      ),
      NativeMenuItem(
        label: text.mediaLibrary,
        checked: libraryOpen,
        onSelected: () => toggle(SkinWindow.library),
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(label: text.skins, onSelected: showSkins),
      NativeMenuItem(label: text.preferences, onSelected: showPreferences),
      const NativeMenuItem.separator(),
      NativeMenuItem(label: text.aboutAmpedTitle, onSelected: showAbout),
    ];
  }

  List<NativeMenuItem> _trackMenu() {
    final playlist = player.playlist;
    final selected = playlist.selected;
    final any = selected.isNotEmpty;
    return [
      NativeMenuItem(
        label: localizations.playItems,
        onSelected: any
            ? () => unawaited(player.playIndex(selected.reduce(min)))
            : null,
      ),
      NativeMenuItem(
        label: localizations.removeItems,
        onSelected: any ? playlist.removeSelected : null,
      ),
      NativeMenuItem(
        label: localizations.cropFiles,
        onSelected: any ? playlist.crop : null,
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(label: localizations.rateItems, children: _rate()),
    ];
  }

  /// The "Rate" choices for the playlist's selected items.
  List<NativeMenuItem> _rate() {
    final playlist = player.playlist;
    return ratingItems([
      for (final index in playlist.selected) playlist.entries[index].location,
    ]);
  }

  /// Reads anew the titles of the picked tracks, or of all with none picked:
  /// a finger rarely has some picked, and the entry must do something.
  void _rebuildTitles() {
    final playlist = player.playlist;
    if (playlist.isEmpty) {
      showMessage(localizations.mobilePlaylistEmpty);
    } else if (playlist.selected.isEmpty) {
      unawaited(
        playlist.rebuildTitles({
          for (var i = 0; i < playlist.length; i++) i,
        }),
      );
    } else {
      unawaited(playlist.rebuildSelectedTitles());
    }
  }

  /// File info of the picked tracks, or of the current one with none picked.
  Future<void> showSelectedFileInfo() {
    final playlist = player.playlist;
    final picked = [
      for (final index in playlist.selected.toList()..sort())
        playlist.entries[index],
    ];
    return _showFileInfoOf(
      picked.isEmpty ? [?playlist.currentEntry] : picked,
    );
  }

  /// One entry after another, until one is cancelled or backed out of.
  Future<void> _showFileInfoOf(List<PlaylistEntry> entries) async {
    if (entries.isEmpty) {
      showMessage(localizations.mobilePlaylistEmpty);
      return;
    }
    for (final (index, entry) in entries.indexed) {
      final navigator = navigatorKey.currentState;
      if (navigator == null) return;
      final position = index + 1;
      final ok = await navigator.push(
        MaterialPageRoute<bool>(
          builder: (_) => entry.isUrl
              ? MobileTrackDetails(
                  entry: entry,
                  localizations: localizations,
                  readCover: readCover,
                  position: position,
                  total: entries.length,
                )
              : MobileFileInfoPage(
                  shell: this,
                  path: entry.location,
                  position: position,
                  total: entries.length,
                ),
        ),
      );
      if (ok != true) return;
    }
  }

  Future<void> _showEqPresets() async {
    final presets = await EqPresets.load();
    // The preset the sliders are at: the last applied when it still is,
    // else the first that matches (AUTO applies presets without recording).
    final last = await EqPresets.lastPreset();
    bool isCurrent(EqPreset preset) =>
        preset.preamp == player.preamp &&
        EqPreset(name: "", preamp: player.preamp, bands: player.eqBands) ==
            EqPreset(name: "", preamp: preset.preamp, bands: preset.bands);
    final matching = presets.values.where(isCurrent).toList();
    final active = matching.isEmpty
        ? null
        : matching.firstWhere(
            (preset) => preset.name == last,
            orElse: () => matching.first,
          );
    final previews = <NativeMenuItem, Widget>{};
    NativeMenuItem entry(EqPreset preset) {
      final item = NativeMenuItem(
        label: preset.name,
        checked: preset == active,
        onSelected: () {
          player.applyEq(preset.preamp, preset.bands);
          unawaited(EqPresets.setLastPreset(preset.name));
        },
      );
      previews[item] = EqPreview(bands: preset.bands);
      return item;
    }

    // Each kind by name, those that come with the app first.
    int byName(EqPreset a, EqPreset b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase());
    final all = presets.values.toList()..sort(byName);
    final builtIn = [
      for (final preset in all)
        if (EqPresets.isBuiltin(preset.name)) entry(preset),
    ];
    final custom = [
      for (final preset in all)
        if (!EqPresets.isBuiltin(preset.name)) entry(preset),
    ];
    // Headings are only of use once there is something to tell apart.
    final sections = custom.isEmpty
        ? const <TouchMenuSection>[]
        : [
            if (builtIn.isNotEmpty)
              (
                id: "builtIn",
                title: localizations.visBuiltInHeading,
                items: builtIn,
              ),
            (
              id: "custom",
              title: localizations.visCustomHeading,
              items: custom,
            ),
          ];
    await showItems(
      [
        NativeMenuItem(
          label: localizations.reset,
          onSelected: () => player.applyEq(31, List.filled(10, 31)),
        ),
        const NativeMenuItem.separator(),
        ...builtIn,
        ...custom,
      ],
      previews: previews,
      sections: sections,
    );
  }

  /// The main menu, as the main window's button opens it.
  void showMainMenu() => showMenu(ClassicMenu.main, null);

  /// The main menu's icons, by label.
  Map<String, IconData> get menuIcons => {
    localizations.equalizer: Icons.equalizer,
    localizations.playlistEditor: Icons.queue_music,
    localizations.albumArt: Icons.album,
    localizations.visualizerTitle: Icons.graphic_eq,
    localizations.mediaLibrary: Icons.library_music,
    localizations.skins: Icons.palette,
    localizations.preferences: Icons.settings,
    localizations.aboutAmpedTitle: Icons.info_outline,
  };

  /// The sort list's icons, by label.
  Map<String, IconData> get sortIcons => {
    localizations.sortByTitle: Icons.title,
    localizations.sortByFilename: Icons.description,
    localizations.sortByPath: Icons.folder,
    localizations.sortByArtist: Icons.person,
    localizations.sortByAlbum: Icons.album,
    localizations.sortByArtistAlbum: Icons.recent_actors,
    localizations.reverseList: Icons.swap_vert,
    localizations.randomizeList: Icons.shuffle,
  };

  void showSkins() => _push((_) => MobileSkinsPage(shell: this));

  void showPreferences() => _push((_) => MobilePreferencesPage(shell: this));

  void _push(WidgetBuilder page) {
    unawaited(
      navigatorKey.currentState?.push(MaterialPageRoute<void>(builder: page)),
    );
  }

  // --- Files -------------------------------------------------------------

  /// Picks tracks, keeps copies of them and returns the copies' paths.
  Future<List<String>> _pickTracks() async {
    try {
      final picked = await picker.openFiles(
        acceptedTypeGroups: const [
          picker.XTypeGroup(
            label: "audio",
            mimeTypes: ["audio/*", "application/ogg"],
            uniformTypeIdentifiers: ["public.audio"],
          ),
        ],
      );
      if (picked.isEmpty) return const [];
      final support = await getApplicationSupportDirectory();
      final store = ImportedTracks(Directory("${support.path}/amped/Music"));
      final kept = <String>[];
      var unsupported = 0;
      for (final file in picked) {
        // By name first: the check by content reads the picked file.
        if (!isHandheldName(file.name)) {
          unsupported++;
          continue;
        }
        final path = await store.keep(file.path, file.name);
        if (isHandheldPlayable(path)) {
          kept.add(path);
        } else {
          unsupported++;
          await File(path).delete();
        }
      }
      if (unsupported > 0) {
        showMessage(localizations.mobileUnsupportedFiles(unsupported));
      }
      return kept;
    } on Object catch (error) {
      Arcane.log(
        "Could not add the picked files",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "MobileShell",
      );
      showMessage(localizations.mobileImportFailed);
      return const [];
    }
  }

  /// Eject: the picked tracks replace the playlist and play.
  @override
  Future<void> openFiles() async {
    final tracks = await _pickTracks();
    if (tracks.isEmpty) return;
    player.stop();
    player.playlist.clear();
    await player.playlist.add(tracks);
    await player.playIndex(0);
  }

  @override
  Future<void> addFiles() async {
    final tracks = await _pickTracks();
    if (tracks.isNotEmpty) await player.playlist.add(tracks);
  }

  @override
  Future<void> addUrl() async {
    final url = await _promptUrl();
    if (url != null) await player.playlist.add([url]);
  }

  @override
  Future<void> openUrl() async {
    final url = await _promptUrl();
    if (url == null) return;
    player.stop();
    player.playlist.clear();
    await player.playlist.add([url]);
    await player.playIndex(0);
  }

  Future<String?> _promptUrl() async {
    final context = _context;
    if (context == null) return null;
    var entered = "";
    final url = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizations.addUrl),
        content: TextField(
          autofocus: true,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: const InputDecoration(hintText: "https://"),
          onChanged: (value) => entered = value,
          onSubmitted: (value) => Navigator.of(context).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(localizations.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(entered),
            child: Text(localizations.ok),
          ),
        ],
      ),
    );
    final trimmed = url?.trim() ?? "";
    return trimmed.contains("://") ? trimmed : null;
  }

  @override
  Future<void> openFolder() async {
    final tracks = await pickFolderTracks();
    if (tracks.isNotEmpty) await playTracks(tracks);
  }

  @override
  Future<void> addFolder() async {
    final tracks = await pickFolderTracks();
    if (tracks.isNotEmpty) await player.playlist.add(tracks);
  }

  // --- The rest of the host ----------------------------------------------

  /// The system minimizes and ends apps; the windows have no buttons for it.
  @override
  void minimize() {}

  @override
  Future<void> quit() async {}

  @override
  void closeMainWindow() {}

  @override
  void clickClassicVis() => player.cycleClassicVis();

  @override
  void showFileInfo() {
    final entry = player.playlist.currentEntry;
    if (entry != null) unawaited(_showFileInfoOf([entry]));
  }

  @override
  void showAbout() => _push((_) => MobileAboutPage(shell: this));
}

/// Asks for a name, offering [value] picked out so typing replaces it.
class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.value,
    required this.text,
  });

  final String title;
  final String value;
  final AppLocalizations text;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.value,
  );

  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_pickOut);
  }

  /// After the frame: taking the focus puts the cursor at the end.
  void _pickOut() {
    if (!_focus.hasFocus) return;
    _focus.removeListener(_pickOut);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _name.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _name.text.length,
      );
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _name,
      focusNode: _focus,
      autofocus: true,
      onSubmitted: (name) => Navigator.of(context).pop(name),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(widget.text.cancel),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(_name.text),
        child: Text(widget.text.ok),
      ),
    ],
  );
}
