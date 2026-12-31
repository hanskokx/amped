import "dart:async";
import "dart:io";

import "package:amped_backup/amped_backup.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_downloads/amped_downloads.dart";
import "package:amped_general_preferences/amped_general_preferences.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_radio/amped_radio.dart";
import "package:amped_remote_sources/amped_remote_sources.dart"
    show DownloadsPage, SourcesStep, mediaSourcesPreferences;
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_updates/amped_updates.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:flutter/foundation.dart" show Uint8List, ValueListenable;
import "package:material_ui/material_ui.dart";
import "package:path_provider/path_provider.dart";
import "package:url_launcher/url_launcher.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../app/amped_menus.dart";
import "../app/backup_actions.dart";
import "../app/bookmark_actions.dart";
import "../app/bookmark_menu.dart";
import "../app/cast_playback.dart";
import "../app/directory_station_names.dart";
import "../app/playlist_generate_items.dart";
import "../app/playlist_persistence.dart";
import "../app/radio_favorite_items.dart";
import "../features/preferences/preferences_navigation.dart";
import "../features/preferences/preferences_registry.dart";
import "../player/album_art.dart";
import "../player/cover_files.dart";
import "../player/player_state.dart";
import "../player/player_tag_cache.dart";
import "../player/player_vis_source.dart";
import "background_refresh.dart";
import "cast_keep_awake.dart";
import "cast_sheet_header.dart";
import "device_bridge.dart";
import "device_music.dart";
import "mobile_about_page.dart";
import "mobile_backup.dart";
import "mobile_bookmark_files.dart";
import "mobile_device_music.dart";
import "mobile_file_info.dart";
import "mobile_file_picker.dart";
import "mobile_fullscreen_video.dart";
import "mobile_library_view.dart" show phoneLibrarySettings;
import "mobile_menu_sheet.dart";
import "mobile_menus.dart";
import "mobile_navigator.dart";
import "mobile_playback_sources.dart";
import "mobile_playlists_page.dart";
import "mobile_preferences_page.dart";
import "mobile_preferences_pages.dart";
import "mobile_presets.dart";
import "mobile_saved_playlists.dart";
import "mobile_sheets.dart";
import "mobile_skins_page.dart";
import "mobile_sources_page.dart";
import "mobile_update_page.dart";
import "mobile_visualizer.dart";
import "mobile_window_stack.dart";
import "mobile_window_state.dart";
import "nsd_lookup.dart";
import "postponed_sign_in.dart";
import "source_choice_dialog.dart";
import "video_folders.dart";
import "video_keep_awake.dart";
import "video_thumbnails.dart";

/// The app on a phone or tablet: the player's windows on one screen. It is what the classic windows ask things
/// of, as the desktop's shell is.
class MobileShell extends ChangeNotifier implements ClassicHost {
  MobileShell({
    required this.player,
    required this.skins,
    required this.localizations,
    required this.persistence,
    DeviceBridge? bridge,
    DeviceMusic? music,
    PhoneNotificationsApi? notices,
    this._presetStore,
    this._stationNames,
    bool? airPlay,
    VideoCastController? cast,
  }) : airPlay = airPlay ?? Platform.isIOS,
       bridge = bridge ?? DeviceBridge(),
       _musicOverride = music,
       _notices =
           notices ??
           SystemPhoneNotificationsApi(
             channelId: "com.ampedplayer.amped.sign_in",
             channelName: localizations.mobileSignInChannel,
             androidIcon: "ic_stat_amped",
           ) {
    skins.followShades(isShaded);
    player.addListener(notifyListeners);
    // A new picture size changes the Video window's height.
    player.video?.addListener(notifyListeners);
    _videoWasOpen = player.videoOpen;
    player.addListener(_revealOpenedVideo);
    _videoAwake = VideoKeepAwake(player, setAwake: this.bridge.setVideoAwake);
    player.addListener(playbackSources.loadPlayingRating);
    if (Platform.isAndroid) player.onUnreadable = device.recoverAccess;
    _startCasting(cast);
  }

  bool _videoWasOpen = false;
  late final VideoKeepAwake _videoAwake;

  /// Scrolls the Video window into view when it opens.
  void _revealOpenedVideo() {
    final opened = player.videoOpen && !_videoWasOpen;
    _videoWasOpen = player.videoOpen;
    if (!opened) return;
    revealRequest
      ..value = null
      ..value = SkinWindow.video;
  }

  /// Whether this is an iPhone or iPad. It plays elsewhere through AirPlay
  /// too, which the system does by itself, and suspends the app when it locks,
  /// so a cast keeps its screen on.
  final bool airPlay;

  /// The cast to a Chromecast or FCast device.
  VideoCastController? chromecast;
  CastPlayback? _casting;
  CastKeepAwake? _castAwake;

  /// Whether a cast is on or being started.
  ValueListenable<bool> get casting => _castAwake!.casting;

  /// Whether the list of cast devices is showing, which says what failed.
  bool _castSheetOpen = false;
  CastFailure? _castFailureSaid;

