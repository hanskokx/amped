import "dart:async";
import "dart:io";

import "package:amped_audiobookshelf/amped_audiobookshelf.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_plex/amped_plex.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:audio_service/audio_service.dart";
import "package:audio_session/audio_session.dart";
import "package:file_selector_platform_interface/file_selector_platform_interface.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:package_info_plus/package_info_plus.dart";
import "package:path_provider/path_provider.dart";
import "package:webos_bus/webos_bus.dart";

import "../app/app_injector.dart";
import "../app/backup_parts.dart";
import "../app/fallback_cover.dart";
import "../app/media_session.dart";
import "../app/now_playing.dart";
import "../app/skin_tint.dart";
import "../app/system_appearance.dart";
import "../player/eq_presets.dart";
import "../player/player_state.dart";
import "../player/video_engine.dart";
import "../player/webos_video_engine.dart";
import "background_refresh.dart";
import "cast_dimmer.dart";
import "device_bridge.dart";
import "mobile_audio_focus.dart";
import "mobile_home_widget.dart";
import "mobile_media_session.dart";
import "mobile_menu_guide.dart";
import "mobile_opened_files.dart";
import "mobile_player_screen.dart";
import "mobile_services.dart";
import "mobile_shell.dart";
import "mobile_system_volume.dart";
import "mobile_video_recovery.dart";
import "webos_accounts.dart";
import "webos_file_selector.dart";
import "webos_notifications.dart";
import "webos_volume_controller.dart";

/// What the features of the phone and tablet app say about the saved settings
/// of their earlier releases.
const List<SettingsMigrations> mobileSettingsMigrations = [
  EqPresetMigrations(),
  MobileMenuGuideMigrations(),
  SkinMigrations(),
];

/// Keeps a log file that can be copied off the device when the app can't be
/// used: on Android in its folder on shared storage, which `adb` reads.
Future<void> _keepLogFile() async {
  try {
    final Directory? base = Platform.isAndroid
        ? await getExternalStorageDirectory()
        : await getApplicationSupportDirectory();
    if (base == null) return;
    await AppLogging.keepFile(Directory("${base.path}/logs"));
  } on Object catch (error) {
    Arcane.log(
      "Could not keep a log file",
      metadata: {"error": "$error"},
      level: Level.warning,
      module: "MobileApp",
    );
  }
}

/// Loads the saved state and starts the phone and tablet app: one screen,
/// without the desktop app's windows.
Future<void> runAmpedMobile() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppLogging.init();
  await _keepLogFile();
  await AppInjector.init(migrations: mobileSettingsMigrations);
  await restoreAtStartup(injector<KeyValueStore>(), mobileSettingsMigrations);
  await BackgroundRefresh.initialize();
  final Locale locale = basicLocaleListResolution(
    WidgetsBinding.instance.platformDispatcher.locales,
    AppLocalizations.supportedLocales,
  );
  final AppLocalizations localizations = await AppLocalizations.delegate.load(
    locale,
  );

  final KeyValueStore store = injector<KeyValueStore>();
  final mediaKit = kIsWebOS ? null : MediaKitVideoEngine();
  if (Platform.isIOS) {
    mediaKit?.movedFiles = await DeviceBridge().movedVideos();
  }
  // webOS has no libmpv for media_kit to play through.
  final VideoEngine videoEngine = mediaKit ?? WebOSVideoEngine();
  final PlayerState player = PlayerState(
    store: store,
    eqOpen: PlayerState.loadEqOpen(store, fallback: true),
    plOpen: PlayerState.loadPlOpen(store, fallback: true),
    albumArtOpen: PlayerState.loadAlbumArtOpen(store),
    timeRemaining: PlayerState.loadTimeRemaining(store),
    windowShade: PlayerState.loadWindowShade(store),
    eqShade: PlayerState.loadEqShade(store),
    plShade: PlayerState.loadPlShade(store),
    video: videoEngine,
  );
  player.version = (await PackageInfo.fromPlatform()).version;
  Arcane.log(
    "App started",
    level: Level.info,
    module: "MobileApp",
    metadata: {
      "version": player.version,
      // Without one, the playback service started the app.
      "window":
          "${WidgetsBinding.instance.platformDispatcher.views.any(
            (view) => !view.physicalSize.isEmpty,
          )}",
    },
  );
  await player.loadEqualizer();
  await player.loadCrossfade();
  await player.loadAutoResume();
  await player.loadClassicVis();
  await player.loadVideoOptions();
  unawaited(player.engine.init());

  MobileServices.register(player: player);
  unawaited(followSystemAccent(injector<AppearanceService>()));
  // One bus for the whole app: it takes the channel its answers come on.
  final bus = kIsWebOS ? WebOSBus() : null;
  final webOSNotifications = bus == null ? null : WebOSNotifications(bus);
  final MobileShell shell = MobileShell(
    player: player,
    notices: webOSNotifications,
    skins: await SkinManager.load(
      store: injector<KeyValueStore>(),
      classicOnly: true,
    ),
    localizations: localizations,
  );
  shell.attachSources();
  if (kIsWebOS) {
    FileSelectorPlatform.instance = WebOSFileSelector(
      context: () => shell.navigatorKey.currentContext,
    );
  }
  shell.bridge.listen();
  await shell.loadInstallSource();
  await shell.vis.load();
  await shell.loadWindows();
  shell.visualizer.attach();
  Future<void> Function()? connectHomeWidgets;
  if (bus != null && webOSNotifications != null) {
    // The app does not wait for webOS's services to draw.
    unawaited(_startWebOSServices(shell, bus, webOSNotifications));
  } else {
    connectHomeWidgets = await _startMediaSession(shell);
  }
  runApp(
    ArcaneApp(
      services: MobileServices.services,
      builder: (_, _) => AmpedMobileApp(shell: shell, locale: locale),
    ),
  );
  // After the first frame: reading the playlist's tags can take a while.
  shell.startUpdates();
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => unawaited(shell.backup.showOutcome()),
  );
  final Future<void> restored = bus == null
      ? shell.restore()
      : _followInAccounts(bus, shell);
  unawaited(restored);
  // A home widget's command waits for the playlist it is about.
  unawaited(restored.whenComplete(() => connectHomeWidgets?.call()));
  // Files opened with Amped, whether that started it or it was running. They
  // wait for what was restored, which would otherwise take a playlist's
  // place.
  void openFiles() => unawaited(
    restored.whenComplete(() => openFilesFromOutside(shell)),
  );
  if (Platform.isIOS) {
    // A folder opened again may be found somewhere else.
    shell.videoFolders.onRescanned = () async {
      mediaKit?.movedFiles = await shell.bridge.movedVideos();
    };
  }
  shell.bridge.onFilesOpened = openFiles;
  // After the frame, so there is a screen to say how it went on.
  WidgetsBinding.instance.addPostFrameCallback((_) => openFiles());
}

