import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";

import "archive.dart";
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
  }) : platform = platform ?? Platform.operatingSystem;

  final String support;
  final List<BackupPart> parts;
  final String appVersion;
  final String platform;

  String get _folder => "$support/amped/restore";
  File get _pending => File("$_folder/pending.ampcfg");
  File get _safety => File("$_folder/before-restore.ampcfg");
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

  /// Keeps the backup at [path] to be applied at the next start, and saves
  /// the current setup to go back to should that fail.
  Future<Result<void, BackupFailure>> stage(String path) async {
    final read = await _read(File(path));
    if (read.isFailure) return Result.error(read.error);
    final safety = await create(_safety.path);
    if (safety.isFailure) return safety;
    try {
      await _replace(_pending, await File(path).readAsBytes());
      return const Result.ok(null);
    } on Object catch (error) {
      _log("Could not stage a restore", error);
      return const Result.error(BackupFailure.writeFailed);
    }
  }

  /// Applies the staged restore, if there is one. When it fails, the setup
  /// from before is put back; when that fails too, the restore stays staged
  /// and null is returned.
  Future<RestoreOutcome?> applyPending() async {
    if (!isPending) return null;
    var outcome = RestoreOutcome.applied;
    var missing = <MissingFolder>[];
    var videoFolders = <String>[];
    try {
      final (input, context) = await _apply(_pending);
      missing = findMissingPaths([
        for (final part in parts) ...part.locations(input, context),
      ]);
      videoFolders = [
        for (final part in parts) ...part.videoFolders(input),
      ];
    } on Object catch (error) {
      _log("Could not restore a backup", error);
      try {
        await _apply(_safety);
      } on Object catch (error) {
        _log("Could not put the previous setup back", error);
        return null;
      }
      outcome = RestoreOutcome.rolledBack;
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
        }),
      );
      await _pending.delete();
    } on Object catch (error) {
      _log("Could not finish a restore", error);
    }
    return outcome;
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
      if (await file.length() > maxBackupBytes) {
        return const Result.error(BackupFailure.tooLarge);
      }
      data = await file.readAsBytes();
    } on Object catch (error) {
      _log("Could not read a backup", error);
      return const Result.error(BackupFailure.damaged);
    }
    final opened = BackupReader.open(data);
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
