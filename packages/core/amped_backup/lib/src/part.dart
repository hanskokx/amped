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

  /// Puts what this part carries into [out].
  Future<void> export(BackupWriter out);

  /// Replaces what is here with what [input] holds. What [input] lacks is left
  /// alone.
  Future<void> restore(BackupReader input, RestoreContext context);
}