/// Restores as [MobileShell.restore] does, keeping webOS's Accounts in step
/// with the servers signed in to.
Future<void> _followInAccounts(WebOSBus bus, MobileShell shell) {
  final sources = shell.sources;
  return WebOSAccounts(
    bus,
    store: injector<KeyValueStore>(),
    remotes: () => sources.remotes,
    hasPassword: (id) async =>
        (await sources.savedPassword(id))?.isNotEmpty ?? false,
    signOut: sources.signOut,
    userName: (remote) async {
      final token = await sources.savedPassword(remote.id);
      if (token == null) return null;
      if (remote.type == RemoteSourceType.plex) {
        final plex = PlexSignIn();
        try {
          return await plex.userName(token);
        } finally {
          plex.close();
        }
      }
      final shelf = AudiobookshelfClient(server: remote.server, token: token);
      try {
        return await shelf.userName();
      } finally {
        shelf.close();
      }
    },
  ).follow(sources, shell.restore);
}

/// Where there is no media session: each new track is a banner, and the slider
/// moves webOS's media volume.
Future<void> _startWebOSServices(
  MobileShell shell,
  WebOSBus bus,
  WebOSNotifications notifications,
) async {
  try {
    NowPlaying(
      shell.player,
      const MethodChannel("amped"),
      session: WebOSMediaSession(notifications),
      readCover: shell.readCover,
    );
    await MobileSystemVolume(
      shell.player,
      controller: WebOSVolumeController(bus),
    ).start();
  } on Object catch (error) {
    Arcane.log(
      "Could not reach webOS's services",
      metadata: {"error": "$error"},
      level: Level.warning,
      module: "MobileApp",
    );
  }
}

