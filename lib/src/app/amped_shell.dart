import "dart:async";
import "dart:io";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_backup/amped_backup.dart";
import "package:amped_classic_skin/amped_classic_skin.dart"
    show PlaylistNavigator, embedWindowInsets;
import "package:amped_core/amped_core.dart";
import "package:amped_disc/amped_disc.dart";
import "package:amped_downloads/amped_downloads.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_radio/amped_radio.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:amped_tags/amped_tags.dart" show MusicBrainzGate;
import "package:amped_updates/amped_updates.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:amped_vis/amped_vis.dart";
import "package:amped_vis_studio/amped_vis_studio.dart" show StudioController;
import "package:amped_visualization/amped_visualization.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart" show Locale;
import "package:path_provider/path_provider.dart";
import "package:window_dock/window_dock.dart";

import "../common/amped_dialog.dart";
import "../dialogs/startup_recovery_page.dart";
import "../features/preferences/preferences_navigation.dart";
import "../features/preferences/preferences_registry.dart";
import "../main_window/presets_window.dart";
import "../platform/single_instance.dart";
import "../player/album_art.dart";
import "../player/online_art.dart";
import "../player/player_state.dart";
import "../player/player_tag_cache.dart";
import "amped_menus.dart";
import "backup_actions.dart";
import "backup_parts.dart";
import "bookmark_actions.dart";
import "bookmark_menu.dart";
import "cast_playback.dart";
import "cover_art.dart";
import "desktop_navigator.dart";
import "desktop_services.dart";
import "dialog_manager.dart";
import "dialog_registry.dart";
import "dialog_requests.dart";
import "dialog_specs.dart";
import "dialog_windows.dart";
import "directory_station_names.dart";
import "disc_menus.dart";
import "file_actions.dart";
import "library_actions.dart";
import "modern_host.dart";
import "modern_layouts.dart";
import "modern_scripts.dart";
import "modern_video.dart";
import "now_playing.dart";
import "playlist_generate_items.dart";
import "playlist_persistence.dart";
import "playlist_recovery.dart";
import "preferences_pages.dart";
import "quit_sequence.dart";
import "radio_favorite_items.dart";
import "shell_classic_host.dart";
import "shell_library_menu_actions.dart";
import "shell_menu_bar.dart";
import "shell_notifications_host.dart";
import "shell_skins_host.dart";
import "shell_tray_host.dart";
import "skin_installer.dart";
import "skin_studio.dart";
import "skinned_windows.dart";
import "song_title_notices.dart";
import "startup_guard.dart";
import "startup_recovery.dart";
import "store_copy.dart";
import "tag_actions.dart";
import "tray_popup.dart";
import "video_window.dart";
import "vis_controller.dart";
import "vis_studio.dart";
import "window_geometry.dart";
import "window_hosts.dart";
import "window_openness.dart";
import "window_platform.dart";
import "window_state.dart";
import "window_sync.dart";

/// The platform channel to the native menu bar (macOS app menu).
const MethodChannel ampedChannel = MethodChannel("amped");

