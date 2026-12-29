import "dart:io";

import "package:amped_backup/amped_backup.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_playlist/amped_playlist.dart";

import "mobile_shell.dart";

/// Takes the files other apps asked Amped to open, which the system's side
/// has copied for it, and deletes the copies once done with them. A playlist
/// is imported and played, a backup is offered to [restore], and anything else
/// is taken for a visualizer preset.
Future<void> openFilesFromOutside(
  MobileShell shell, {
  Future<void> Function(String path)? restore,
}) async {
  var paths = const <String>[];
  try {
    paths = await shell.bridge.takeOpenedFiles();
    final lists = paths.where(Playlist.isList).toList();
    final others = paths
        .where((path) => !Playlist.isList(path) && !isBackupFile(path))
        .toList();
    // Awaited, as the copy it reads is deleted below.
    for (final path in paths.where(isBackupFile)) {
      if (restore == null) {
        await shell.backup.restore(path);
      } else {
        await restore(path);
      }
    }
    if (others.isNotEmpty) await shell.presets.add(others);
    for (final path in lists) {
      await _play(shell, path);
    }
  } on Object catch (error) {
    Arcane.log(
      "Could not open a file from another app",
      metadata: {"error": "$error"},
      level: Level.warning,
      module: "MobileOpenedFiles",
    );
    shell.showMessage(shell.localizations.mobileImportFailed);
  } finally {
    for (final path in paths) {
      final file = File(path);
      if (file.existsSync()) await file.delete();
    }
  }
}

/// Imports the playlist at [path] and, when anything in it can be played on
/// this device, plays it with its window showing. Opened alone, a list can't
/// reach files that were beside it, only addresses and what the app has.
Future<void> _play(MobileShell shell, String path) async {
  if (!await shell.importPlaylist(path, path.split("/").last)) return;
  shell.player.setPlOpen(true);
  await shell.player.playIndex(0);
}
