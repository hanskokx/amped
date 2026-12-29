import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";

import "archive.dart";
import "copy.dart";
import "failure.dart";
import "manifest.dart";
import "part.dart";
import "path_check.dart";
import "portable_paths.dart";
import "report.dart";

/// Makes backups, and restores them in two steps: [stage] while the app runs,
/// [applyPending] at the next start, before anything reads what is replaced.
class BackupService {
  BackupService({
    required this.support,
    required this.parts,
    required this.appVersion,
    String? platform,
    this.maxBytes = maxBackupBytes,
  }) : platform = platform ?? Platform.operatingSystem;

  final String support;
  final List<BackupPart> parts;
  final String appVersion;
  final String platform;

  /// The most a backup may unpack to.
  final int maxBytes;

  String get _folder => "$support/amped/restore";
  File get _pending => File("$_folder/pending.ampcfg");

  /// The copy of the setup a restore being applied can put back. It has a
  /// [_complete] mark once all of it is there.
  Directory get _before => Directory("$_folder/before");

  /// The copy taken before the last restore that worked.
  Directory get _previous => Directory("$_folder/previous");
  static const String _complete = "complete";
  File get _outcome => File("$_folder/outcome.json");

  /// Whether a restore is waiting for the next start.
  bool get isPending => _pending.existsSync();

  /// Writes a backup of the current setup to [path].
  Future<Result<void, BackupFailure>> create(String path) async {
    try {
      final writer = BackupWriter();
      for (final part in parts) {
        await part.export(writer);
      }
      // Better said now than when it is needed back.
      if (writer.size > maxBytes) {
        return const Result.error(BackupFailure.tooLarge);
      }
      final data = writer.encode(
        BackupManifest(
          appVersion: appVersion,
          platform: platform,
          createdAt: DateTime.now().toUtc(),
        ),
      );
      await _replace(File(path), data);
      return const Result.ok(null);
    } on Object catch (error) {
      _log("Could not make a backup", error);
      return const Result.error(BackupFailure.writeFailed);
    }
  }

  /// Who made the backup at [path], or why it can't be restored.
  Future<Result<BackupManifest, BackupFailure>> inspect(String path) async {
    final read = await _read(File(path));
    if (read.isFailure) return Result.error(read.error);
    return Result.ok(read.value.manifest);
  }

  /// Keeps the backup at [path] to be applied at the next start.
  Future<Result<void, BackupFailure>> stage(String path) async {
    final read = await _read(File(path));
    if (read.isFailure) return Result.error(read.error);
    try {
      await _replace(_pending, await File(path).readAsBytes());
      return const Result.ok(null);
    } on Object catch (error) {
      _log("Could not stage a restore", error);
      return const Result.error(BackupFailure.writeFailed);
    }
  }

  /// Applies the staged restore, if there is one, after copying the setup as
  /// it is. When a part fails, the copy is put back. The restore is tried
  /// once: nothing stays staged for a later start to apply over newer changes.
  Future<RestoreOutcome?> applyPending() async {
    if (!isPending) return null;
    var outcome = RestoreOutcome.applied;
    var missing = <MissingFolder>[];
    var videoFolders = <String>[];
    var safetyFolder = "";
    try {
      await _takeCopy();
      try {
        final (input, context) = await _apply(_pending);
        missing = findMissingPaths([
          for (final part in parts) ...part.locations(input, context),
        ]);
        videoFolders = [
          for (final part in parts) ...part.videoFolders(input),
        ];
        await deleteEntity(_previous.path);
        await File("${_before.path}/$_complete").delete();
        await _before.rename(_previous.path);
      } on Object catch (error) {
        _log("Could not restore a backup", error);
        if (await _putBack()) {
          outcome = RestoreOutcome.rolledBack;
          await deleteEntity(_before.path);
        } else {
          outcome = RestoreOutcome.failed;
          safetyFolder = _before.path;
        }
      }
    } on Object catch (error) {
      // Nothing has been replaced yet.
      _log("Could not copy the setup before restoring", error);
      outcome = RestoreOutcome.rolledBack;
    }
    // Apart from the report, which a full disk may refuse.
    try {
      await _pending.delete();
    } on Object catch (error) {
      _log("Could not finish a restore", error);
    }
    try {
      await _outcome.writeAsString(
        jsonEncode({
          "outcome": outcome.name,
          "missing": [
            for (final (:folder, :count) in missing)
              {"folder": folder, "count": count},
          ],
          "videoFolders": videoFolders,
          "safetyFolder": safetyFolder,
        }),
      );
    } on Object catch (error) {
      _log("Could not say how a restore ended", error);
    }
    return outcome;
  }