/// Hands the player to the system, which lets it play in the background with
/// the media notification and the lock screen's controls. The app still
/// starts if that fails.
///
/// Returns what starts taking the home widgets' commands, where there are
/// home widgets.
Future<Future<void> Function()?> _startMediaSession(MobileShell shell) async {
  try {
    final handler = await AudioService.init(
      builder: AmpedAudioHandler.new,
      config: AudioServiceConfig(
        androidNotificationChannelId: "com.ampedplayer.amped.playback",
        androidNotificationChannelName:
            shell.localizations.mobileNotificationChannel,
        androidNotificationIcon: "drawable/ic_stat_amped",
        // Android doesn't let a service come back to the foreground from the
        // background, so it stays there through a pause. No notification
        // color is set: the system takes one from the cover.
        androidStopForegroundOnPause: false,
        artDownscaleWidth: 512,
        artDownscaleHeight: 512,
      ),
    );
    final MediaSession system = MobileMediaSession(
      handler,
      artFolder: () async =>
          Directory("${(await getTemporaryDirectory()).path}/amped_covers"),
    );
    final MobileHomeWidgets? widgets = Platform.isAndroid
        ? MobileHomeWidgets(
            skins: shell.skins,
            appearance: injector<AppearanceService>(),
            setting: injector<HomeWidgetStyleSetting>(),
          )
        : null;
    widgets?.start();
    final nowPlaying = NowPlaying(
      shell.player,
      const MethodChannel("amped"),
      session: widgets == null
          ? system
          : CombinedMediaSession([
              system,
              HomeWidgetSession(widgets.publisher),
            ]),
      readCover: shell.readCover,
      // An AirPlay receiver takes its picture from here.
      readFallback: shell.airPlay ? readFallbackCover : null,
    );
    handler.onCommand = nowPlaying.handleCommand;
    await MobileAudioFocus(shell.player, await AudioSession.instance).start();
    await MobileSystemVolume(shell.player).start();
    if (Platform.isIOS) {
      final session = await AudioSession.instance;
      MobileVideoRecovery(
        shell.player,
        reopen: () async {
          await session.setActive(true);
          await shell.player.engine.reopenOutput();
        },
      );
    }
    if (widgets == null) return null;
    final player = nowPlaying.player;
    return () => widgets.publisher.connect(
      homeWidgetCommands(
        nowPlaying.handleCommand,
        stopped: () => !player.playing && !player.paused,
      ),
    );
  } on Object catch (error) {
    Arcane.log(
      "Could not start the media session",
      metadata: {"error": "$error"},
      level: Level.warning,
      module: "MobileApp",
    );
    return null;
  }
}

class AmpedMobileApp extends StatefulWidget {
  const AmpedMobileApp({required this.shell, this.locale, super.key});

  final MobileShell shell;
  final Locale? locale;

  @override
  State<AmpedMobileApp> createState() => _AmpedMobileAppState();
}

class _AmpedMobileAppState extends State<AmpedMobileApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) => Arcane.log(
        "App lifecycle changed",
        level: Level.info,
        module: "MobileApp",
        metadata: {"state": state.name},
      ),
      // The last chance to save before the system may end the app.
      onHide: () => unawaited(widget.shell.save()),
      onResume: () {
        // Music may have come or gone while the app was out of sight.
        unawaited(widget.shell.music?.rescan());
        unawaited(widget.shell.videoFolders.rescan());
        unawaited(widget.shell.postponedSignIn.ask());
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skins = widget.shell.skins;
    final appearance = injector<AppearanceService>();
    return SkinTintSync(
      appearance: appearance,
      listenables: () => [skins],
      accent: () => skinTintAccent(
        skinName: skins.active.name,
        colors: skins.current.classicData.pledit,
        artworkAccent: skins.current.classicData.artworkAccent,
      ),
      text: () => skinTintText(
        skinName: skins.active.name,
        colors: skins.current.classicData.pledit,
      ),
      child: AppearanceScope(
        appearance: appearance,
        builder: (context, light, dark, mode) => PlatformApp(
          title: "Amped",
          debugShowCheckedModeBanner: false,
          navigatorKey: widget.shell.navigatorKey,
          scaffoldMessengerKey: widget.shell.messengerKey,
          locale: widget.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: light,
          darkTheme: dark,
          themeMode: mode,
          builder: (context, child) {
            // Above the navigator, so every page, sheet and dialog is in the
            // platform's look. The skinned screens keep the app's.
            final app = MobileWidthLimits(
              child: PlatformLookPreview(child: child!),
            );
            final shell = widget.shell;
            // Only an iPhone keeps its screen on for a cast.
            if (!shell.airPlay) return app;
            return CastDimmer(
              casting: shell.casting,
              player: shell.player,
              art: shell.albumArt,
              bridge: shell.bridge,
              child: app,
            );
          },
          home: MobileMenuGuide(
            onOpenMenu: widget.shell.showMainMenu,
            replay: widget.shell.guideReplays,
            child: MobilePlayerScreen(shell: widget.shell),
          ),
        ),
      ),
    );
  }
}

/// Keeps dialogs from stretching across a wide screen.
class MobileWidthLimits extends StatelessWidget {
  const MobileWidthLimits({required this.child, super.key});

  final Widget child;

  static const maxDialogWidth = 560.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PlatformTheme(
      data: theme.copyWith(
        dialogTheme: theme.dialogTheme.copyWith(
          constraints: const BoxConstraints(
            minWidth: 280,
            maxWidth: maxDialogWidth,
          ),
        ),
      ),
      child: child,
    );
  }
}
