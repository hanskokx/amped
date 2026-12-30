import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_storage/amped_storage.dart";

/// Registers what every part of the app asks the injector for. Core packages'
/// objects are registered here, when the app starts; a feature registers its
/// own from its flow widget.
///
/// Safe to call again: what is registered stays.
abstract class AppInjector {
  /// Registers the app's folder, the platform, the settings and the secrets.
  /// [migrations] is what the features that run in this app say about the saved
  /// settings of their earlier releases: the desktop app and the phone app each
  /// pass their own, and they run, before anything reads a setting, each time
  /// the app starts.
  static Future<void> init({
    required AppDirectories directories,
    required HostPlatform platform,
    List<SettingsMigrations> migrations = const [],
  }) async {
    final KeyValueStore settings = await SharedPreferencesStore.open();
    await migrateSettings(settings, migrations);
    Injector.instance
      ..registerOnce<AppDirectories>(directories)
      ..registerOnce<HostPlatform>(platform)
      ..registerOnce<KeyValueStore>(settings)
      ..registerOnce<SecureStore>(SystemSecureStore(platform: platform));
  }

  /// The folders in [resolved]. The app cannot run without them, so a failure
  /// is logged and thrown.
  static AppDirectories requireDirectories(
    Result<AppDirectories, AppError> resolved,
  ) {
    if (resolved.isSuccess) return resolved.value;
    final AppError error = resolved.error;
    Arcane.log(
      "Could not find the app's folders",
      metadata: {"error": error.message},
      level: Level.error,
      module: "AppInjector",
      method: "requireDirectories",
    );
    Error.throwWithStackTrace(
      error.cause ?? StateError(error.message),
      StackTrace.current,
    );
  }

  /// Brings the saved settings up to date, and logs what it did. A step that
  /// fails is logged and tried again at the next start; the app starts anyway.
  static Future<void> migrateSettings(
    KeyValueStore settings,
    List<SettingsMigrations> migrations,
  ) async {
    final SettingsMigrationResult result = await SettingsMigrator(
      migrations,
    ).run(settings);
    for (final String step in result.ran) {
      Arcane.log(
        "Migrated saved settings",
        metadata: {"step": step},
        level: Level.info,
        module: "AppInjector",
      );
    }
    for (final MapEntry(:key, :value) in result.failures.entries) {
      Arcane.log(
        "A settings migration failed",
        metadata: {"feature": key, "error": "$value"},
        level: Level.warning,
        module: "AppInjector",
      );
    }
  }
}
