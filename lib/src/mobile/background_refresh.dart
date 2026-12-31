import "dart:async";
import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/widgets.dart";
import "package:path_provider/path_provider.dart";
import "package:workmanager/workmanager.dart";

import "../app/backup_parts.dart";
import "mobile_log_file.dart";

/// Refreshes the remote sources when the app isn't running, on Android and
/// iOS: the system wakes Amped up now and then, which looks at the sources
/// that are set to be refreshed in the background and are due.
class BackgroundRefresh {
  const BackgroundRefresh._();

  /// Names the task. On iOS it must be the identifier the app delegate
  /// registers and the Info.plist permits.
  static const taskName = "com.ampedplayer.amped.refresh";

  static bool get supported => Platform.isAndroid || Platform.isIOS;

  /// How often the system is asked to wake the app up: as often as the
  /// shortest interval of the sources asks (but not more than the system
  /// allows), or never when no source is refreshed in the background.
  static Duration? frequencyFor(Iterable<RemoteSourceConfig> sources) {
    Duration? shortest;
    for (final source in sources) {
      final settings = source.settings;
      if (!settings.refreshInBackground) continue;
      if (shortest == null || settings.refreshEvery < shortest) {
        shortest = settings.refreshEvery;
      }
    }
    if (shortest == null) return null;
    return shortest < SourceSettings.shortestBackground
        ? SourceSettings.shortestBackground
        : shortest;
  }

  /// Hands the system the entry point to run. Once, when the app starts.
  static Future<void> initialize() async {
    if (!supported) return;
    await Workmanager().initialize(backgroundRefreshDispatcher);
  }

  /// Asks the system to wake the app up as the sources' settings say, or
  /// stops that when none is refreshed in the background. Called when the app
  /// starts and whenever a source is added, changed or removed.
  static Future<void> schedule(Iterable<RemoteSourceConfig> sources) async {
    if (!supported) return;
    try {
      final frequency = frequencyFor(sources);
      if (frequency == null) {
        await Workmanager().cancelByUniqueName(taskName);
        return;
      }
      await Workmanager().registerPeriodicTask(
        taskName,
        taskName,
        frequency: frequency,
        // Not while the phone has no network: nothing could be refreshed.
        constraints: Constraints(networkType: NetworkType.connected),
        // The time of a change of settings is kept; the old one is replaced.
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      );
    } on Object catch (error) {
      Arcane.log(
        "Could not schedule the background refresh",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "BackgroundRefresh",
      );
    }
  }

  static Future<bool> _restorePending() async {
    try {
      final support = await getApplicationSupportDirectory();
      return backupService(
        store: MemoryKeyValueStore(),
        support: support.path,
      ).isPending;
    } on Object {
      // No support folder to look in, so nothing is waiting there.
      return false;
    }
  }

  /// What the system's wake-up does: looks at the sources that are due, and
  /// keeps what it finds where the app finds it next time. Returns whether
  /// it worked (false asks the system to try again later).
  static Future<bool> run({
    LibrarySourceManager? manager,
    Future<bool> Function() restorePending = _restorePending,
  }) async {
    // What it would read is about to be replaced.
    if (await restorePending()) return true;
    TagCache? cache;
    var own = false;
    var sources = manager;
    try {
      if (sources == null) {
        own = true;
        final Directory support = await getApplicationSupportDirectory();
        cache = await SqliteTagCache.tryOpen(
          "${support.path}/amped/tags.sqlite",
        );
        // This runs in an engine of its own, where nothing has set up the
        // injector, so the settings are opened here.
        sources = LibrarySourceManager(
          local: MediaLibrary(),
          credentials: SecureCredentialStore(),
          store: await SharedPreferencesStore.open(),
          // As the app's own manager has it: the phone lists the videos of
          // its servers, so a share of nothing but videos is refreshed.
          localVideos: MediaLibrary.videos(),
          onTracks: cache == null
              ? null
              : (tracks) => unawaited(cache!.store(tracks)),
        );
      }
      await sources.restore();
      await sources.refreshDue();
      return true;
    } on Object catch (error) {
      Arcane.log(
        "The background refresh failed",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "BackgroundRefresh",
      );
      return false;
    } finally {
      if (own) sources?.dispose();
      await cache?.close();
    }
  }
}

/// The entry point the system starts, in a new engine, when the app isn't
/// running.
@pragma("vm:entry-point")
void backgroundRefreshDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    await AppLogging.init();
    await MobileLogFile.open(HostPlatform.current(), writer: "background");
    final bool worked = await BackgroundRefresh.run();
    AppLogging.markClean();
    return worked;
  });
}