  /// Copies the setup into [_before], unless a start that was cut short while
  /// applying already did: what is here now may be half restored.
  Future<void> _takeCopy() async {
    if (File("${_before.path}/$_complete").existsSync()) return;
    final partial = Directory("${_before.path}.partial");
    await deleteEntity(partial.path);
    await deleteEntity(_before.path);
    for (final (index, part) in parts.indexed) {
      final into = Directory("${partial.path}/$index");
      await into.create(recursive: true);
      await part.snapshot(into);
    }
    await File("${partial.path}/$_complete").create();
    await partial.rename(_before.path);
  }

  /// Reverts every part, whether or not another could be; false when any
  /// could not.
  Future<bool> _putBack() async {
    var all = true;
    for (final (index, part) in parts.indexed) {
      try {
        await part.revert(Directory("${_before.path}/$index"));
      } on Object catch (error) {
        _log("Could not put the previous setup back", error);
        all = false;
      }
    }
    return all;
  }

  /// What the last restore has to say; null once taken.
  Future<RestoreReport?> takeOutcome() async {
    if (!_outcome.existsSync()) return null;
    try {
      final json =
          jsonDecode(await _outcome.readAsString()) as Map<String, Object?>;
      await _outcome.delete();
      return (
        outcome: RestoreOutcome.values.byName(json["outcome"]! as String),
        missing: <MissingFolder>[
          for (final entry in json["missing"]! as List)
            (
              folder: (entry as Map)["folder"] as String,
              count: entry["count"] as int,
            ),
        ],
        videoFolders: (json["videoFolders"]! as List).cast<String>(),
        safetyFolder: json["safetyFolder"] as String? ?? "",
      );
    } on Object catch (error) {
      _log("Could not read how a restore ended", error);
      return null;
    }
  }

  Future<(BackupReader, RestoreContext)> _apply(File file) async {
    final read = await _read(file);
    if (read.isFailure) {
      throw StateError("Unreadable backup: ${read.error.name}");
    }
    final input = read.value;
    final context = RestoreContext(
      samePlatform: input.manifest.platform == platform,
      paths: PortablePaths(support),
    );
    for (final part in parts) {
      await part.restore(input, context);
    }
    return (input, context);
  }

  Future<Result<BackupReader, BackupFailure>> _read(File file) async {
    final Uint8List data;
    try {
      if (await file.length() > maxBytes) {
        return const Result.error(BackupFailure.tooLarge);
      }
      data = await file.readAsBytes();
    } on Object catch (error) {
      _log("Could not read a backup", error);
      return const Result.error(BackupFailure.damaged);
    }
    final opened = BackupReader.open(data, maxBytes: maxBytes);
    if (opened.isFailure) return opened;
    for (final part in parts) {
      if (part.check(opened.value) case final failure?) {
        return Result.error(failure);
      }
    }
    return opened;
  }

  /// Writes [data] beside [file] first, so that [file] is never half written.
  Future<void> _replace(File file, List<int> data) async {
    await file.parent.create(recursive: true);
    final partial = File("${file.path}.partial");
    await partial.writeAsBytes(data, flush: true);
    await partial.rename(file.path);
  }

  void _log(String message, Object error) => Arcane.log(
    message,
    metadata: {"error": "$error"},
    level: Level.warning,
    module: "BackupService",
  );
}