  void _startCasting(VideoCastController? given) {
    final cast = chromecast =
        given ??
        VideoCastController(
          lookup: nsdLookup(),
          // Nobody wants a phone in a pocket to start playing.
          pauseWhenLost: true,
          onStarted: player.castStarted,
          onEnded: player.castEnded,
          onFinished: player.castFinished,
        );
    final casting = _casting = CastPlayback(
      player: player,
      chromecast: cast,
      readCover: readCover,
    );
    player.cast = cast;
    player.castFollow = () {
      final target = cast.current;
      if (target != null) unawaited(casting.castTo(target));
    };
    _castAwake = CastKeepAwake(
      cast,
      bridge,
      // An iPhone's screen is on for as long, not only its processor.
      pausedLimit: airPlay ? const Duration(minutes: 5) : null,
    );
    cast.addListener(_sayCastFailure);
  }

  void _sayCastFailure() {
    final failure = chromecast?.failure;
    if (failure == _castFailureSaid) return;
    _castFailureSaid = failure;
    if (failure == null || _castSheetOpen) return;
    showMessage(
      castFailureText(
        Locale(localizations.localeName.split("_").first),
        failure,
      ),
    );
  }

  /// Whether a cast is on, or what is playing could start one.
  bool get _offersCast {
    final cast = chromecast;
    if (cast == null) return false;
    if (cast.active || cast.connecting) return true;
    return (player.playing || player.paused) &&
        VideoCastController.canCast(
          player.playlist.currentEntry?.location ?? "",
        );
  }

