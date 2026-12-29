import "dart:io";

import "archive.dart";
import "copy.dart";
import "failure.dart";
import "portable_paths.dart";

/// What a restore tells each part.
class RestoreContext {
  RestoreContext({required this.samePlatform, required this.paths});

  /// Whether the backup was made on this kind of system.
  final bool samePlatform;

  final PortablePaths paths;

  /// Settings a part asks to have left as they are here.
  final Set<String> keep = {};
}

/// One kind of thing a backup carries.
abstract class BackupPart {
  /// The files and folders this part replaces, which may not exist.
  Iterable<String> get files => const [];

  /// Copies what is here now into [into], to [revert] to should a restore
  /// fail. Unlike [export], nothing is cleaned or left out.
  Future<void> snapshot(Directory into) async {
    for (final (index, path) in files.indexed) {
      await copyEntity(path, "${into.path}/$index");
    }
  }

  /// Puts back what [snapshot] copied into [from].
  Future<void> revert(Directory from) async {
    for (final (index, path) in files.indexed) {
      await deleteEntity(path);
      await copyEntity("${from.path}/$index", path);
    }
  }

  /// Why [input] can't be restored here; null when it can. Asked of every part
  /// before any of them restores.
  BackupFailure? check(BackupReader input) => null;

  /// The files and folders [input] expects to find on this machine once
  /// restored.
  Iterable<String> locations(BackupReader input, RestoreContext context) =>
      const [];

  /// The names of the video folders [input] holds, which a phone may have to
  /// be given access to again.
  Iterable<String> videoFolders(BackupReader input) => const [];

  /// Puts what this part carries into [out].
  Future<void> export(BackupWriter out);

  /// Replaces what is here with what [input] holds. What [input] lacks is left
  /// alone.
  Future<void> restore(BackupReader input, RestoreContext context);
}
