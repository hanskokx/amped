import "package:amped_storage/amped_storage.dart";

import "archive.dart";
import "failure.dart";
import "part.dart";
import "portable_paths.dart";
import "scrub.dart";
import "setting_scopes.dart";

/// The settings, as `settings.json`.
class SettingsPart extends BackupPart {
  SettingsPart(
    this._store, {
    required this.knownVersions,
    required this.paths,
  });

  static const String _name = "settings.json";

  final KeyValueStore _store;

  /// The latest step of each feature's settings migrations, by its id.
  final Map<String, int> knownVersions;

  final PortablePaths paths;

  @override
  BackupFailure? check(BackupReader input) {
    final document = input.json(_name);
    if (document == null) return null;
    if (document is! Map<String, Object?>) return BackupFailure.damaged;
    final prefix = SettingsMigrator.versionKey("");
    for (final MapEntry(:key, value: entry) in document.entries) {
      final value = _valueOf(entry);
      if (value == null) return BackupFailure.damaged;
      if (!key.startsWith(prefix)) continue;
      if (value is! int) return BackupFailure.damaged;
      final known = knownVersions[key.substring(prefix.length)];
      if (known == null || value > known) return BackupFailure.newerRelease;
    }
    return null;
  }

  @override
  Future<void> export(BackupWriter out) async {
    final document = <String, Object?>{};
    for (final key in _store.keys.toList()..sort()) {
      final scope = settingScope(key);
      if (scope == null || scope == SettingScope.never) continue;
      final entry = switch (_store.getValue(key)) {
        final bool value => {"type": "bool", "value": value},
        final int value => {"type": "int", "value": value},
        final double value => {"type": "double", "value": value},
        final String value => {
          "type": "string",
          "value": scrubText(value, paths),
        },
        final List<String> value => {
          "type": "stringList",
          "value": [for (final item in value) scrubText(item, paths)],
        },
        _ => null,
      };
      if (entry != null) document[key] = entry;
    }
    out.json(_name, document);
  }

  @override
  Future<void> restore(BackupReader input, RestoreContext context) async {
    final document = input.json(_name);
    if (document is! Map<String, Object?>) return;

    bool replaced(String key) => switch (settingScope(key)) {
      SettingScope.portable => true,
      SettingScope.samePlatform => context.samePlatform,
      SettingScope.never || null => false,
    };

    for (final key in _store.keys.toList()) {
      if (replaced(key)) await _store.remove(key);
    }
    for (final MapEntry(:key, value: entry) in document.entries) {
      if (!replaced(key)) continue;
      switch (_valueOf(entry)) {
        case final bool value:
          await _store.setBool(key, value);
        case final int value:
          await _store.setInt(key, value);
        case final double value:
          await _store.setDouble(key, value);
        case final String value:
          await _store.setString(key, restoreText(value, context.paths));
        case final List<String> value:
          await _store.setStringList(key, [
            for (final item in value) restoreText(item, context.paths),
          ]);
      }
    }
  }

  /// The value of one `{"type": ..., "value": ...}` entry, null when it is not
  /// one.
  Object? _valueOf(Object? entry) {
    if (entry case {"type": final String type, "value": final Object value}) {
      return switch ((type, value)) {
        ("bool", final bool value) => value,
        ("int", final int value) => value,
        ("double", final num value) => value.toDouble(),
        ("string", final String value) => value,
        ("stringList", final List<Object?> value)
            when value.every((item) => item is String) =>
          value.cast<String>().toList(),
        _ => null,
      };
    }
    return null;
  }
}
