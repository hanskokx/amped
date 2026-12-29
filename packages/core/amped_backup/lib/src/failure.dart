/// Why a backup could not be made or restored.
enum BackupFailure {
  /// Not a backup, or one that is broken or unsafe to unpack.
  damaged,

  /// More in it than Amped will unpack.
  tooLarge,

  /// Made by a release with a newer format or newer settings.
  newerRelease,

  /// The file or the setup could not be written.
  writeFailed,
}

/// The extension of a backup file, without the dot.
const String backupExtension = "ampcfg";

/// Whether [path] names a backup file.
bool isBackupFile(String path) =>
    path.toLowerCase().endsWith(".$backupExtension");
