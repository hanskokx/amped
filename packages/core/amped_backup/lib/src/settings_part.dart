import "dart:convert";
import "dart:io";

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

  static const String _copy = "settings.json";

  /// Every setting a restore could touch, as it is now.
  @override
  Future<void> snapshot(Directory into) async {
    final values = <String, Object?>{
      for (final key in _store.keys)
        if (settingScope(key) case final scope?
            when scope != SettingScope.never)
          if (_entryOf(_store.getValue(key), (text) => text) case final entry?)
            key: entry,
    };
    await File("${into.path}/$_copy").writeAsString(jsonEncode(values));
  }

  @override
  Future<void> revert(Directory from) async {
    final values = jsonDecode(
      await File("${from.path}/$_copy").readAsString(),
    ) as Map<String, Object?>;
    for (final key in _store.keys.toList()) {
      if (settingScope(key) case final scope?
          when scope != SettingScope.never) {
        await _store.remove(key);
      }
    }
    for (final MapEntry(:key, value: entry) in values.entries) {
      await _set(key, _valueOf(entry), (text) => text);
    }
  }

  static Map<String, Object>? _entryOf(
    Object? value,
    String Function(String) text,
  ) => switch (value) {
    final bool value => {"type": "bool", "value": value},
    final int value => {"type": "int", "value": value},
    final double value => {"type": "double", "value": value},
    final String value => {"type": "string", "value": text(value)},
    final List<String> value => {
      "type": "stringList",
      "value": [for (final item in value) text(item)],
    },
    _ => null,
  };

  Future<void> _set(
    String key,
    Object? value,
    String Function(String) text,
  ) async {
    switch (value) {
      case final bool value:
        await _store.setBool(key, value);
      case final int value:
        await _store.setInt(key, value);
      case final double value:
        await _store.setDouble(key, value);
      case final String value:
        await _store.setString(key, text(value));
      case final List<String> value:
        await _store.setStringList(key, [for (final item in value) text(item)]);
    }
  }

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
  Iterable<String> locations(BackupReader input, RestoreContext context) sync* {
    // Folder settings from another kind of system aren't restored.
    if (!context.samePlatform) return;
    for (final key in ["amped.watch_folders", "amped.rip_folder"]) {
      for (final value in _texts(input, key)) {
        if (value.isNotEmpty) yield restoreText(value, context.paths);
      }
    }
  }

  @override
  Iterable<String> videoFolders(BackupReader input) => [
    // Each is the system's name for the folder, a line break, then its own.
    for (final folder in _texts(input, "amped.video_folders"))
      folder.substring(folder.indexOf("\n") + 1),
  ];

  List<String> _texts(BackupReader input, String key) {
    final document = input.json(_name);
    if (document is! Map<String, Object?>) return const [];
    return switch (_valueOf(document[key])) {
      final String value => [value],
      final List<String> value => value,
      _ => const [],
    };
  }

  @override
  Future<void> export(BackupWriter out) async {
    final document = <String, Object?>{};
    for (final key in _store.keys.toList()..sort()) {
      final scope = settingScope(key);
      if (scope == null || scope == SettingScope.never) continue;
      final entry = _entryOf(
        _store.getValue(key),
        (text) => scrubText(text, paths),
      );
      if (entry != null) document[key] = entry;
    }
    out.json(_name, document);
  }

  @override
  Future<void> restore(BackupReader input, RestoreContext context) async {
    final document = input.json(_name);
    if (document is! Map<String, Object?>) return;

    bool replaced(String key) =>
        !context.keep.contains(key) &&
        switch (settingScope(key)) {
          SettingScope.portable => true,
          SettingScope.samePlatform => context.samePlatform,
          SettingScope.never || null => false,
        };

    for (final key in _store.keys.toList()) {
      if (replaced(key)) await _store.remove(key);
    }
    for (final MapEntry(:key, value: entry) in document.entries) {
      if (!replaced(key)) continue;
      await _set(
        key,
        _valueOf(entry),
        (text) => restoreText(text, context.paths),
      );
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
