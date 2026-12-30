import "dart:async";

import "package:amped_core/amped_core.dart";

import "key_value_store.dart";

/// One change to saved settings, made when an older release's settings are
/// opened by a newer one: renaming a key, rewriting a value, dropping what is
/// no longer read.
///
/// A step must be safe to run on settings that don't need it, and to run a
/// second time: a crash between the step and the saved version runs it again,
/// and a feature added later runs its steps on settings that never had its
/// older shape.
class SettingsMigration {
  /// The step [version] of a feature, which does [run].
  const SettingsMigration({
    required this.version,
    required this.name,
    required this.run,
  });

  /// The feature's own count of this step, from 1 and in order. Never change
  /// or reuse one that was released.
  final int version;

  /// What the step does, for the log.
  final String name;

  /// Changes [store].
  final FutureOr<void> Function(KeyValueStore store) run;
}

/// What a feature tells the app about the saved settings of its earlier
/// releases. The app collects them and has a [SettingsMigrator] run them at
/// startup, before anything reads a setting.
abstract interface class SettingsMigrations {
  /// The feature's name for its own steps, kept with the version it reached.
  /// Never change it once released.
  String get id;

  /// The feature's steps, in the order of their versions.
  List<SettingsMigration> get migrations;
}

/// What a [SettingsMigrator] did.
class SettingsMigrationResult {
  /// What [ran], and what stopped the features in [failures].
  const SettingsMigrationResult({
    this.ran = const [],
    this.failures = const {},
  });

  /// The steps that ran, as `id/version name`, in the order they did.
  final List<String> ran;

  /// The features whose steps stopped at one that failed, by [SettingsMigrations.id],
  /// with what it threw. Their later steps wait for the next start.
  final Map<String, Object> failures;
}

/// Brings saved settings up to date when a release changes how they are kept.
///
/// Each feature has its own list of steps and its own saved version
/// (`amped.settings_version.<id>`), so features don't share a numbering. On
/// every start the steps above a feature's saved version run in order, and
/// the version is saved after each, so a step that fails stops that feature
/// at it and is tried again at the next start. A failing feature doesn't hold
/// back the others.
///
/// Settings of a first start have nothing to migrate: the versions are saved
/// as the latest ones. Settings saved by a newer release than this one are
/// left as they are.
class SettingsMigrator {
  /// A migrator for [features]. Throws an [ArgumentError] when a feature's
  /// versions don't count up from 1, or two features share an id.
  SettingsMigrator(List<SettingsMigrations> features)
    : _features = List.unmodifiable(features) {
    final ids = <String>{};
    for (final feature in _features) {
      if (!ids.add(feature.id)) {
        throw ArgumentError.value(feature.id, "id", "Two features share it");
      }
      var expected = 1;
      for (final step in feature.migrations) {
        if (step.version != expected) {
          throw ArgumentError.value(
            step.version,
            "${feature.id} version",
            "Expected $expected: versions count up from 1, without gaps",
          );
        }
        expected++;
      }
    }
  }

  final List<SettingsMigrations> _features;

  /// The key that holds the version [id]'s steps have reached.
  static String versionKey(String id) => "amped.settings_version.$id";

  /// The version [id]'s steps have reached in [store], 0 for none.
  static int versionOf(KeyValueStore store, String id) =>
      store.getInt(versionKey(id)) ?? 0;

  /// Runs [step], and gives what it threw. That may be a bug, such as a cast
  /// that a saved value fails: `Guard` would let it through, and it would keep
  /// the app from starting. The app logs it, from the result of [run].
  static FutureResult<void, Object> _attempt(
    SettingsMigration step,
    KeyValueStore store,
  ) async {
    try {
      await step.run(store);
      return const Result.ok(null);
    } on Object catch (error, stackTrace) {
      return Result.error(error, stackTrace);
    }
  }

  /// Runs what is due in [store].
  Future<SettingsMigrationResult> run(KeyValueStore store) async {
    // Nothing saved yet: a first start, with nothing to bring up to date.
    final fresh = store.keys.isEmpty;
    final ran = <String>[];
    final failures = <String, Object>{};
    for (final feature in _features) {
      final steps = feature.migrations;
      if (steps.isEmpty) continue;
      final latest = steps.last.version;
      var reached = versionOf(store, feature.id);
      if (fresh) {
        await store.setInt(versionKey(feature.id), latest);
        continue;
      }
      // Saved by a newer release: leave it, and the version, alone.
      if (reached >= latest) continue;
      for (final step in steps.where((step) => step.version > reached)) {
        final result = await _attempt(step, store);
        if (result.isFailure) {
          failures[feature.id] = result.error;
          break;
        }
        reached = step.version;
        await store.setInt(versionKey(feature.id), reached);
        ran.add("${feature.id}/${step.version} ${step.name}");
      }
    }
    return SettingsMigrationResult(ran: ran, failures: failures);
  }
}