  /// Shows the devices to cast to, and the way back while casting.
  Future<void> showCast() async {
    final context = _context;
    final cast = chromecast;
    final casting = _casting;
    if (context == null || cast == null || casting == null) return;
    _castSheetOpen = true;
    await showPlatformSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => CastSheet(
        cast: cast,
        onCast: casting.castTo,
        onVolume: (level) => player.setVolume((level * 255).round()),
        header: CastSheetHeader(player: player, art: albumArt),
      ),
    );
    _castSheetOpen = false;
  }

  /// Where the visualizer's presets are, when not the app's own folder.
  final PresetStore? _presetStore;

  /// The music of a test, in place of the phone's.
  final DeviceMusic? _musicOverride;

  /// The notification that says a network share needs a login.
  final PhoneNotificationsApi _notices;

  /// How the playlist names its streams, or null to resolve them over the
  /// Radio Browser directory.
  final StationNames? _stationNames;

  /// Counts each time the feature guide is asked for again; the guide shows
  /// itself from the start whenever this changes.
  final ValueNotifier<int> guideReplays = ValueNotifier(0);

  /// Shows the whole feature guide again, whatever was seen before.
  void replayGuide() => guideReplays.value++;

  /// Whether the app offers Buy Me a Coffee: only a copy that is not from
  /// Google Play or the App Store does. False until [loadInstallSource].
  bool get offersCoffee => _offersCoffee;

  bool _offersCoffee = false;

  /// Asks the phone where this copy of the app is from.
  Future<void> loadInstallSource() async {
    _offersCoffee = !await bridge.fromStore();
    notifyListeners();
  }

  /// New releases, on a copy no store looks after; null on one from a store,
  /// and until [startUpdates].
  UpdatesBloc? get updates => _updates;

  UpdatesBloc? _updates;
  StreamSubscription<UpdatesState>? _updatesChanged;
  bool _updateShown = false;

  /// Looks for a newer release, now and every hour, unless a store does.
  /// Call after [loadInstallSource], which tells.
  void startUpdates({UpdatesApi? api, UpdateChecker? checker}) {
    if (!offersCoffee || _updates != null) return;
    final updates = _updates = UpdatesBloc(
      checker:
          checker ??
          UpdateChecker(
            releaseUrl: UpdatesApi.website.resolve("release.json"),
            interval: const Duration(hours: 1),
          ),
      api: api ?? UpdatesApi(install: (file) => bridge.installApk(file.path)),
      store: Injector.instance<KeyValueStore>(),
      announce: (_) => unawaited(_showUpdate()),
    );
    _updatesChanged = updates.stream.listen((_) => notifyListeners());
    updates.add(const UpdatesStarted());
  }

  Future<void> _showUpdate() async {
    final navigator = navigatorKey.currentState;
    final updates = _updates;
    if (navigator == null || updates == null || _updateShown) return;
    _updateShown = true;
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => MobileUpdatePage(updates: updates),
      ),
    );
    _updateShown = false;
  }

  @override
  final PlayerState player;
  final SkinManager skins;
  final AppLocalizations localizations;
  final PlaylistPersistence persistence;

  /// The radio of the Media Library: the genres, the list on show and the
  /// favorites. Built when its section is first opened.
  RadioBloc get radio => _radio ??= RadioBloc(
    directory: RadioBrowserApi(),
    store: Injector.instance<KeyValueStore>(),
  );

  RadioBloc? _radio;

  /// The remote sources (Plex, Jellyfin...) of the Media Library.
  final LibrarySourceManager sources =
      Injector.instance<LibrarySourceManager>();

  /// The offline copies of remote items.
  late final DownloadManager? downloads =
      Injector.instance.isRegistered<DownloadManager>()
      ? Injector.instance<DownloadManager>()
      : null;

  /// The star ratings: those of a server that keeps them are on it, the
  /// rest beside the tags.
  final Ratings ratings = Injector.instance<Ratings>();

  /// What the user keeps to get back to.
  final Bookmarks bookmarks = Injector.instance<Bookmarks>();

  /// Bookmarking what is picked or playing, and opening bookmarks. A bookmark
  /// is of one source's item, so no other source is asked about.
  late final BookmarkActions bookmarkActions = BookmarkActions(
    bookmarks: bookmarks,
    sources: sources,
    player: player,
    tagsOf: (location) =>
        switch (music) {
          MusicAppLibrary(:final library) ||
          FolderMusic(:final library) => library.tagsOf(location),
          _ => null,
        } ??
        sources.itemOf(location),
    openPaths: (paths, {required play}) => play
        ? playTracks(paths, asGiven: true)
        : addToPlaylist(paths, asGiven: true),
    localizations: () => localizations,
    ask: ({
      required title,
      required message,
      required value,
      allowEmpty = false,
    }) => askName(title, value, allowEmpty: allowEmpty),
    pickFile: pickBookmarkFile,
    saveFile: (name, text) => shareTextFile(bridge, name, text),
    showMessage: showMessage,
  );

  /// The playlists kept by name, in the tag cache's database.
  final SavedPlaylists savedPlaylists = Injector.instance<SavedPlaylists>();

  /// How often things were played, for the Media Library's statistics.
  final PlayStats playStats = Injector.instance<PlayStats>();

  /// How the Media Library was left.
  late final LibraryBrowserBloc libraryBrowser = LibraryBrowserBloc(
    LibraryBrowserApi(Injector.instance<KeyValueStore>()),
  );

  /// How the Media Library was left; null if it never was.
  LibraryViewSettings? get libraryViewSettings =>
      libraryBrowser.state.saved ? libraryBrowser.state.settings : null;

  /// Whether [libraryViewSettings] has been read.
  bool get libraryViewSettingsRead => libraryBrowser.state.read;

  /// Reads [libraryViewSettings], once.
  Future<void> readLibraryViewSettings() async {
    libraryBrowser.add(const LibraryBrowserStarted());
    await libraryBrowser.stream.firstWhere((state) => state.read);
    libraryPreferencesChanged.value++;
  }

  /// Changes when the library's settings are changed from the Preferences
  /// page or the library itself, for either to take them up.
  final ValueNotifier<int> libraryPreferencesChanged = ValueNotifier(0);

  /// Sets how the Media Library sorts and filters, from Preferences.
  void changeLibraryViewSettings(
    LibraryViewSettings Function(LibraryViewSettings settings) change,
  ) => saveLibraryViewSettings(
    change(libraryViewSettings ?? phoneLibrarySettings),
  );

  void saveLibraryViewSettings(LibraryViewSettings settings) {
    libraryBrowser.add(LibraryBrowserSettingsChanged(settings));
    libraryPreferencesChanged.value++;
  }

  /// The Media Sources' own page while it is up, and what it shows: unfolding
  /// or rotating to a wide screen trades it for the Preferences' page, unless
  /// something is being set up in it.
  Route<void>? sourcesRoute;
  SourcesStep sourcesStep = SourcesStep.list;

  /// Whether the kinds of source are showing in a bottom sheet over the wide
  /// Preferences page, for a fold to carry them to the page of their own.
  bool sourceSheetOpen = false;

  /// How many times the sheet has been asked for by a layout change, and how
  /// many of those it has shown: the difference is one it still owes.
  int addSourceRequests = 0;
  int addSourceShown = 0;

  /// Where the Preferences page is in its page tree, for a wide screen's
  /// sidebar layout; the narrow one's flat list knows no page but all of
  /// them. It starts on Audio, the first of the phone's pages.
  final PreferencesNavigation preferences = PreferencesNavigation(generalPage);

  /// The pages of the Preferences, each from the feature that owns it.
  late final PreferencesRegistry preferencePages =
      registerMobilePreferencePages(this);

  /// The saved playlists: saving, loading, renaming, importing.
  late final MobileSavedPlaylists saving = MobileSavedPlaylists(
    player: player,
    playlists: savedPlaylists,
    localizations: localizations,
    showMessage: showMessage,
    context: () => _context,
    supportFolder: () => supportFolder(),
    goHome: () => navigatorKey.currentState?.popUntil((route) => route.isFirst),
    showPlaylists: () => _push((_) => MobilePlaylistsPage(shell: this)),
  );

  /// Asks for a name, offering [value]; null when cancelled.
  Future<String?> askName(
    String title,
    String value, {
    bool allowEmpty = false,
  }) => saving.askName(title, value, allowEmpty: allowEmpty);

  /// What generates playlists from the libraries of this device and of the
  /// servers.
  late final PlaylistGeneration generation = PlaylistGeneration.forSources(
    sources,
    local: sources.local,
    others: () => [
      ?switch (music) {
        MusicAppLibrary(:final library) => library,
        FolderMusic(:final library) => library,
        _ => null,
      },
    ],
    playsOf: playStats.playsOf,
  );

  /// Saves a generated playlist under a name that is asked for.
  Future<void> _saveGenerated(List<String> paths) async {
    final name = await askName(
      localizations.mlPlaylistNamePrompt,
      localizations.mlPlaylistDefaultName,
    );
    if (name == null) return;
    await savedPlaylists.create(name, [
      for (final path in paths)
        if (sources.tagsOf(path) ?? sources.local.tagsOf(path) case final tags?)
          SavedPlaylistItem(path, title: tags.title, duration: tags.duration)
        else
          SavedPlaylistItem(path),
    ]);
  }

  /// Saves the playlist under a name that is asked for, in place of any
  /// saved under it before.
  @override
  Future<void> saveList() => saving.saveList();
  Future<void> addQueueTo(int id) => saving.addQueueTo(id);
  Future<void> copyPlaylist(String name, List<SavedPlaylistItem> items) =>
      saving.copy(name, items);

  /// Saves the playlist as [name].
  Future<void> savePlaylistAs(String name) => saving.saveAs(name);

  /// The saved playlists, to load one.
  @override
  Future<void> loadList() async => saving.showPlaylists();

  /// Puts [saved] in place of the playlist and goes back to the player.
  Future<void> loadPlaylist(SavedPlaylist saved) => saving.load(saved);

  Future<void> renamePlaylist(SavedPlaylist saved) => saving.rename(saved);

  /// Keeps the playlist file at [path], called [fileName], as a saved
  /// playlist and loads it (unless [load] is false).
  Future<bool> importPlaylist(
    String path,
    String fileName, {
    bool load = true,
  }) => saving.import(path, fileName, load: load);

  /// The app's own folder, where its files are.
  Future<String> Function() supportFolder = () async =>
      (await getApplicationSupportDirectory()).path;

  /// What the app asks of the phone's system.
  final DeviceBridge bridge;

  /// Frames of videos without a poster, read from the videos themselves and
  /// kept on disk, for the library when the user asked for video
  /// thumbnails.
  late final VideoThumbnails videoThumbnails = VideoThumbnails(
    folder: () async => "${await supportFolder()}/video_thumbnails",
    readFrame: bridge.videoFrame,
  );

  /// The music on the phone itself, and the access it needs.
  late final MobileDeviceMusic device = MobileDeviceMusic(
    bridge: bridge,
    player: player,
    sources: sources,
    music: _musicOverride,
    keepTags: player.keepSourceTags,
    accessNeeded: _accessNeeded,
  );

  /// The music on the phone itself: the Music library on iOS, folders on
  /// Android; null elsewhere.
  DeviceMusic? get music => device.music;

  /// The folders of videos the user picked.
  late final VideoFolders videoFolders = VideoFolders(
    bridge,
    store: sources.store,
  )..onAddFailed = () => showMessage(localizations.mobileFolderNotAdded);

  /// The address to play [location] from: a file of a Music library song, or
  /// what a remote source gives.
  Future<String> resolveLocation(String location) =>
      device.resolveLocation(location);

  /// The cover of the source track [location].
  Future<Uint8List?> artworkOf(String location) => device.artworkOf(location);

  void _accessNeeded() => _showBar(
    localizations.mobileNeedsAccess,
    action: PlatformSnackBarAction(
      label: localizations.mobileSettings,
      onPressed: () => unawaited(bridge.openSettings()),
    ),
  );

  /// Whether the message at the bottom is the one of [showProgress].
  bool _showingProgress = false;

  /// Shows [message] at the bottom until another message takes its place or
  /// it is called with null.
  void showProgress(String? message) {
    if (message != null) {
      _showBar(message, duration: const Duration(minutes: 5));
    } else if (_showingProgress) {
      messengerKey.currentState?.hideCurrentSnackBar();
    }
    _showingProgress = message != null;
  }

  /// Shows [message] at the bottom, in place of the one that is there. On a
  /// wide screen it floats, no wider than a dialog.
  void _showBar(
    String message, {
    SnackBarAction? action,
    Duration duration = const Duration(seconds: 4),
  }) {
    _showingProgress = false;
    final context = messengerKey.currentContext;
    final wide =
        context != null && MediaQuery.sizeOf(context).width > maxContentWidth;
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        platformSnackBar(
          message,
          actionLabel: action?.label,
          onAction: action?.onPressed,
          duration: duration,
          width: wide ? maxSnackBarWidth : null,
        ),
      );
  }

  /// The widest a message at the bottom gets.
  static const maxSnackBarWidth = 560.0;

  /// The tracks of a folder the user picks, to put on the playlist.
  Future<List<String>> pickFolderTracks() => picking.pickFolderTracks();

  /// Android: adds a folder to the Media Library, watched for changes, after
  /// asking what it holds. Whether one was added. iOS has no folders in its
  /// library.
  Future<bool> addMediaFolder() => picking.addMediaFolder();

  /// Opens the playlist's track menu, with the ratings the tracks have: a
  /// menu opened before they are known would tick "No rating".
  Future<void> _showTrackMenu() async {
    final playlist = player.playlist;
    await playbackSources
        .loadRatings([
          for (final index in playlist.selected)
            playlist.entries[index].location,
        ])
        .timeout(MobilePlaybackSources.ratingWait, onTimeout: () => const []);
    await showItems(menus.trackMenu());
  }

  /// The choices of a "Rate" menu for the items at [locations].
  List<NativeMenuItem> ratingItems(List<String> locations) =>
      playbackSources.ratingItems(locations);

  /// Rates [locations] with [stars], 0 for none, and says so when a server
  /// didn't take it.
  Future<void> rate(List<String> locations, int stars) =>
      playbackSources.rate(locations, stars);

  /// What the player asks of the sources: ratings, where an episode was left
  /// off, counting plays.
  late final MobilePlaybackSources playbackSources = MobilePlaybackSources(
    player: player,
    sources: sources,
    ratings: ratings,
    playStats: playStats,
    localizations: localizations,
    showMessage: showMessage,
    context: () => _context,
    resolveLocation: resolveLocation,
    artworkOf: artworkOf,
    isDeviceSong: (location) => device.song(location) != null,
    postponeSignIn: postponedSignIn.postpone,
  );

  /// The sign-in to a network share that came up in the background.
  late final PostponedSignIn postponedSignIn = PostponedSignIn(
    player: player,
    sources: sources,
    localizations: localizations,
    store: Injector.instance<KeyValueStore>(),
    notices: _notices,
    canAsk: () => playbackSources.canAsk,
    showMessage: showMessage,
    showProgress: showProgress,
  );

  /// Lets the player and playlist play what the sources hold: their
  /// addresses, covers and how far an episode was heard.
  void attachSources() => playbackSources.attach();

  /// The cover of what is at [location], for the library and the system's
  /// media controls: the poster when it has one, and for a video without
  /// one, a frame of the video itself when the library is set to show video
  /// thumbnails.
  Future<Uint8List?> readCover(String location) async {
    if (SourceLocation.isSource(location)) return artworkOf(location);
    final cover = await readArtwork(location) ?? await readCoverFile(location);
    if (cover != null) return cover;
    if (MediaFiles.isVideo(location) &&
        (libraryViewSettings?.videoThumbnails ?? false)) {
      return videoThumbnails.frameOf(location);
    }
    return null;
  }

  /// Which skins a backup takes along.
  late final BackupSettings backupSettings = BackupSettings(
    Injector.instance<KeyValueStore>(),
  );

  /// "Back up" and "Restore".
  late final BackupActions backup = mobileBackupActions(this);

  /// Asks which source to take each item from when several have it; null
  /// when the user cancelled.
  Future<List<String>?> _chooseSources(List<String> locations) {
    final context = navigatorKey.currentContext;
    if (context == null) return Future.value(locations);
    return sources
        .sourceChooser((request) => showSourceChoice(context, request))
        .resolve(locations);
  }

  /// Replaces the playlist with [locations], plays the one at [start] and
  /// goes back to the player.
  ///
  /// With [asGiven], each is played from where it says, without asking.
  Future<void> playTracks(
    List<String> locations, {
    int start = 0,
    bool asGiven = false,
  }) async {
    final chosen = asGiven ? locations : await _chooseSources(locations);
    if (chosen == null) return;
    if (chosen.length != locations.length) start = 0;
    locations = chosen;
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
    player.stop();
    player.playlist.clear();
    await player.playlist.add(locations);
    await player.playIndex(start);
  }

  Future<void> addToPlaylist(
    List<String> locations, {
    bool asGiven = false,
  }) async {
    final chosen = asGiven ? locations : await _chooseSources(locations);
    if (chosen == null) return;
    locations = chosen;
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
    skins.addedBundle.addListener(_showSkinBundle);
    _watchingSkinBundles = true;
    // The playlist names its streams before anything is restored or added.
    player.playlist.stationNames ??=
        _stationNames ??
        DirectoryStationNames(
          directory: RadioBrowserApi(),
          known: (url) => _radio?.knownStationFor(url),
        );
    // First: the playlist's source tracks need their sources.
    await sources.restore();
    _watchBackgroundRefresh();
    postponedSignIn.watchShares();
    // Looks at the sources as their settings say while the app is open; the
    // system does it when it isn't (see BackgroundRefresh).
    sources.startRefreshing();
    final restored = await persistence.restorePlaylist();
    restored.fold(
      onSuccess: (_) {},
      onError: (_, _) => Arcane.log(
        "Started without the saved playlist",
        level: Level.debug,
        module: "MobileShell",
        method: "restore",
      ),
    );
    // The tag cache, which keeps them, is open now.
    unawaited(ratings.load());
    unawaited(bookmarkActions.load());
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
    unawaited(videoFolders.load());
    player.playlist.addListener(_saveSoon);
    unawaited(postponedSignIn.restore());
  }

  bool _watchingSkinBundles = false;
  bool _skinBundleShown = false;

  /// Shows the picker of the skins in a bundle just added, over the page on
  /// top. One already up shows the new bundle by itself.
  Future<void> _showSkinBundle() async {
    if (_skinBundleShown) return;
    _skinBundleShown = true;
    final registry = await SkinRegistry.load(
      await SkinManager.skinsDirectory(),
    );
    final context = navigatorKey.currentContext;
    if (context != null && context.mounted) {
      await showPlatformDialog<void>(
        context: context,
        builder: (context) => PlatformDialog(
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480, maxHeight: 640),
            child: SkinBundlePicker(
              skins: skins,
              previewer: SkinPreviewer(registry, SkinManager.defaultFormats),
              titled: true,
              onDone: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      );
    }
    _skinBundleShown = false;
  }

  /// A phone can end the app at any moment, so the playlist is saved soon
  /// after it changes.
  void _saveSoon() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 1), () => unawaited(save()));
  }

  Future<void> save() async {
    _saveTimer?.cancel();
    final saved = await persistence.savePlaylist();
    saved.fold(
      onSuccess: (_) {},
      onError: (_, _) => Arcane.log(
        "Leaving the playlist for the next save",
        level: Level.debug,
        module: "MobileShell",
        method: "save",
      ),
    );
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    if (_watchingSkinBundles) skins.addedBundle.removeListener(_showSkinBundle);
    player.playlist.removeListener(_saveSoon);
    player.removeListener(notifyListeners);
    player.video?.removeListener(notifyListeners);
    player.removeListener(_revealOpenedVideo);
    _videoAwake.dispose();
    player.removeListener(playbackSources.loadPlayingRating);
    _castAwake?.dispose();
    chromecast?.removeListener(_sayCastFailure);
    if (chromecast != null) player.cast = null;
    chromecast?.dispose();
    postponedSignIn.dispose();
    bookmarkActions.dispose();
    music?.dispose();
    unawaited(_updatesChanged?.cancel());
    unawaited(_updates?.close());
    unawaited(_radio?.close());
    _albumArt?.dispose();
    libraryPreferencesChanged.dispose();
    preferences.dispose();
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

  /// Which windows are open, shaded and how big: the classic host's state.
  late final MobileWindowState windowState = MobileWindowState(
    player: player,
    skins: skins,
    store: Injector.instance<KeyValueStore>(),
    changed: notifyListeners,
  );

  /// The unscaled sizes of the windows whose places the screen sets.
  Size get playlistSize => windowState.playlistSize;
  set playlistSize(Size value) => windowState.playlistSize = value;
  Size get visSize => windowState.visSize;
  set visSize(Size value) => windowState.visSize = value;
  Size get albumArtSize => windowState.albumArtSize;
  set albumArtSize(Size value) => windowState.albumArtSize = value;
  Size get librarySize => windowState.librarySize;
  set librarySize(Size value) => windowState.librarySize = value;
  Size get videoWindowSize => windowState.videoSize;
  set videoWindowSize(Size value) => windowState.videoSize = value;

  /// Where the player's windows are.
  final WindowStack windows = WindowStack();

  /// A window to scroll into view.
  final ValueNotifier<SkinWindow?> revealRequest = ValueNotifier(null);

  /// The playing item's cover, for the Album Art window.
  NowPlayingArt get albumArt =>
      _albumArt ??= NowPlayingArt(player, read: readCover);
  NowPlayingArt? _albumArt;

  /// Whether the Media Library's window is open.
  bool get libraryOpen => windowState.libraryOpen;

  void setLibraryOpen(bool value) => windowState.setLibraryOpen(value);

  /// Loads which of the app's own windows were open, and where they all were.
  Future<void> loadWindows() async {
    await windowState.load();
    await windows.load();
  }

  /// The visualization presets, and when they run.
  late final VisHost vis = VisHost(
    PlayerVisSource(player),
    store: Injector.instance<KeyValueStore>(),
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

  /// Whether the visualizer's window was opened. Only the user opens it.
  bool get visOpen => windowState.visOpen;

  void setVisOpen(bool value) => windowState.setVisOpen(value);

  Future<void> loadVisOpen() => windowState.loadVisOpen();

  /// Whether [window] is in windowshade mode.
  bool isShaded(SkinWindow window) => windowState.isShaded(window);

  /// The shape the skin cuts [window] to (`region.txt`), in skin pixels, or
  /// null when it is a plain rectangle.
  Path? windowShape(SkinWindow window) => windowState.windowShape(window);

  /// Shades or unshades [window].
  void toggleShade(SkinWindow window) => windowState.toggleShade(window);

  @override
  Size baseSize(SkinWindow window) => windowState.baseSize(window);

  @override
  Size fullSize(SkinWindow window) => windowState.fullSize(window);

  /// The windows are as big as the screen makes them.
  @override
  void resize(SkinWindow window, Size size) {}

  @override
  void setOpen(SkinWindow window, bool open) =>
      windowState.setOpen(window, open);

  @override
  bool isWindowVisible(SkinWindow window) =>
      windowState.isWindowVisible(window);

  @override
  void toggle(SkinWindow window) => windowState.toggle(window);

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
      unawaited(sheets.showEqPresets());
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
        faces: isMain
            ? {
                localizations.buyMeACoffee: (pick) =>
                    BuyMeACoffeeButton(height: 40, onPressed: pick),
              }
            : const {},
      ),
    );
  }

  /// The audio and subtitle tracks of the playing video.
  void showVideoTracks() => unawaited(
    showItems(
      AmpedMenus.videoTracks(
        player,
        localizations,
        onFullscreen: showFullscreenVideo,
      ),
    ),
  );

  /// The subtitle choices of the playing video, for the full-screen
  /// controls' subtitles button.
  void showVideoSubtitles() => unawaited(
    showItems(AmpedMenus.videoSubtitles(player, localizations)),
  );

  /// Fills the screen with the playing video.
  void showFullscreenVideo() {
    if (!player.videoPlaying) return;
    unawaited(pushPage((_) => MobileFullscreenVideo(shell: this)));
  }

  Future<void> showItems(
    List<NativeMenuItem> items, {
    Map<String, IconData> icons = const {},
    Set<String> pages = const {},
    Map<NativeMenuItem, TouchMenuDetail> details = const {},
    Map<NativeMenuItem, Widget> previews = const {},
    Map<String, TouchMenuFace> faces = const {},
    List<TouchMenuSection> sections = const [],
    Set<String>? folded,
    VoidCallback? onFold,
    Listenable? changes,
    TouchMenuContent Function()? latest,
    ({Color background, Color text})? colors,
    String? title,
    Widget? header,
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
      faces: faces,
      sections: sections,
      folded: folded,
      onFold: onFold,
      changes: changes,
      latest: latest,
      colors: colors,
      title: title,
      header: header,
    );
  }

  /// Shows the system's list of AirPlay speakers, or says that it can't: the
  /// menu is gone by then, and nothing else would tell.
  Future<void> showAirPlay() async {
    if (!await bridge.showRoutePicker()) {
      showMessage(localizations.mobileAirPlayUnavailable);
    }
  }

  /// The menus' items: what [menu] holds on a phone.
  late final MobileMenus menus = MobileMenus(
    player: player,
    localizations: localizations,
    windowState: windowState,
    airPlay: airPlay,
    offersCast: () => _offersCast,
    showCast: () => unawaited(showCast()),
    showAirPlay: () => unawaited(showAirPlay()),
    picking: picking,
    saving: saving,
    bookmarkActions: bookmarkActions,
    editBookmarks: () => showBookmarks(bookmarks, showLibrary),
    ratingItems: ratingItems,
    radioItems: (entries) =>
        radioFavoriteMenuItems(radio, localizations.localeName, entries),
    generateItems: (entries) => playlistGenerateMenuItems(
      generation,
      localizations,
      player.playlist,
      entries,
      open: (paths, {required play}) =>
          play ? playTracks(paths) : addToPlaylist(paths),
      save: _saveGenerated,
    ),
    showMessage: showMessage,
    showSkins: showSkins,
    showPreferences: showPreferences,
    showAbout: showAbout,
    showFileInfo: showSelectedFileInfo,
    showItemInfo: showItemInfo,
    replayGuide: replayGuide,
    offersCoffee: () => offersCoffee,
    showCoffee: () => unawaited(
      launchUrl(buyMeACoffeeUrl, mode: LaunchMode.externalApplication),
    ),
  );

  /// What [menu] holds on a phone.
  List<NativeMenuItem> menuItems(ClassicMenu menu) => menus.items(menu);

  /// The pages and sheets about the playing music.
  late final MobileSheets sheets = MobileSheets(
    sources: sources,
    player: player,
    localizations: localizations,
    navigator: () => navigatorKey.currentState,
    showItems:
        (
          items, {
          previews = const {},
          sections = const [],
          icons = const {},
        }) => showItems(
          items,
          previews: previews,
          sections: sections,
          icons: icons,
        ),
    showMessage: showMessage,
    readCover: readCover,
    filePage: (path, position, total) => MobileFileInfoPage(
      shell: this,
      path: path,
      position: position,
      total: total,
    ),
  );

  /// What is known of the items at [locations]: where they come from, and
  /// their tags.
  Future<void> showItemInfo(List<String> locations) =>
      sheets.showItemInfo(locations);

  /// What is known of a whole podcast, audiobook or TV show.
  Future<void> showCollectionInfo(SourceCollection collection) =>
      sheets.showCollectionInfo(collection);

  /// File info of the picked tracks, or of the current one with none picked.
  Future<void> showSelectedFileInfo() => sheets.showSelectedFileInfo();

  /// The main menu, as the main window's button opens it.
  void showMainMenu() => showMenu(ClassicMenu.main, null);

  /// The main menu's icons, by label.
  Map<String, IconData> get menuIcons => menus.mainIcons;

  /// The sort list's icons, by label.
  Map<String, IconData> get sortIcons => menus.sortIcons;

  /// How the app moves to its preferences and its about page.
  late final AppNavigator navigator = MobileNavigator(
    navigator: () => navigatorKey.currentState,
    pages: {
      AppDestination.preferences: (_) => MobilePreferencesPage(shell: this),
      AppDestination.about: (_) => MobileAboutPage(shell: this),
      AppDestination.skins: (_) => MobileSkinsPage(shell: this),
      // With no source yet there is nothing to manage: it opens on adding one.
      AppDestination.mediaSources: (_) =>
          MobileSourcesPage(shell: this, adding: !hasSources),
    },
  );

  /// Whether any source is set up: a server, a folder, or the device's own
  /// music library.
  bool get hasSources =>
      switch (music) {
        final FolderMusic folders => folders.folders.isNotEmpty,
        null => sources.remotes.isNotEmpty,
        _ => true,
      } ||
      sources.remotes.isNotEmpty;

  /// Opens the Media Sources: on a screen as wide as [context]'s is wide
  /// enough for the Preferences' sidebar layout, their page of the
  /// Preferences; on a narrow one a page of its own. With none yet it goes on
  /// to adding.
  void showMediaSources(BuildContext context) {
    if (!_isWide(context)) return navigator.open(AppDestination.mediaSources);
    preferences.select(mediaSourcesPreferences);
    if (!hasSources) addSourceRequests++;
    showPreferences();
  }

  /// Opens the choice of what to add: the sheet over the Media Sources page
  /// of the Preferences on a wide screen, a page of its own on a narrow one.
  void showAddSource(BuildContext context) {
    if (!_isWide(context)) {
      return _push((_) => MobileSourcesPage(shell: this, adding: true));
    }
    preferences.select(mediaSourcesPreferences);
    addSourceRequests++;
    showPreferences();
  }

  static bool _isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= MobilePreferencesPage.wideWidth;

  /// Opens the downloads: what is saved for offline listening.
  void showDownloads() => _push(
    (context) => PlatformScaffold(
      appBar: PlatformAppBar(title: Text(localizations.downloadsTitle)),
      body: DownloadsPage(
        downloads: downloads!,
        showHeader: false,
        artwork: sources.artwork,
        listened: (location) => sources.tagsOf(location)?.progress,
      ),
    ),
  );

  void showSkins() => navigator.open(AppDestination.skins);

  /// Opens a page that has more to say than a destination does (the server
  /// to edit, the visualizer to set up), and completes when it is closed.
  Future<void> pushPage(WidgetBuilder page) async {
    await navigatorKey.currentState?.push(
      MaterialPageRoute<void>(builder: page),
    );
  }

  /// The context for a dialog or sheet over the page that is on top, [fallback]
  /// when there is none.
  BuildContext dialogContext(BuildContext fallback) =>
      navigatorKey.currentContext ?? fallback;

  void showPreferences() => navigator.open(AppDestination.preferences);

  void _push(WidgetBuilder page) => unawaited(pushPage(page));

  // --- Files -------------------------------------------------------------

  /// Picks files and folders, and URLs to type in.
  late final MobileFilePicker picking = MobileFilePicker(
    player: player,
    bridge: bridge,
    localizations: localizations,
    music: () => music,
    supportFolder: () => supportFolder(),
    showMessage: showMessage,
    accessNeeded: _accessNeeded,
    context: () => _context,
    play: playTracks,
  );

  /// Eject: the picked tracks replace the playlist and play.
  @override
  Future<void> openFiles() => picking.openFiles();

  @override
  Future<void> addFiles() => picking.addFiles();

  @override
  Future<void> addUrl() => picking.addUrl();

  @override
  Future<void> openUrl() => picking.openUrl();

  @override
  Future<void> openFolder() => picking.openFolder();

  @override
  Future<void> addFolder() => picking.addFolder();

  // --- The rest of the host ----------------------------------------------

  /// The system minimizes and ends apps; the windows have no buttons for it.
  @override
  void minimize() {}

  @override
  Future<void> quit() async {}

  @override
  void closeMainWindow() {}

  final _visClicks = ClassicVisClicks();

  /// A tap on the classic visualization: the next mode. A double tap undoes
  /// that and fills the screen with the visualizer instead.
  @override
  void clickClassicVis() {
    final restore = _visClicks.click(player.classicVis.mode);
    if (restore == null) {
      player.cycleClassicVis();
      return;
    }
    player.setClassicVis(player.classicVis.copyWith(mode: restore));
    visualizer.showFullscreen();
  }

  @override
  void showFileInfo() {
    final entry = player.playlist.currentEntry;
    if (entry != null) unawaited(sheets.showFileInfoOf([entry]));
  }

  @override
  void showAbout() => navigator.open(AppDestination.about);
}

/// Asks for a name, offering [value] picked out so typing replaces it.
