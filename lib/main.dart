import "dart:async";
import "dart:io";
import "dart:ui" show AppExitResponse;

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";
import "package:package_info_plus/package_info_plus.dart";
import "package:window_dock/window_dock.dart";

import "src/app/album_art_view.dart";
import "src/app/amped_menus.dart";
import "src/app/amped_shell.dart";
import "src/app/app_injector.dart";
import "src/app/backup_parts.dart";
import "src/app/desktop_services.dart";
import "src/app/dialog_windows.dart";
import "src/app/library_content.dart";
import "src/app/modern_window.dart";
import "src/app/notification_view.dart";
import "src/app/skin_tint.dart";
import "src/app/skinned_window.dart";
import "src/app/startup_guard.dart";
import "src/app/system_appearance.dart";
import "src/app/tray_popup.dart";
import "src/app/video_view.dart";
import "src/mobile/mobile_app.dart";
import "src/platform/file_types.dart";
import "src/platform/legacy_data.dart";
import "src/platform/single_instance.dart";
import "src/player/eq_presets.dart";
import "src/player/player_state.dart";
import "src/player/video_engine.dart";

/// What the features of the desktop app say about the saved settings of their
/// earlier releases.
const List<SettingsMigrations> desktopSettingsMigrations = [
  EqPresetMigrations(),
  SkinMigrations(),
];

Future<void> main(List<String> arguments) => runAmped(arguments);

/// Loads the saved state and starts the app: one engine, with every Amped
/// window a native window created through Flutter's windowing API.
Future<void> runAmped([List<String> arguments = const []]) async {
  final HostPlatform platform = HostPlatform.current();
  if (platform.isMobile) return runAmpedMobile();
  enableFlutterWindowing();
  DesktopScaledBinding.ensureInitialized();
  // For checking another platform's controls on this one: a debug build takes
  // the look AMPED_LOOK names, such as yaru or fluent.
  if (kDebugMode) {
    platformLookOverride.value = PlatformLook.values
        .asNameMap()[Platform.environment["AMPED_LOOK"]];
  }
  // Before anything asks for the settings' folder, which creates it.
  if (platform == HostPlatform.linux) {
    await migrateLinuxData(Platform.environment);
  }
  await AppLogging.init();
  final AppDirectories directories = AppInjector.requireDirectories(
    await AppDirectories.resolve(),
  );
  // On Windows and Linux files arrive on the command line (macOS sends them
  // to the runner), and a second launch hands them to the first.
  LaunchRequest? launch;
  SingleInstance? instance;
  if (platform == HostPlatform.windows || platform == HostPlatform.linux) {
    launch = parseLaunchArguments(arguments);
    instance = await SingleInstance.claim(launch);
    if (instance == null) exit(0);
  }

  // After the claim: a second copy must not start a log of its own, nor
  // migrate or restore the settings under a running one. The log comes first,
  // so that it has what the others do.
  AppLogging.openFile(
    Directory("${directories.amped.path}/logs"),
    writer: "app",
  );
  // For an exit that the system asks for. Amped's own is QuitSequence's.
  AppLifecycleListener(
    onExitRequested: () async {
      AppLogging.markClean();
      return AppExitResponse.exit;
    },
  );
  await AppInjector.init(
    directories: directories,
    platform: platform,
    migrations: desktopSettingsMigrations,
  );
  await restoreAtStartup(injector<KeyValueStore>(), desktopSettingsMigrations);

  final Locale locale = basicLocaleListResolution(
    WidgetsBinding.instance.platformDispatcher.locales,
    AppLocalizations.supportedLocales,
  );
  final AppLocalizations localizations = await AppLocalizations.delegate.load(
    locale,
  );

  SkinPointerClaim.claim = WindowDragArea.claimPointer;
  WasabiPointerClaim.claim = WindowDragArea.claimPointer;

  final KeyValueStore store = injector<KeyValueStore>();
  final PlayerState player = PlayerState(
    store: store,
    windowShade: PlayerState.loadWindowShade(store),
    alwaysOnTop: PlayerState.loadAlwaysOnTop(store),
    mainOpen: PlayerState.loadMainOpen(store),
    eqOpen: PlayerState.loadEqOpen(store),
    eqShade: PlayerState.loadEqShade(store),
    plOpen: PlayerState.loadPlOpen(store),
    plShade: PlayerState.loadPlShade(store),
    videoOpen: PlayerState.loadVideoOpen(store),
    libraryOpen: PlayerState.loadLibraryOpen(store),
    albumArtOpen: PlayerState.loadAlbumArtOpen(store),
    timeRemaining: PlayerState.loadTimeRemaining(store),
    uiScale: PlayerState.loadUiScale(store),
    video: MediaKitVideoEngine(),
  );
  player.version = (await PackageInfo.fromPlatform()).version;
  await player.loadVideoOptions();
  await player.loadEqualizer();
  await player.loadClassicVis();
  await player.loadCrossfade();
  await player.loadAutoResume();

  unawaited(player.engine.init());
  // After a start that didn't finish, the saved skin is left off: some skins
  // can crash the app.
  final startupGuard = StartupGuard(injector<KeyValueStore>());
  final SkinManager skins = await SkinManager.load(
    store: injector<KeyValueStore>(),
    safeStart: await startupGuard.begin(),
  );
  DesktopServices.register(player: player, skins: skins);
  unawaited(followSystemAccent(injector<AppearanceService>()));
  followMenuBrightness(injector<AppearanceService>());
  final AmpedShell shell = await AmpedShell.load(
    player: player,
    skins: skins,
    localizations: localizations,
    launch: launch,
    instance: instance,
  );
  shell.startupGuard = startupGuard;
  // One ArcaneApp for every window: it owns the process-wide service registry,
  // which a window's own ArcaneApp would overwrite, and clear when it closed.
  runWidget(
    ArcaneApp(
      services: DesktopServices.services,
      builder: (_, _) => SkinTintSync(
        appearance: injector<AppearanceService>(),
        listenables: () => [shell, shell.skins, shell.skin.wasabi?.colorThemes],
        accent: () => skinTintAccent(
          skinName: shell.skins.active.name,
          colors: LibraryContent.colorsFor(
            shell,
            shell.skins.current.classicData,
          ),
          modernAccent: shell.skin.wasabi?.accentColor,
          artworkAccent: shell.skin.wasabi == null
              ? shell.skins.current.classicData.artworkAccent
              : null,
        ),
        text: () => skinTintText(
          skinName: shell.skins.active.name,
          colors: LibraryContent.colorsFor(
            shell,
            shell.skins.current.classicData,
          ),
        ),
        child: AmpedApp(shell: shell, locale: locale),
      ),
    ),
  );
  startupGuard.settle();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(shell.initializeSystemTrayMenu());
    unawaited(shell.offerStartupRecovery());
    unawaited(shell.offerPlaylistRecovery());
    unawaited(shell.backup.showOutcome());
  });
  unawaited(registerFileTypes());
}

