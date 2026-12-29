import "archive.dart";
import "failure.dart";
import "portable_paths.dart";

/// What a restore tells each part.
class RestoreContext {
  const RestoreContext({required this.samePlatform, required this.paths});

  /// Whether the backup was made on this kind of system.
  final bool samePlatform;

  final PortablePaths paths;
}

/// One kind of thing a backup carries.
abstract class BackupPart {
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