/// Owns every Amped window: creates them through Flutter's windowing API,
/// docks them with a [DockManager], and persists their geometry.
///
/// The skinned windows are created lazily the first time they open and are
/// hidden (not destroyed) when closed, so they reopen at their last rect.
class AmpedShell extends ChangeNotifier
    implements ClassicShell, ModernShell, MenuBarShell, TrayShell {
  AmpedShell._({
    required this.player,
    required this.skins,
    required this.skinPreviewer,
    required this.localizations,
    required Map<SkinWindow, Offset> savedPositions,
    required Map<SkinWindow, Size> savedSizes,
    this._launch,
    this._instance,
    this._thingerOpen,
    this._cast,
    this._stationNames,
    this._albumArtLockAspect = true,
    this._platform = const WindowPlatform(),
    this.storeCopy = false,
    double? mainScale,
  }) {
    windowState = WindowState(
      dock: dock,
      store: Injector.instance<KeyValueStore>(),
      skin: () => skins.current,
      isShaded: isShaded,
      ownNotifier: () => _ownNotifier,
      ownNotifierOrigin: (size) => geometry.ownNotifierOrigin(size),
      changed: notifyListeners,
      savedPositions: savedPositions,
      sizes: savedSizes,
      scale: player.uiScale,
      mainScale: mainScale ?? player.uiScale,
      workAreas: _platform.workAreas,
    );
  }

  /// Whether this copy is from the Mac App Store or the Microsoft Store,
  /// which updates it and has been paid: no updater and no Buy Me a Coffee.
  final bool storeCopy;

  @override
  bool get offersCoffee => !storeCopy;

  /// How the native windows and screens are reached.
  final WindowPlatform _platform;

  /// How the native windows and screens are reached.
  @override
  WindowPlatform get platform => _platform;

  /// The windows' sizes, scales and where they were left.
  @override
  late final WindowState windowState;

  /// Where the windows sit and what shape they have.
  late final WindowGeometry geometry = WindowGeometry(
    dock: dock,
    windowState: windowState,
    skin: () => skin,
    scripts: () => _scripts,
    position: () => notifications.state.position,
    ownNotifier: () => _ownNotifier,
    changed: notifyListeners,
    workAreas: _platform.workAreas,
  );

  /// How much of the skin's notifier is on the screen, 1 to 0.
  double get notifierFade => geometry.notifierFade;

  /// Loads the persisted window state and creates the main window.
  ///
  /// On Windows and Linux, [launch] is what the command line asks to open,
  /// and [instance] receives what later launches ask for.
  static Future<AmpedShell> load({
    required PlayerState player,
    required SkinManager skins,
    required AppLocalizations localizations,
    LaunchRequest? launch,
    SingleInstance? instance,
    WindowPlatform platform = const WindowPlatform(),
    VideoCastController? cast,
    StationNames? stationNames,
    bool? storeCopy,
  }) async {
    final KeyValueStore store = Injector.instance<KeyValueStore>();
    final saved = await WindowState.loadSaved(store);
    final skinRegistry = await SkinRegistry.load(
      await SkinManager.skinsDirectory(),
    );
    final shell = AmpedShell._(
      player: player,
      skins: skins,
      skinPreviewer: SkinPreviewer(skinRegistry, SkinManager.defaultFormats),
      localizations: localizations,
      savedPositions: saved.positions,
      savedSizes: saved.sizes,
      launch: launch,
      instance: instance,
      thingerOpen: store.getBool(WindowOpenness.thingerOpenKey),
      cast: cast,
      stationNames: stationNames,
      albumArtLockAspect: store.getBool(_albumArtLockAspectKey) ?? true,
      mainScale: saved.mainScale,
      platform: platform,
      storeCopy: storeCopy ?? isStoreCopy(),
    );
    await shell.sources.restore();
    shell.libraryBrowser = LibraryBrowserBloc(
      LibraryBrowserApi(Injector.instance<KeyValueStore>()),
      initial: LibraryBrowserState(
        settings: LibraryViewSettings.load(Injector.instance<KeyValueStore>()),
        read: true,
      ),
    );
    shell.systemTray = SystemTrayBloc(
      SystemTrayApi(Injector.instance<KeyValueStore>()),
      initial: SystemTrayState(
        mode: TrayMode.load(Injector.instance<KeyValueStore>()),
        miniPlayer: TrayMiniPlayerPrefs.load(
          Injector.instance<KeyValueStore>(),
        ),
      ),
    );
    shell.dialogManager.restore();
    shell._init();
    return shell;
  }

  @override
  final PlayerState player;
  @override
  final SkinManager skins;

  /// Renders skin preview images for skin pickers.
  final SkinPreviewer skinPreviewer;

  /// The skin on show: what each window looks like.
  @override
  Skin get skin => skins.current;
  @override
  final AppLocalizations localizations;

  @override
  late final DockManager<SkinWindow> dock =
      DockManager(
          primary: SkinWindow.main,
          workAreas: _platform.workAreas,
        )
        ..addListener(_scheduleSave)
        ..addListener(_announceMoves);

  final Map<SkinWindow, Offset> _announcedAt = {};
  final Map<SkinWindow, Timer> _moveEnds = {};

  /// Tells a modern skin's layouts their window moved (`Layout.onMove`), and
  /// a moment after it stopped, that the move ended (`onEndMove`).
  void _announceMoves() {
    final scripts = _scripts;
    if (scripts == null) return;
    for (final window in dock.windows) {
      final at = dock.rectOf(window)?.topLeft;
      final last = _announcedAt[window];
      _announcedAt[window] = at ?? Offset.zero;
      if (at == null || last == null || last == at) continue;
      final layout = skin.modern?.layout(window);
      if (layout == null) continue;
      scripts.layoutMoved(layout, ended: false);
      _moveEnds[window]?.cancel();
      _moveEnds[window] = Timer(const Duration(milliseconds: 250), () {
        _moveEnds.remove(window);
        _scripts?.layoutMoved(layout, ended: true);
      });
    }
  }

  /// The command line's request, until it has been opened.
  LaunchRequest? _launch;

  /// Hands over what later launches ask to open.
  final SingleInstance? _instance;

  /// Text temporarily shown in the main window's song title while a control
  /// is held (volume, seek, EQ band, clutterbar help), like `draw_songname`
  /// with a transient string.
  @override
  final ValueNotifier<String?> songTitleOverride = ValueNotifier(null);

  /// Whether the Thinger was left open, or null to follow the skin's
  /// `default_visible`.
  final bool? _thingerOpen;

  /// The cast controller to use, or null to make one on first use.
  final VideoCastController? _cast;

  /// How the playlist names its streams, or null to resolve them over the
  /// Radio Browser directory.
  final StationNames? _stationNames;

  /// What modern skins' controls act on.
  @override
  late final ShellWasabiHost wasabiHost = ShellWasabiHost(this);

  /// What the skin pages of Preferences ask of the shell.
  @override
  int get skinAccent =>
      DialogWindowContent.skinThemeOf(this).colorScheme.primary.toARGB32();

  late final ShellSkinsHost skinsHost = ShellSkinsHost(this);
  late final ShellLibraryMenuActions libraryMenus = ShellLibraryMenuActions(
    this,
  );

  /// How the modern skins' windows follow their layouts.
  @override
  late final ModernLayouts modernLayouts = ModernLayouts(
    player: player,
    windowState: windowState,
    dock: dock,
    geometry: geometry,
    skinnedWindows: skinnedWindows,
    workAreas: _platform.workAreas,
    skin: () => skin,
    scripts: () => _scripts,
    fitToAlbumArt: _fitToAlbumArt,
    fitToVideo: _fitToModernVideo,
    isShaded: isShaded,
    toggleShade: _toggleShade,
    scriptsChanged: _onScriptsChanged,
    playerChanged: _onPlayerChanged,
    scheduleSave: _scheduleSave,
    changed: notifyListeners,
  );

  /// Brings the windows up to date with the player and the skin.
  late final WindowSync windowSync = WindowSync(
    player: player,
    windowState: windowState,
    dock: dock,
    skinnedWindows: skinnedWindows,
    geometry: geometry,
    dialogs: dialogManager,
    openness: windowOpenness,
    videoWindow: videoWindow,
    modernScripts: modernScripts,
    skin: () => skin,
    trayHidden: () => tray.hidden,
    ownNotifier: () => _ownNotifier,
    skipTaskbar: () => _skipTaskbar,
    nativeOf: _platform.nativeOf,
  );

  /// Which of the player's windows are open, and how each is opened.
  @override
  late final WindowOpenness windowOpenness = WindowOpenness(
    store: Injector.instance<KeyValueStore>(),
    player: player,
    modernVideo: modernVideo,
    visualization: visualization,
    notifications: notifications,
    skin: () => skin,
    scripts: () => _scripts,
    playerChanged: _onPlayerChanged,
    menusChanged: () {
      tray.refresh();
      unawaited(menuBar.sync());
    },
    thingerOpen: _thingerOpen,
  );

  /// Starts and stops the active modern skin's scripts.
  late final ModernScripts modernScripts = ModernScripts(
    skins: skins,
    player: player,
    vis: vis,
    host: wasabiHost,
    modernVideo: modernVideo,
    visualization: visualization,
    geometry: geometry,
    scriptsChanged: _onScriptsChanged,
    followSkinEq: _followSkinEq,
    playerChanged: _onPlayerChanged,
    changed: notifyListeners,
    stopped: () => windowOpenness.notifierShown = false,
  );

  /// The active modern skin's running scripts.
  WasabiScriptRuntime? get _scripts => modernScripts.runtime;

  @override
  WasabiScriptRuntime? get wasabiScripts => _scripts;

  /// The OS media session (Now Playing, media keys).
  @override
  late final NowPlaying nowPlaying;

  /// How the user wants the system tray.
  late SystemTrayBloc systemTray;

  /// The tray icon, its menu, and the windows hidden to it.
  @override
  late final TrayController tray = _createTray();

  TrayController _createTray() {
    final controller = TrayController(
      bloc: systemTray,
      host: ShellTrayHost(this, onChanged: _onPlayerChanged),
      channel: ampedChannel,
    );
    controller.addListener(notifyListeners);
    return controller;
  }

  /// How the app uses the system tray, from Preferences > System Tray.
  TrayMode get trayMode => tray.mode;

  /// The playlist editor's keyboard navigation, while it is showing.
  @override
  PlaylistNavigator? playlistNavigator;

  /// The visualization plug-in host.
  /// The classic skin windows' view of the shell.
  @override
  late final ShellClassicHost classic = ShellClassicHost(this);

  /// The tracks added to the Media Library.
  @override
  final MediaLibrary library = Injector.instance<MediaLibrary>();

  /// The video files added to the Media Library, in its "Videos" section.
  final MediaLibrary videoLibrary = Injector.instance<MediaLibrary>(
    instanceName: DesktopServices.videosName,
  );

  /// The folders Preferences > Media Library keeps the library up to date
  /// with.
  final WatchFolders watchFolders = Injector.instance<WatchFolders>();

  /// The playlists kept in the Media Library.
  @override
  final SavedPlaylists savedPlaylists = Injector.instance<SavedPlaylists>();

  /// The visualization's window and the slots of modern skins that run it.
  @override
  late final VisController visualization = VisController(
    vis: vis,
    dialogs: dialogManager,
    dock: dock,
    scripts: () => _scripts,
    slotsOnly: () => windowOpenness.visInSlotsOnly,
    playerChanged: _onPlayerChanged,
    detached: () => _scripts?.configAttribute(_skinVisDetachOption) == "1",
    reattach: () => _scripts?.setConfigAttribute(_skinVisDetachOption, "0"),
    idleVideoSlot: () => modernVideo.inSlot && !player.videoPlaying,
    showOverVideo: () =>
        _scripts?.cancelsComponent(wasabiVisGuid, goingVisible: true),
    nativeOf: _platform.nativeOf,
  );

  /// Where the video is shown when a modern skin takes it from its window.
  @override
  late final ModernVideo modernVideo = ModernVideo(
    player: player,
    scripts: () => _scripts,
    changed: _onPlayerChanged,
    slotShown: () => visualization.takeVideoSlot(),
  );

  /// Plays the video on a Chromecast.
  @override
  late final VideoCastController chromecast =
      _cast ??
      VideoCastController(
        onStarted: player.castStarted,
        onEnded: player.castEnded,
        onFinished: player.castFinished,
      );

  /// Hands what is playing to a cast device.
  @override
  late final CastPlayback casting = CastPlayback(
    player: player,
    chromecast: chromecast,
    readCover: covers.readCoverBytes,
  );

  /// The native menu bar's two-way link with the shell.
  late final ShellMenuBar menuBar = ShellMenuBar(this);

  /// What the Media Library asks of the app.
  @override
  late final LibraryActions libraryActions = LibraryActions(
    player: player,
    localizations: localizations,
    files: files,
    requests: requests,
    library: library,
    videoLibrary: videoLibrary,
    savedPlaylists: savedPlaylists,
    watchFolders: watchFolders,
  );

  /// How often things were played, for the Media Library's statistics.
  final PlayStats playStats = Injector.instance<PlayStats>();

  /// The star ratings: those of a server that keeps them are on it, the
  /// rest beside the tags.
  @override
  final Ratings ratings = Injector.instance<Ratings>();

  /// What the user keeps to get back to.
  final Bookmarks bookmarks = Injector.instance<Bookmarks>();

  /// Bookmarking what is picked or playing, and opening bookmarks.
  @override
  late final BookmarkActions bookmarkActions = BookmarkActions(
    bookmarks: bookmarks,
    sources: sources,
    player: player,
    tagsOf: (location) =>
        library.tagsOf(location) ??
        videoLibrary.tagsOf(location) ??
        sources.itemOf(location),
    openPaths: files.openPaths,
    localizations: () => localizations,
    ask:
        ({
          required title,
          required message,
          required value,
          allowEmpty = false,
        }) => files.promptText(
          title: title,
          message: message,
          value: value,
          confirmLabel: localizations.save,
          allowEmpty: allowEmpty,
        ),
    pickFile: files.pickBookmarkFile,
    saveFile: files.saveBookmarkFile,
    showMessage: titleNotices.show,
  );

  /// The remote sources (Navidrome...) in the Media Library's tree.
  @override
  final LibrarySourceManager sources =
      Injector.instance<LibrarySourceManager>();

  /// The offline copies of remote items.
  final DownloadManager downloads = Injector.instance<DownloadManager>();

  /// How the Media Library was left (source, picks, sorting, column order),
  /// which a window opened later starts from.
  late LibraryBrowserBloc libraryBrowser;

  LibraryViewSettings get libraryViewSettings => libraryBrowser.state.settings;

  /// Changes when Preferences change how the Media Library sorts and
  /// filters, for the library to take them up.
  final ValueNotifier<int> libraryPreferencesChanged = ValueNotifier(0);

  /// Sets how the Media Library sorts and filters, from Preferences.
  void changeLibraryViewSettings(
    LibraryViewSettings Function(LibraryViewSettings settings) change,
  ) {
    libraryBrowser.add(
      LibraryBrowserPreferencesChanged(change(libraryViewSettings)),
    );
    libraryPreferencesChanged.value++;
  }

  /// Remembers [settings] now and in the preferences.
  void saveLibraryViewSettings(LibraryViewSettings settings) =>
      libraryBrowser.add(LibraryBrowserSettingsChanged(settings));

  /// How many new episodes a notification lists before "and N more".
  static const _episodesListed = 3;

  /// Notifies that a refresh found new [episodes] of the podcast source
  /// [source].
  Future<void> _announceEpisodes(
    String source,
    List<TrackTags> episodes,
  ) async {
    final dropped = !notifications.enabled
        ? "notifications are off, or the skin's notifier is set to never show"
        : !notifications.state.newEpisodeNotificationsEnabled
        ? "new episode notifications are off in Preferences"
        : null;
    Arcane.log(
      dropped == null
          ? "Announcing new episodes"
          : "New episodes found, but no notification: $dropped",
      metadata: {"source": source, "episodes": episodes.length},
      level: dropped == null ? Level.info : Level.warning,
      module: "AmpedShell",
    );
    final text = localizations;
    final lines = [
      for (final episode in episodes.take(_episodesListed))
        text.newEpisodeLine(
          episode.album ?? source,
          episode.title ?? episode.path,
        ),
      if (episodes.length > _episodesListed)
        text.newEpisodeMore(episodes.length - _episodesListed),
    ];
    // One episode brings its cover along.
    final cover = episodes.length == 1
        ? await sources.artwork(episodes.single.path)
        : null;
    notifications.add(
      NotificationsAnnounced(
        title: text.newEpisodeTitle(episodes.length),
        body: lines.join("\n"),
        artwork: cover,
        episodes: [for (final episode in episodes) episode.path],
      ),
    );
  }

  @override
  late final VisHost vis = Injector.instance<VisHost>()
    ..addListener(() => visualization.changed());

  /// The playing item's cover, for the Album Art window and modern skins'
  /// `<AlbumArt>` objects.
  @override
  late final NowPlayingArt albumArt = NowPlayingArt(
    player,
    read: covers.readCoverBytes,
  );

  /// Saving tags and artwork for the metadata dialogs.
  late final TagActions tags = TagActions(
    player: player,
    localizations: localizations,
    files: files,
    library: library,
    fileInfoWindow: () => dialogManager.windows[AmpedDialog.fileInfo],
  );

  /// Where covers are read from and kept.
  @override
  late final CoverArt covers = CoverArt(
    player: player,
    channel: ampedChannel,
    refreshArt: () => albumArt.refresh(),
    saveTags: tags.saveFileTags,
  );

  /// The cover from iTunes, for a skin notifier's "Internet" cover.
  @override
  late final OnlineArt onlineArt = OnlineArt(player);

  /// Whether the Album Art window keeps the cover's shape
  /// (gen_classicart `wnd_lock_aspect`, on by default).
  @override
  bool get albumArtLockAspect => _albumArtLockAspect;
  bool _albumArtLockAspect;

  static const String _albumArtLockAspectKey = "amped.albumart_lock_aspect";

  @override
  void toggleAlbumArtLockAspect() {
    _albumArtLockAspect = !_albumArtLockAspect;
    unawaited(
      Injector.instance<KeyValueStore>().setBool(
        _albumArtLockAspectKey,
        _albumArtLockAspect,
      ),
    );
    notifyListeners();
  }

  /// Whether the skin-independent notification stands in for the notifier:
  /// the skin has no notifier container of its own.
  bool get _ownNotifier => skin.ownsNotifier;

  /// The popup, system notification or skin notifier for a new track.
  @override
  late final NotificationsBloc notifications = NotificationsBloc(
    host: ShellNotificationsHost(
      player: player,
      scripts: () => _scripts,
      ownsNotifier: () => _ownNotifier,
      readCover: covers.readCoverBytes,
      sourceTags: (location) => sources.tagsOf(location),
    ),
    api: SystemNotificationsApi(ampedChannel),
    store: Injector.instance<KeyValueStore>(),
  );

  StreamSubscription<NotificationsState>? _notificationChanges;

  /// Where the Preferences dialog is in its page tree.
  final PreferencesNavigation preferences = PreferencesNavigation();

  /// The pages of the Preferences dialog, each from the feature that owns it.
  late final PreferencesRegistry preferencePages = registerPreferencePages(
    this,
  );

  /// Putting skins in.
  late final SkinInstaller skinInstaller = SkinInstaller(
    skins: skins,
    localizations: localizations,
    files: () => files,
    songTitle: songTitleOverride,
  );

  /// The playlist and Media Library kept between runs.
  final PlaylistPersistence persistence =
      Injector.instance<PlaylistPersistence>();

  /// The copy of the playlist changes that are not saved yet.
  final PlaylistRecovery playlistRecovery =
      Injector.instance<PlaylistRecovery>();

  /// Opening, adding and saving files, and the prompts and drops around it.
  @override
  late final FileActions files = FileActions(
    player: player,
    store: Injector.instance<KeyValueStore>(),
    localizations: localizations,
    channel: ampedChannel,
    owner: () => windowState.controllers[SkinWindow.main],
    installSkin: (path) => skinInstaller.install(path),
    restoreBackup: (path) => backup.restore(path),
    addPreset: addVisPreset,
    appLink: openAppLink,
    discTracks: openedDiscTracks,
    openProject: (path) => skinStudio.openProject(path),
  );

  /// The dialogs the app can open.
  late final DialogRegistry dialogRegistry = _registeredDialogs();

  static DialogRegistry _registeredDialogs() {
    final registry = DialogRegistry();
    registerAmpedDialogs(registry);
    return registry;
  }

  /// The dialog windows.
  @override
  late final DialogManager dialogManager = DialogManager(
    player: player,
    store: Injector.instance<KeyValueStore>(),
    localizations: localizations,
    registry: dialogRegistry,
    files: files,
    dock: dock,
    offersCoffee: offersCoffee,
    changed: notifyListeners,
    closedByUser: _onDialogClosed,
    removed: _onDialogRemoved,
    mayClose: mayCloseDialog,
    skinDropped: (path) => unawaited(skinStudio.dropped(path)),
    studioDropped: (path) => visStudio.dropped(path),
    nativeOf: _platform.nativeOf,
    createWindow: _platform.createWindow,
    workAreas: _platform.workAreas,
    cursor: _platform.cursor,
  );

  /// How the app moves to its preferences and its about page.
  @override
  late final AppNavigator navigator = DesktopNavigator(
    dialogManager,
    onOpen: (destination) => switch (destination) {
      AppDestination.skins => preferences.select(
        skinsInstalledPreferences,
      ),
      AppDestination.mediaSources => preferences.select(
        mediaSourcesPreferences,
      ),
      AppDestination.preferences || AppDestination.about => null,
    },
  );

  /// Which skins a backup takes along.
  late final BackupSettings backupSettings = BackupSettings(
    Injector.instance<KeyValueStore>(),
  );

  /// "Back up" and "Restore".
  late final BackupActions backup = BackupActions(
    service: () async => backupService(
      store: Injector.instance<KeyValueStore>(),
      support: (await getApplicationSupportDirectory()).path,
      appVersion: player.version,
    ),
    save: _saveForBackup,
    localizations: localizations,
    pickFile: files.pickBackupFile,
    savePath: files.saveBackupPath,
    confirm: requests.promptRestoreBackup,
    notify: requests.showRestoreNotice,
  );

  /// What the information dialogs show and how they are answered.
  @override
  late final DialogRequests requests = DialogRequests(
    player: player,
    dialogs: dialogManager,
  );

  /// The audio CDs in the drives: sources of the Media Library that play from
  /// the disc. Null where Amped cannot read discs.
  late final AudioCdService? audioCd = _openAudioCd();

  DiscMonitor? _discMonitor;

  /// What to play for [path], which the system handed to the app as the disc
  /// that was put in (AutoPlay, the desktop's "open with" for a disc): every
  /// track of an audio CD. Null when [path] is no disc in a drive.
  Future<List<String>?> openedDiscTracks(String path) {
    // The service is opened first, as it is what starts the monitor.
    final service = audioCd;
    return DiscMenus.openedTracks(
      path,
      audioCd: service,
      monitor: _discMonitor,
    );
  }

  AudioCdService? _openAudioCd() {
    final monitor = DiscMonitor.forPlatform();
    _discMonitor = monitor;
    final reader = DiscAudioReader.forPlatform();
    if (monitor == null || reader == null) return null;
    // What an earlier run read off a disc is of no use now.
    final cache = Directory("${Directory.systemTemp.path}/amped_discs");
    if (cache.existsSync()) cache.deleteSync(recursive: true);
    final service = AudioCdService(
      monitor: monitor,
      reader: reader,
      lookup: DiscLookupApi(gate: MusicBrainzGate.shared),
      store: LazyDiscMetadataStore(_openDiscStore),
      cacheFolder: cache,
      strings: () => lookupAudioCdLocalizations(
        Locale(localizations.localeName.split("_").first),
      ),
      onTracks: player.keepSourceTags,
    );
    monitor.start();
    return service;
  }

  /// How discs are ripped: the MP3 quality and what goes into the files.
  late final RipSettings ripSettings = RipSettings(
    Injector.instance<KeyValueStore>(),
  );

  /// The audio CD feature's words, in the language of the app.
  AudioCdLocalizations get audioCdText => lookupAudioCdLocalizations(
    Locale(localizations.localeName.split("_").first),
  );

  /// Opens what is kept about discs (`discs.sqlite` beside the tag cache).
  static Future<DiscMetadataStore?> _openDiscStore() async {
    final support = await getApplicationSupportDirectory();
    return SqliteDiscMetadataStore.tryOpen(
      "${support.path}/amped/discs.sqlite",
    );
  }

  /// Opens the window that edits [disc], or some [tracks] of it.
  void editDisc(AudioDisc disc, {Set<int>? tracks}) =>
      requests.showEditDisc(disc, tracks: tracks);

  /// Shows how far the rip in [bloc] is on [disc] and its tracks in the
  /// library, and tells the user when it ends.
  void _followRip(AudioCdService service, AudioDisc disc, RipBloc bloc) {
    var ended = false;
    bloc.stream.listen(
      (state) {
        service.showRip(disc, state);
        final notice = service.noticeFor(disc, state);
        if (notice == null || ended) return;
        ended = true;
        notifications.add(
          NotificationsAnnounced(
            title: notice.title,
            body: notice.body,
            artwork: disc.cover,
          ),
        );
      },
      // The window went away: what was marked goes with it.
      onDone: () {
        if (!ended) service.clearRip(disc);
      },
    );
  }

  /// Opens the window that rips [disc] to MP3 files, as [options] say, or as
  /// the user's settings do.
  void ripDisc(AudioDisc disc, {RipOptions? options}) {
    final service = audioCd;
    if (service == null) return;
    final text = lookupAudioCdLocalizations(
      Locale(localizations.localeName.split("_").first),
    );
    final bloc = RipBloc(
      disc: disc,
      api: RipApi(
        reader: DiscAudioReader.forPlatform()!,
        encoder: encoderFor,
        settings: ripSettings,
        addToLibrary: library.add,
        trackName: text.discTrack,
        fallbackAlbumName: text.discTitle,
      ),
      options: options ?? ripSettings.options,
      folder: ripSettings.folder,
    );
    _followRip(service, disc, bloc);
    requests.showRip(bloc, service.labelOf(disc));
  }

  /// Asks for the folder to rip to; null when the user declines.
  Future<String?> chooseRipFolder() async {
    final folders = await files.openPanel(
      lookupAudioCdLocalizations(
        Locale(localizations.localeName.split("_").first),
      ).ripDestination,
      folders: true,
    );
    return folders.firstOrNull;
  }

  /// A dialog's window went away: what it was for ends with it.
  void _onDialogClosed(AmpedDialog dialog, {required bool current}) {
    // Closed from its title bar, or by the app, and not opened again since.
    if (dialog == AmpedDialog.visStudio &&
        (current || !dialogManager.windows.containsKey(dialog))) {
      visStudio.end();
    }
    if (dialog == AmpedDialog.skinStudio &&
        (current || !dialogManager.windows.containsKey(dialog))) {
      skinStudio.end();
    }
    if (!current) return;
    // Closed from its title bar: a Cancel.
    if (dialog == AmpedDialog.remoteLogin) requests.answerRemoteLogin(null);
    if (dialog == AmpedDialog.resume) requests.answerResume(resume: false);
    if (dialog == AmpedDialog.restoreBackup) {
      requests.answerRestoreBackup(restore: false);
    }
    if (dialog == AmpedDialog.clearLibrary) {
      requests.answerClearLibrary(clear: false);
    }
    if (dialog == AmpedDialog.removeSource) {
      requests.answerRemoveSource(remove: false);
    }
    if (dialog == AmpedDialog.fileInfo) requests.fileInfoDismissed();
    if (dialog == AmpedDialog.ripDisc) requests.ripDismissed();
    if (dialog == AmpedDialog.editDisc) requests.closeEditDisc();
  }

  /// Whether the user may close [dialog]'s window now: a studio's stays while
  /// it asks about unsaved changes.
  @visibleForTesting
  bool mayCloseDialog(AmpedDialog dialog) => switch (dialog) {
    AmpedDialog.visStudio => visStudio.mayClose(),
    AmpedDialog.skinStudio => skinStudio.mayClose(),
    _ => true,
  };

  /// A dialog is out of the open ones: a fullscreen window gives the screen
  /// back.
  void _onDialogRemoved(AmpedDialog dialog) {
    if (dialog == AmpedDialog.vis) {
      NativeScreen.restoreAfterFullscreen();
      // Closed while fullscreen: back to the skinned window.
      vis.setFullscreen(false);
    } else if (dialog == AmpedDialog.video) {
      NativeScreen.restoreAfterFullscreen();
      videoWindow.sync();
    }
  }

  /// The window that shows the video.
  @override
  late final VideoWindow videoWindow = VideoWindow(
    player: player,
    dialogs: dialogManager,
    windowState: windowState,
    dock: dock,
    skin: () => skin,
    scripts: () => _scripts,
    hiddenToTray: () => tray.hidden,
    isOpen: windowOpenness.hasOpenWindow,
    create: skinnedWindows.create,
    resize: resize,
    resizeModern: modernLayouts.resize,
    nativeOf: _platform.nativeOf,
  );

  /// The mode the presets dialog was last opened in.
  PresetsMode presetsMode = PresetsMode.load;

  /// Whether the presets dialog was last opened on the auto-load library.
  bool presetsAutoLoad = false;

  Timer? _saveTimer;

  /// The created skinned windows, in creation order.
  Map<SkinWindow, AppWindowController> get windows =>
      Map.unmodifiable(windowState.controllers);

  /// Before a source episode plays: where the server says it was left off,
  /// if the user wants to continue there.
  Future<Duration?> _offerResume(PlaylistEntry entry) async {
    final position = await sources.resumePosition(entry.location);
    // Seconds into an episode are not worth a question.
    if (position == null || position < const Duration(seconds: 10)) {
      return null;
    }
    // Videos have their own resume setting, apart from audio's.
    final autoResume = Playlist.isVideo(entry.location)
        ? player.videoAutoResume
        : player.autoResume;
    if (autoResume) return position;
    final title = entry.title.isEmpty ? entry.location : entry.title;
    return await requests.promptResume(title, position) ? position : null;
  }

  /// Counts a play of [entry] in the statistics: a song, a video or a podcast
  /// episode (audiobooks are not counted).
  void _countPlay(PlaylistEntry entry) {
    final location = entry.location;
    final PlayKind? kind;
    if (sources.isPodcast(location)) {
      kind = PlayKind.podcast;
    } else if (sources.isBook(location)) {
      kind = null;
    } else if (SourceLocation.isSource(location)) {
      kind = sources.isVideo(location) ? PlayKind.video : PlayKind.music;
    } else {
      kind = Playlist.isVideo(location) ? PlayKind.video : PlayKind.music;
    }
    if (kind == null) return;
    unawaited(
      playStats.record(
        location,
        kind,
        title: entry.trackTitle ?? entry.title,
        artist: entry.artist,
        album: entry.album,
      ),
    );
  }

  /// Looks for a newer release at start and every hour after, unless that is
  /// turned off.
  late final UpdatesBloc updates = UpdatesBloc(
    checker: UpdateChecker(
      releaseUrl: UpdatesApi.website.resolve("release.json"),
      interval: const Duration(hours: 1),
    ),
    api: UpdatesApi(),
    store: Injector.instance<KeyValueStore>(),
    announce: (_) => requests.showUpdate(),
  );

  /// The radio explorer: the genres, the list on show and the favorites.
  /// Built when the window first opens.
  RadioBloc get radio => _radio ??= RadioBloc(
    directory: RadioBrowserApi(),
    store: Injector.instance<KeyValueStore>(),
  );

  RadioBloc? _radio;

  @override
  void showRadio() => dialogManager.open(AmpedDialog.radio);

  @override
  List<NativeMenuItem> radioFavoriteItems(Iterable<PlaylistEntry> entries) =>
      radioFavoriteMenuItems(radio, localizations.localeName, entries);

  @override
  List<NativeMenuItem> generateItems(List<PlaylistEntry> entries) =>
      playlistGenerateMenuItems(
        PlaylistGeneration.forSources(
          sources,
          local: library,
          playsOf: playStats.playsOf,
        ),
        localizations,
        player.playlist,
        entries,
        open: files.openPaths,
        save: (paths) => libraryActions.addToSavedPlaylist(null, paths),
      );

  void _init() {
    if (!storeCopy) updates.add(const UpdatesStarted());
    sources.onNewEpisodes = (source, episodes) =>
        unawaited(_announceEpisodes(source, episodes));
    skins.followShades(isShaded);
    RemoteFiles.shared.prompt = requests.promptRemoteLogin;
    final discs = audioCd;
    SourceLocation.resolver = (location) =>
        discs != null && discs.owns(location)
        ? discs.resolve(location)
        : sources.resolve(location);
    SourceLocation.shareResolver = sources.shareUrl;
    sources.loginPrompt = requests.promptRemoteLogin;
    SourceLocation.shareSignIn = sources.signInToShare;
    SourceLocation.shareCheck = sources.isShareItem;
    sources.startRefreshing();
    SourceLocation.artworkResolver = (location) =>
        discs != null && discs.owns(location)
        ? discs.artwork(location)
        : sources.artwork(location);
    player.keepsPlace = sources.keepsProgress;
    player.resumeOffer = _offerResume;
    if (Platform.isMacOS) player.onUnreadable = titleNotices.explainUnplayable;
    player.cast = chromecast;
    player.castFollow = () {
      final target = chromecast.current;
      if (target != null) unawaited(casting.castTo(target));
    };
    player.progressReporter = (entry, position, length, {required finished}) =>
        unawaited(
          sources.saveProgress(
            entry.location,
            position,
            length,
            finished: finished,
          ),
        );
    player.playCounter = _countPlay;
    // The playlist names its streams before anything is restored or added.
    player.playlist.stationNames ??=
        _stationNames ??
        DirectoryStationNames(
          directory: RadioBrowserApi(),
          known: (url) => _radio?.knownStationFor(url),
        );
    sources.downloads?.inUse = (location) =>
        (player.playing || player.paused) &&
        player.playlist.currentEntry?.location == location;
    player.downloads = sources.downloads;
    player.buffering.addListener(titleNotices.bufferingChanged);
    player.streamLoading.addListener(titleNotices.bufferingChanged);
    // The main window always exists (it anchors the others), hidden when
    // closed.
    skinnedWindows.create(SkinWindow.main);
    if (!windowOpenness.isOpen(SkinWindow.main))
      dock.setVisible(SkinWindow.main, false);
    for (final window in SkinWindow.values.skip(1)) {
      if (windowOpenness.hasOpenWindow(window)) skinnedWindows.create(window);
    }
    player.addListener(_onPlayerChanged);
    player.video?.addListener(videoWindow.fit);
    player.playlist.addListener(_onPlaylistChanged);
    watchFolders.addListener(_refreshAvailability);
    skins.addListener(_onSkinChanged);
    skins.addListener(menuBar.syncSoon);
    skins.addedBundle.addListener(_onSkinBundleAdded);
    if (skin is ModernSkin) unawaited(modernScripts.start());
    ampedChannel.setMethodCallHandler(menuBar.handleCall);
    notifications.add(const NotificationsStarted());
    var notifierPosition = notifications.state.position;
    _notificationChanges = notifications.stream.listen((state) {
      if (state.position != notifierPosition) {
        notifierPosition = state.position;
        geometry.placeNotifier();
      }
      _followNotifications();
    });
    unawaited(menuBar.sync());
    unawaited(_startPlaylist());
    unawaited(vis.load());
    nowPlaying = NowPlaying(
      player,
      ampedChannel,
      readCover: covers.readCoverBytes,
    );
  }

  /// Done when the playlist is restored, and the files Amped was started with
  /// are in it, or could not be opened. It does not wait for one to play.
  final Completer<void> _playlistReady = Completer<void>();

  void _playlistIsReady() {
    if (!_playlistReady.isCompleted) _playlistReady.complete();
  }

  Future<void> _startPlaylist() async {
    try {
      await _takePendingFiles();
    } on Object catch (error, stackTrace) {
      Arcane.log(
        "Opening what Amped was started with failed",
        level: Level.error,
        module: "AmpedShell",
        method: "_startPlaylist",
        stackTrace: stackTrace,
        metadata: {"error": "$error"},
      );
    } finally {
      _playlistIsReady();
    }
  }

  Future<void> initializeSystemTrayMenu() => tray.initialize();

  /// The mini-player window that opens from the tray icon on Windows and
  /// Linux.
  @override
  late final TrayPopup trayPopup = TrayPopup(
    nativeOf: _platform.nativeOf,
    createWindow: _platform.createWindow,
    workAreas: _platform.workAreas,
    cursor: _platform.cursor,
  );

  /// Whether the desktop has no tray for the icon, though the user wants one.
  bool get trayMissing => tray.missing;

  /// Switches the tray mode, saving it.
  Future<void> setTrayMode(TrayMode mode) => tray.setMode(mode);

  /// Whether the windows stay off the taskbar while a tray icon stands in.
  bool get _skipTaskbar => tray.skipTaskbar;

  /// Hides every window but the notifier, leaving the app running in the
  /// tray.
  void hideToTray() => tray.hideToTray();

  /// Changes what the tray menu's mini-player shows and remembers it.
  Future<void> setTrayMiniPlayer(TrayMiniPlayerPrefs value) =>
      tray.setMiniPlayer(value);

  /// The cover of the current track, as the tray menu shows it.
  @override
  late final TrayArtwork trayArtwork = TrayArtwork(
    read: covers.readCoverBytes,
    changed: () {
      tray.refresh();
      notifyListeners();
    },
  );

  /// Keeps the tray mini-player in step with playback: a new menu when what
  /// it shows changes, and only its progress readout every second.
  void _followPlayerInTray() {
    final entry = player.playlist.currentEntry;
    tray.follow(
      key:
          "${identityHashCode(entry)}|${entry?.playingTitle}|${entry?.artist}|"
          "${entry?.album}|${player.playing}|${player.paused}|${player.shuffle}|${player.repeatValue}|"
          "${player.playlist.isEmpty}",
      elapsedSec: player.shownElapsedSec,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    for (final timer in _moveEnds.values) {
      timer.cancel();
    }
    _saveTimer?.cancel();
    playlistRecovery.dispose();
    unawaited(_notificationChanges?.cancel());
    unawaited(notifications.close());
    visualization.dispose();
    tray.dispose();
    player.removeListener(_onPlayerChanged);
    player.video?.removeListener(videoWindow.fit);
    player.buffering.removeListener(titleNotices.bufferingChanged);
    player.streamLoading.removeListener(titleNotices.bufferingChanged);
    player.playlist.removeListener(_onPlaylistChanged);
    watchFolders.removeListener(_refreshAvailability);
    titleNotices.dispose();
    nowPlaying.dispose();
    albumArt.dispose();
    onlineArt.dispose();
    watchFolders.dispose();
    unawaited(updates.close());
    audioCd?.dispose();
    unawaited(_radio?.close());
    bookmarkActions.dispose();
    Injector.instance<BookmarkSync>().dispose();
    sources.dispose();
    library.dispose();
    videoLibrary.dispose();
    chromecast.dispose();
    savedPlaylists.dispose();
    skins.removeListener(_onSkinChanged);
    modernScripts.stop();
    skins.removeListener(menuBar.syncSoon);
    skins.addedBundle.removeListener(_onSkinBundleAdded);
    dock.dispose();
    super.dispose();
  }

  // --- Dragging tracks between windows ----------------------------------------

  /// Takes tracks dragged out of the Media Library to the playlist's window,
  /// or to the main window (where a modern skin may have its playlist).
  late final TrackDragOut trackDragOut = TrackDragOut(
    windowAt: () {
      final pointer = _platform.cursor();
      for (final window in [SkinWindow.pl, SkinWindow.main]) {
        if (dock.isVisible(window) &&
            (dock.rectOf(window)?.contains(pointer) ?? false)) {
          return window;
        }
      }
      return null;
    },
    add: (paths) => unawaited(files.openPaths(paths, play: false)),
  );

  // --- Window state -----------------------------------------------------------

  /// The skin option Amped Modern gives the visualization a window of its
  /// own with (`attribs.m`), in place of its drawer.
  static const _skinVisDetachOption = "Detach Vis Window";

  /// Whether the modern skin has what [window] shows built into its own main
  /// window: then the player opens no window of that kind.
  bool skinEmbeds(SkinWindow window) => windowOpenness.skinEmbeds(window);

  /// Whether the active modern skin shows the equalizer itself.
  bool get skinShowsEq => windowOpenness.skinShowsEq;

  @override
  bool isShaded(SkinWindow window) => switch (window) {
    SkinWindow.main => player.windowShade,
    SkinWindow.eq => player.eqShade,
    SkinWindow.pl => player.plShade,
    _ => false,
  };

  void _onSkinBundleAdded() => requests.showSkinBundle();

  void _onSkinChanged() {
    modernScripts.skinChanged();
    _onPlayerChanged();
  }

  void _followSkinEq() => windowOpenness.followSkinEq();

  void _followNotifications() {
    if (_disposed) return;
    _onPlayerChanged();
    notifyListeners();
  }

  /// Tells [notifications] when the scripts changed what they keep of the
  /// skin's notifier; scripts also change things every few milliseconds.
  void _tellSkinNotifier() {
    final settings = notifications.skinNotifierSettings;
    final times = notifications.skinNotifierTimes;
    final sent = _sentSkinNotifier;
    _sentSkinNotifier = (settings, times);
    if (sent?.$1 != settings) {
      notifications.add(const NotificationsSkinModePicked());
    } else if (sent?.$2 != times) {
      notifications.add(const NotificationsSkinRetimed());
    } else if (notifications.skinHasNotifier) {
      // The windows follow as they do when the notifications answer.
      scheduleMicrotask(_followNotifications);
    }
  }

  /// [NotificationsBloc.skinNotifierSettings] and
  /// [NotificationsBloc.skinNotifierTimes] as [notifications] were last told.
  (String, String)? _sentSkinNotifier;

  bool _disposed = false;

  /// Scripts moved or resized something: windows follow their layouts.
  bool _wasCompanion = false;

  void _onScriptsChanged() {
    windowSync.keepClosedHidden();
    _followSkinEq();
    visualization.followDetached();
    // A script made the main window a frame over another one: that window
    // is shown instead, and the main window goes.
    if (windowOpenness.mainIsCompanion != _wasCompanion) {
      _wasCompanion = windowOpenness.mainIsCompanion;
      _onPlayerChanged();
      notifyListeners();
    }
    // Picking a "when to show" in the skin's own options turns
    // notifications on (or, with "Never show", off) here too.
    _tellSkinNotifier();
    var resized = false;
    for (final window in windowState.controllers.keys) {
      if (!skin.hasModernLook(window)) continue;
      if (window == SkinWindow.notifier) continue;
      final size = windowState.scaled(window);
      if (dock.rectOf(window)!.size != size) {
        // As in `resize`: the Album Art window leaves its neighbours be.
        dock.resize(window, size, repin: window != SkinWindow.albumArt);
        resized = true;
      }
    }
    geometry.placeNotifier();
    geometry.applyShapes();
    // The windows' widgets are sized from their layouts: without this a
    // drawer that grew its window stayed out of reach of the pointer until
    // something else (playback) made them rebuild.
    if (resized) notifyListeners();
  }

  /// A drag on the main window's resize grip scales the main window.
  void scaleMainTo(Offset corner) => modernLayouts.scaleMainTo(corner);

  /// Gives the main window [scale], resizing it around its top-left corner.
  void setMainScale(double scale) => modernLayouts.setMainScale(scale);

  void _toggleShade(SkinWindow window) {
    switch (window) {
      case SkinWindow.main:
        player.toggleWindowShade();
      case SkinWindow.eq:
        player.toggleEqShade();
      case SkinWindow.pl:
        player.togglePlShade();
      case SkinWindow.video ||
          SkinWindow.library ||
          SkinWindow.thinger ||
          SkinWindow.vis ||
          SkinWindow.albumArt ||
          SkinWindow.notifier:
        return;
      default:
        return;
    }
  }

  Size? _fitToModernVideo(WasabiLayout layout, Size size) =>
      videoWindow.fitToModernVideo(layout, size);

  Size? _fitToVideo(SkinWindow window, Size size) =>
      VideoWindow.fitToPicture(window, size, player.video?.videoSize);

  /// Resizes a resizable window to [size] (unscaled), snapped to the skin's
  /// 25×29 grid like `do_size`; the Album Art window takes its cover's
  /// shape instead.
  @override
  void resize(SkinWindow window, Size size) {
    if (!window.resizable || skin.hasModernLook(window)) return;
    final current = windowState.sizes[window] ?? window.defaultSize;
    final snapped =
        _fitToAlbumArt(
          window,
          size,
          embedWindowInsets.collapsedSize,
        ) ??
        _fitToVideo(window, size) ??
        WindowState.snapResizable(size, window);
    if (isShaded(window)) {
      // Shaded, only the width changes (Peui.cpp do_size).
      if (snapped.width == current.width) return;
      windowState.sizes[window] = Size(snapped.width, current.height);
    } else {
      if (snapped == current) return;
      windowState.sizes[window] = snapped;
    }
    // Resizing the Album Art window must not push the windows docked to it.
    dock.resize(
      window,
      windowState.scaled(window),
      repin: window != SkinWindow.albumArt,
    );
    notifyListeners();
  }

  /// The size of the Album Art window dragged to [size] (with [frame]
  /// around its picture), keeping the cover's shape, or null for other
  /// windows, without a cover, or when the cover may stretch.
  Size? _fitToAlbumArt(
    SkinWindow window,
    Size size,
    Size frame, {
    Size min = SkinWindow.minResizableSize,
    Size max = const Size(8000, 8000),
  }) {
    final art = albumArt.image;
    if (window != SkinWindow.albumArt || art == null) return null;
    // The classic window stretches the cover when its shape isn't locked.
    if (!skin.hasModernLook(window) && !_albumArtLockAspect) return null;
    return fitWindowToArt(
      dragged: size,
      frame: frame,
      art: Size(art.width.toDouble(), art.height.toDouble()),
      min: min,
      max: max,
    );
  }

  // --- Window lifecycle -------------------------------------------------------

  /// Creates the skinned windows and looks after them.
  @override
  late final SkinnedWindows skinnedWindows = SkinnedWindows(
    minimizedChanged: () => windowSync.followMinimized(),
    player: player,
    windowState: windowState,
    dock: dock,
    geometry: geometry,
    files: files,
    skin: () => skin,
    title: _windowTitle,
    isOpen: windowOpenness.hasOpenWindow,
    closeRequested: _onWindowClosed,
    changed: notifyListeners,
    nativeOf: _platform.nativeOf,
    createWindow: _platform.createWindow,
  );

  String _windowTitle(SkinWindow window) {
    final name = skin.modern?.container(window)?.name.trim();
    return name != null && name.isNotEmpty && window.isExtra
        ? "Amped $name"
        : AmpedMenus.windowTitle(window, localizations);
  }

  void _onWindowClosed(SkinWindow window) {
    if (window == SkinWindow.main) {
      closeMainWindow();
    } else {
      windowOpenness.setOpen(window, false);
    }
  }

  /// Closing the main window hides every window to the tray when it is in
  /// use, and exits otherwise, even if other windows are still open.
  @override
  void closeMainWindow() {
    if (tray.active) {
      hideToTray();
    } else {
      unawaited(quitSequence.quit());
    }
  }

  /// Ctrl+Tab (`NEXT_WINDOW`): focuses the next open window.
  void focusNextWindow() => skinnedWindows.focusNext();

  /// Whether the video or a fullscreen visualizer fills the screen
  /// (`System.isVideoFullscreen`, which the notifier's "Disable in
  /// fullscreen" waits on).
  @override
  bool get videoFullscreen =>
      dialogManager.windows.containsKey(AmpedDialog.video) ||
      (vis.isRunning && vis.fullscreen);

  /// How the app ends.
  @override
  late final QuitSequence quitSequence = QuitSequence(
    dialogs: dialogManager,
    studio: () => studio,
    skinStudio: () => skinStudio,
    save: saveForQuit,
    exit: () => exit(0),
  );

  Future<void> _saveForBackup() async {
    final saved = await persistence.savePlaylist();
    saved.fold(
      onSuccess: (_) {},
      onError: (_, _) => Arcane.log(
        "Backing up the playlist as it was last saved",
        level: Level.debug,
        module: "AmpedShell",
        method: "_saveForBackup",
      ),
    );
  }

  /// Saves what the app keeps between runs, before it exits.
  @visibleForTesting
  Future<void> saveForQuit() async {
    // First, so that nothing that goes wrong below can lose the playlist.
    final saved = await persistence.savePlaylist();
    // TODO(any): Show a dialog to the user, so that they know that the playlist could not be saved.
    saved.fold(
      onSuccess: (_) {},
      onError: (_, _) => Arcane.log(
        "Quitting with the playlist not fully saved",
        level: Level.debug,
        module: "AmpedShell",
        method: "saveForQuit",
      ),
    );
    // A quit is not a crash, however soon after the start.
    await startupGuard?.finish();
    _scripts?.quitting();
    _saveTimer?.cancel();
    await dialogManager.rememberAll();
    await windowState.save();
    // Scripts save their settings as they unload.
    modernScripts.stop();
  }

  // --- Starting ----------------------------------------------------------------

  /// Watches over the start, and over a skin that is tried again.
  StartupGuard? startupGuard;

  /// What is asked, and done about the answer, after a safe start.
  late final StartupRecovery startupRecovery = StartupRecovery(
    skins: skins,
    dialogs: dialogManager,
    store: Injector.instance<KeyValueStore>(),
    guard: () => startupGuard,
    saveActiveSkin: (name) => Injector.instance<KeyValueStore>().setString(
      SkinManager.activeSkinKey,
      name,
    ),
    reportLoadFailure: reportSkinLoadFailure,
  );

  @override
  void reportSkinLoadFailure(String name) =>
      titleNotices.show(localizations.skinLoadFailed(name));

  /// Whether anything is saved for the skin a safe start left off.
  bool get skippedSkinHasSettings => startupRecovery.skippedSkinHasSettings;

  /// Asks what to go on with after a safe start.
  Future<void> offerStartupRecovery() => startupRecovery.offer();

  /// After a safe start: goes on as [choice] says.
  Future<void> answerStartupRecovery(StartupRecoveryChoice choice) =>
      startupRecovery.answer(choice);

  /// Asks about the playlist changes that the last run did not save, or, when
  /// there are none, begins to keep a copy of this run's.
  Future<void> offerPlaylistRecovery() async {
    await _playlistReady.future;
    if (_disposed) return;
    if (playlistRecovery.isWaiting) {
      dialogManager.open(AmpedDialog.recoverPlaylist);
    } else {
      playlistRecovery.watch();
    }
  }

  /// Brings back the changes that the last run did not save, or drops them,
  /// and keeps a copy of this run's from now on.
  Future<void> answerPlaylistRecovery({required bool recover}) async {
    dialogManager.close(AmpedDialog.recoverPlaylist);
    final answered = recover
        ? await playlistRecovery.recover()
        : await playlistRecovery.discard();
    answered.fold(
      onSuccess: (_) {},
      onError: (_, _) => Arcane.log(
        "Went on without settling the unsaved playlist changes",
        level: Level.debug,
        module: "AmpedShell",
        method: "answerPlaylistRecovery",
      ),
    );
    if (!_disposed) playlistRecovery.watch();
  }

  // --- Visualization ----------------------------------------------------------

  /// Visualization > Start/Stop plug-in.
  @override
  void toggleVisPlugin() => visualization.setRunning(!vis.isRunning);

  final _visClicks = ClassicVisClicks();

  /// A click on the classic visualization: the next mode; a double-click
  /// undoes that and starts or stops the plug-in instead (main_mouse.cpp).
  @override
  void clickClassicVis() {
    final restore = _visClicks.click(player.classicVis.mode);
    if (restore == null) {
      player.cycleClassicVis();
      return;
    }
    player.setClassicVis(player.classicVis.copyWith(mode: restore));
    toggleVisPlugin();
  }

  /// Visualization > Visualizers... (Ctrl+K, and Alt+K): Preferences on the
  /// Visualizers page, which has the selected one's settings.
  @override
  void selectVisPlugin() => showPreferences(visualizationPreferences);

  /// The visualization studio and the presets it edits.
  late final VisStudio visStudio = VisStudio(
    vis: vis,
    player: player,
    files: files,
    requests: requests,
    dialogs: dialogManager,
    localizations: () => localizations,
    changed: notifyListeners,
  );

  /// The skin studio and the skin it edits.
  late final SkinStudio skinStudio = SkinStudio(
    store: Injector.instance<KeyValueStore>(),
    files: files,
    skins: skins,
    dialogs: dialogManager,
    localizations: () => localizations,
    changed: notifyListeners,
  );

  /// Skins > Skin Studio...
  @override
  void openSkinStudio() => skinStudio.openWindow();

  @override
  void pickStudioMenu(String id) => skinStudio.menuBar.picked(id);

  /// The studio, while its window is open: a tab for each preset being
  /// edited.
  StudioController? get studio => visStudio.controller;

  /// Opens the studio window, or brings it forward.
  @override
  void openVisStudio([PresetVisPlugin? preset, bool blank = false]) =>
      visStudio.open(preset, blank);

  /// An `amped://` link: `studio` opens the studio.
  Future<void> openAppLink(Uri link) => visStudio.openLink(link);

  /// Deletes a preset the user added, and with it any editing of it.
  Future<void> removeVisPreset(PresetVisPlugin preset) =>
      visStudio.removePreset(preset);

  /// Adds the preset at [path].
  Future<void> addVisPreset(String path) => visStudio.addPreset(path);

  /// Lets the user pick preset files to add.
  Future<void> importVisPresets() => visStudio.importPresets();

  /// Saves a copy of [plugin]'s preset file where the user says.
  Future<void> exportVisPreset(PresetVisPlugin plugin) =>
      visStudio.exportPreset(plugin);

  /// Preferences on Skins > Browser: the online skin browser (the Internet
  /// Archive's skin collection). The entry point for the Skins menu.
  @override
  void openOnlineSkinBrowser() => showPreferences(skinsOnlinePreferences);

  /// Preferences on Skins > Installed: "Skin Browser..." (Alt+S).
  @override
  void openSkinBrowser() => showPreferences(skinsInstalledPreferences);

  /// Opens Preferences, or brings it forward, on [page]; null leaves it on
  /// the page it was last on.
  @override
  void showPreferences([PreferencesPage? page]) {
    if (page != null) preferences.select(page);
    navigator.open(AppDestination.preferences);
  }

  /// Opens Preferences on the form of the remote source [source], where its
  /// login is given again.
  void editSource(RemoteSourceConfig source) {
    preferences.editSource(source);
    navigator.open(AppDestination.preferences);
  }

  /// Opens Preferences on adding a source to the [kind] of section of the
  /// Media Library.
  void addSource(LibrarySourceKind kind) {
    preferences.addSource(kind);
    navigator.open(AppDestination.preferences);
  }

  // --- Dialogs ----------------------------------------------------------------

  /// Opens the playlist search (J, "Jump to file"), or brings it forward.
  void showPlaylistSearch() => dialogManager.open(AmpedDialog.searchPlaylist);

  /// Opens the presets dialog in [mode], on the auto-load library with
  /// [autoLoad] (the "Auto-load preset..." menu items).
  @override
  void openPresets(PresetsMode mode, {bool autoLoad = false}) {
    presetsMode = mode;
    presetsAutoLoad = autoLoad;
    dialogManager.open(AmpedDialog.presets);
  }

  // --- Reacting to state ------------------------------------------------------

  /// What the song title says besides the song.
  late final SongTitleNotices titleNotices = SongTitleNotices(
    player: player,
    localizations: localizations,
    title: songTitleOverride,
  );

  /// Greys out the playlist entries on watched folders that can't be reached.
  void _refreshAvailability() =>
      player.playlist.refreshAvailability(watchFolders.isOffline);

  void _onPlaylistChanged() {
    _refreshAvailability();
    titleNotices.playlistChanged();
  }

  /// The item whose rating was last asked for.
  String? _ratingAskedFor;

  /// When an item starts to play, loads its source if that is needed to know
  /// its rating.
  void _loadPlayingRating() {
    final location = player.playing
        ? player.playlist.currentEntry?.location
        : null;
    if (location == null || location == _ratingAskedFor) return;
    _ratingAskedFor = location;
    unawaited(sources.loadRating(location));
  }

  /// Tells the skins what plays, for a random skin on each new track.
  void _followTrackForSkin() {
    final location = player.playing
        ? player.playlist.currentEntry?.location
        : null;
    if (location != null) unawaited(skins.trackStarted(location));
  }

  void _onPlayerChanged() {
    _followPlayerInTray();
    _loadPlayingRating();
    _followTrackForSkin();
    windowSync.keepClosedHidden();
    modernVideo.follow();
    videoWindow.fit();
    _tellPlayback();
    windowSync.follow();
    geometry.applyShapes();
    tray.refresh();
    unawaited(menuBar.sync());
  }

  /// Tells [notifications] of another entry, or of playing starting or
  /// stopping. The player also changes per tick and per drag update, which they
  /// have no use for.
  void _tellPlayback() {
    final entry = player.playlist.currentEntry;
    final playing = player.playIcon == 0;
    final sent = _sentPlayback;
    if (sent != null && identical(sent.$1, entry) && sent.$2 == playing) return;
    _sentPlayback = (entry, playing);
    notifications.add(
      NotificationsPlaybackChanged(item: entry, playing: playing),
    );
  }

  /// The entry and whether it played, as [notifications] were last told.
  (Object?, bool)? _sentPlayback;

  /// Applies a new UI scale: every window is resized (the main window too,
  /// dropping a scale dragged to), and the windows docked to the main window
  /// keep their layout around its top-left corner.
  // --- Persistence ------------------------------------------------------------

  void _scheduleSave() {
    if (dock.isDragging) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(
      const Duration(milliseconds: 300),
      windowState.save,
    );
  }

  // --- Skins ------------------------------------------------------------------

  /// Opens what the app was asked to open before Dart was listening (e.g.
  /// the file that launched it).
  Future<void> _takePendingFiles() async {
    // Files opened with the app replace the restored playlist.
    final restored = await persistence.restorePlaylist();
    restored.fold(
      onSuccess: (_) {},
      onError: (_, _) => Arcane.log(
        "Started without the saved playlist",
        level: Level.debug,
        module: "AmpedShell",
        method: "_takePendingFiles",
      ),
    );
    unawaited(playStats.load());
    unawaited(ratings.load());
    unawaited(bookmarkActions.load());
    unawaited(_restoreLibrary());
    _instance?.onRequest = _onLaunchRequest;
    final launch = _launch;
    _launch = null;
    if (launch != null) {
      if (launch.paths.isNotEmpty) {
        await files.openPaths(
          launch.paths,
          play: !launch.add,
          onListed: _playlistIsReady,
        );
      }
      return;
    }
    final List<String>? paths;
    try {
      paths = await ampedChannel.invokeListMethod<String>("takePendingFiles");
    } on Object {
      // No native file handling on this platform.
      return;
    }
    if (paths != null && paths.isNotEmpty) {
      await files.openPaths(paths, play: true, onListed: _playlistIsReady);
    }
  }

  Future<void> _restoreLibrary() async {
    final restored = await persistence.restoreLibrary();
    restored.fold(
      onSuccess: (_) {},
      onError: (_, _) => Arcane.log(
        "Went on without all of the Media Library",
        level: Level.debug,
        module: "AmpedShell",
        method: "_restoreLibrary",
      ),
    );
  }

  /// A later launch's command line: its files, or else bringing the main
  /// window forward.
  void _onLaunchRequest(LaunchRequest request) {
    if (request.paths.isEmpty) {
      dock.nativeWindowOf(SkinWindow.main)?.focus();
      return;
    }
    unawaited(files.openPaths(request.paths, play: !request.add));
  }

  // --- Menus ------------------------------------------------------------------

  /// Shows the classic player main menu at the pointer (right-click on a window).
  @override
  void showMainMenu() => showMenu(AmpedMenus.main(this), null);

  @override
  void editBookmarks() => showBookmarks(bookmarks, () {
    windowOpenness.setOpen(SkinWindow.library, true);
    // One that was open already may be behind other windows.
    dock.nativeWindowOf(SkinWindow.library)?.focus();
  });

  /// Shows [items] with its top-left corner at the global [position] (the
  /// pointer when null). Deferred until the current pointer event has been
  /// dispatched, since the native menu blocks while open. The menu is as
  /// opaque as the skin's "Popup menu alpha" option says.
  @override
  void showMenu(List<NativeMenuItem> items, Offset? position) {
    Timer.run(
      () => _platform.showMenu(
        items,
        position ?? _platform.cursor(),
        opacity: wasabiHost.popupMenuOpacity,
      ),
    );
  }

  /// The global position of a point inside [window] given in unscaled skin
  /// pixels.
  @override
  Offset toGlobal(SkinWindow window, Offset skinPoint) =>
      dock.rectOf(window)!.topLeft + skinPoint * windowState.scaleOf(window);
}