class AmpedApp extends StatelessWidget {
  const AmpedApp({required this.shell, required this.locale, super.key});

  final AmpedShell shell;
  final Locale locale;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([shell, shell.trayPopup]),
      builder: (context, _) => AppWindowViews(
        windows: [
          for (final MapEntry(key: window, value: controller)
              in shell.windowState.controllers.entries)
            AppWindowView(
              key: ValueKey(window),
              controller: controller,
              child: WidgetsApp(
                color: const Color(0xFF000000),
                locale: locale,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                builder: (context, _) => TrackDropOutline(
                  dragOut: shell.trackDragOut,
                  window: window,
                  color: () => shell.skins.current.classicData.pledit.current,
                  child: _SkinnedWindowContent(shell: shell, window: window),
                ),
              ),
            ),
          for (final MapEntry(key: dialog, value: controller)
              in shell.dialogManager.windows.entries)
            AppWindowView(
              key: ValueKey(dialog),
              controller: controller,
              child: WidgetsApp(
                color: const Color(0xFF000000),
                locale: locale,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                builder: (context, _) =>
                    DialogWindowContent(shell: shell, dialog: dialog),
              ),
            ),
          if (shell.trayPopup.controller case final controller?)
            AppWindowView(
              key: const ValueKey("tray-popup"),
              controller: controller,
              child: WidgetsApp(
                color: const Color(0x00000000),
                locale: locale,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                builder: (context, _) => TrayPopupView(shell: shell),
              ),
            ),
        ],
      ),
    );
  }
}

class _SkinnedWindowContent extends StatelessWidget {
  const _SkinnedWindowContent({required this.shell, required this.window});

  final AmpedShell shell;
  final SkinWindow window;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([shell.player, shell.skins]),
      builder: (context, _) {
        if (window == SkinWindow.notifier &&
            !shell.skin.hasModernLook(window)) {
          return NotificationView(shell: shell);
        }
        if (shell.skin.hasModernLook(window)) {
          return ModernWindowView(shell: shell, window: window);
        }
        final host = shell.classic;
        final player = shell.player;
        final shaded = switch (window) {
          SkinWindow.main => player.windowShade,
          SkinWindow.eq => player.eqShade,
          SkinWindow.pl => player.plShade,
          _ => false,
        };
        final content = switch (window) {
          SkinWindow.main => MainWindowView(host: host),
          SkinWindow.eq => EqWindow(host: host),
          SkinWindow.pl => PlWindow(host: host),
          SkinWindow.video => ClassicVideoWindow(shell: shell),
          SkinWindow.library => LibraryWindow(
            host: host,
            title: shell.localizations.ampedLibraryWindow,
            content: LibraryContent(shell: shell, classicFrame: true),
          ),
          SkinWindow.vis => VisWindow(
            host: host,
            content: VisFlow(host: shell.vis, fullscreen: false),
            title: shell.localizations.visualizerTitle,
            labels: (
              previous: shell.localizations.previous,
              next: shell.localizations.next,
              random: shell.localizations.random,
              fullscreen: shell.localizations.fullscreen,
              options: shell.localizations.options,
            ),
            random: shell.vis.random,
            onPrevious: shell.vis.previous,
            onNext: shell.vis.next,
            onRandom: () => shell.vis.setRandom(!shell.vis.random),
            onFullscreen: shell.vis.toggleFullscreen,
            onOptions: (position) => shell.showMenu(
              AmpedMenus.visualizerOptions(shell),
              position,
            ),
          ),
          SkinWindow.albumArt => AlbumArtWindow(
            host: host,
            title: shell.localizations.albumArt,
            content: AlbumArtView(shell: shell),
          ),
          // Only modern skins have a Thinger or a notifier, and only they
          // define windows of their own.
          _ => null,
        };
        if (content == null) return const SizedBox.shrink();
        return SkinnedWindow(
          shell: shell,
          window: window,
          cursor: classicWindowCursor(window, shaded: shaded),
          child: content,
        );
      },
    );
  }
}
