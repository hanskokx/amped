import "dart:convert";
import "dart:typed_data";

import "package:amped_core/amped_core.dart";
import "package:archive/archive.dart";

import "failure.dart";
import "manifest.dart";

const String _manifestName = "manifest.json";

/// The most a backup may unpack to.
const int maxBackupBytes = 512 * 1024 * 1024;

/// Changes to the JSON documents, one for each format version after the first:
/// the step at index 0 turns version 1 into 2.
const List<void Function(Map<String, Object?> documents)> formatUpgrades = [];

/// Collects what goes into a backup.
class BackupWriter {
  final Map<String, Uint8List> _entries = {};

  void json(String name, Object value) =>
      _entries[name] = utf8.encode(jsonEncode(value));

  void bytes(String name, Uint8List data) => _entries[name] = data;

  /// How much the backup unpacks to, short of the manifest.
  int get size =>
      _entries.values.fold(0, (total, entry) => total + entry.length);

  /// The backup file's bytes.
  Uint8List encode(BackupManifest manifest) {
    final archive = Archive();
    json(_manifestName, manifest.toJson());
    for (final MapEntry(:key, :value) in _entries.entries) {
      archive.addFile(ArchiveFile.bytes(key, value));
    }
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }
}

/// A backup file that has been read and checked.
class BackupReader {
  BackupReader._(this.manifest, this._files, this._documents);

  /// Reads [data], or says why it can't be restored. Nothing is written.
  static Result<BackupReader, BackupFailure> open(
    Uint8List data, {
    int maxBytes = maxBackupBytes,
  }) {
    try {
      final archive = ZipDecoder().decodeBytes(data, verify: true);
      var declared = 0;
      for (final file in archive.files) {
        if (_pointsOutside(file.name)) {
          return const Result.error(BackupFailure.damaged);
        }
        declared += file.size;
      }
      // The sizes the file claims, before anything is unpacked.
      if (declared > maxBytes)
        return const Result.error(BackupFailure.tooLarge);

      final files = <String, Uint8List>{};
      var unpacked = 0;
      for (final file in archive.files.where((file) => file.isFile)) {
        final content = file.content;
        unpacked += content.length;
        if (unpacked > maxBytes)
          return const Result.error(BackupFailure.tooLarge);
        files[file.name] = content;
      }

      final documents = <String, Object?>{
        for (final MapEntry(:key, :value) in files.entries)
          if (key.endsWith(".json") && !key.startsWith("files/"))
            key: jsonDecode(utf8.decode(value)),
      };
      final header = documents[_manifestName];
      if (header is! Map<String, Object?>) {
        return const Result.error(BackupFailure.damaged);
      }
      if (header["formatVersion"] case final int version
          when version > backupFormatVersion) {
        return const Result.error(BackupFailure.newerRelease);
      }
      final manifest = BackupManifest.fromJson(header);
      formatUpgrades
          .skip(manifest.formatVersion - 1)
          .forEach((upgrade) => upgrade(documents));
      return Result.ok(BackupReader._(manifest, files, documents));
    } on Object {
      // The zip and JSON readers throw errors as well as exceptions on a
      // broken file.
      return const Result.error(BackupFailure.damaged);
    }
  }

  static bool _pointsOutside(String name) {
    final parts = name.split(RegExp(r"[/\\]"));
    return name.startsWith("/") ||
        name.startsWith(r"\") ||
        RegExp("^[A-Za-z]:").hasMatch(name) ||
        parts.contains("..");
  }

  final BackupManifest manifest;
  final Map<String, Uint8List> _files;
  final Map<String, Object?> _documents;

  Object? json(String name) => _documents[name];

  Uint8List? bytes(String name) => _files[name];

  Iterable<String> names(String prefix) =>
      _files.keys.where((name) => name.startsWith(prefix));
}
