import "dart:async";
import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_remote_sources/amped_remote_sources.dart"
    show handheldFolderKinds, pickFolderKind;
import "package:file_selector/file_selector.dart" as picker;
import "package:material_ui/material_ui.dart";
import "package:path_provider/path_provider.dart";

import "../player/player_state.dart";
import "device_bridge.dart";
import "device_music.dart";
import "mobile_files.dart";

/// How the handheld app gets tracks from the phone: files and folders the user
/// picks, URLs they type, and the folders Android keeps watching.
class MobileFilePicker {
  MobileFilePicker({
    required this.player,
    required this.bridge,
    required this.localizations,
    required this._music,
    required this._supportFolder,
    required this._showMessage,
    required this._accessNeeded,
    required this._context,
    required this._play,
    bool? ios,
  }) : _ios = ios ?? Platform.isIOS;

  /// Whether this is iOS, which only lends a folder for a moment.
  final bool _ios;

  final PlayerState player;
  final DeviceBridge bridge;
  final AppLocalizations localizations;
  final DeviceMusic? Function() _music;

  /// Where the app keeps what it copies from the phone.
  final Future<String> Function() _supportFolder;
  final void Function(String message) _showMessage;

  /// Says that the app may not read the phone's files, and where to allow
  /// it.
  final VoidCallback _accessNeeded;
  final BuildContext? Function() _context;

  /// Replaces the playlist with the tracks and plays them.
  final Future<void> Function(List<String> locations) _play;

  /// Android's folder picker, once the app may read the audio, the videos or
  /// both that a folder of the kind being added holds.
  Future<String?> _pickAndroidFolder({
    bool audio = true,
    bool video = false,
  }) async {
    if (!await bridge.mediaAccess(audio: audio, video: video)) {
      _accessNeeded();
      return null;
    }
    try {
      return await picker.getDirectoryPath();
    } on Object catch (error) {
      // One that is no path, such as on a card or in the cloud.
      Arcane.log(
        "Could not pick the folder",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "MobileFilePicker",
      );
      _showMessage(localizations.mobileFolderUnreadable);
      return null;
    }
  }

  /// The tracks of a folder the user picks, to put on the playlist. Android
  /// plays them where they are; iOS only lends a folder for a moment, so
  /// they are copied into the app.
  Future<List<String>> pickFolderTracks() async {
    try {
      final List<String> found;
      if (_ios) {
        final picked = await bridge.pickFolder(
          "${await _supportFolder()}/amped/Music",
          handheldExtensions,
        );
        if (picked == null) return const [];
        if (picked.failed > 0) {
          _showMessage(localizations.mobileFilesFailed(picked.failed));
        }
        found = picked.paths;
      } else {
        final folder = await _pickAndroidFolder();
        if (folder == null) return const [];
        found = await playableFilesIn(folder);
      }
      final tracks = [
        for (final path in found)
          if (isHandheldPlayable(path)) path,
      ];
      if (tracks.isEmpty) _showMessage(localizations.mobileNoMusicInFolder);
      return tracks;
    } on Object catch (error) {
      Arcane.log(
        "Could not add the folder",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "MobileFilePicker",
      );
      _showMessage(localizations.mobileImportFailed);
      return const [];
    }
  }

  /// Android: asks what a folder holds, then adds it to the Media Library,
  /// watched for changes, after asking to read the audio, the videos or both
  /// that a folder of that kind takes. Whether one was added.
  Future<bool> addMediaFolder() async {
    final folders = _music();
    final context = _context();
    if (folders is! FolderMusic || context == null) return false;
    final kind = await pickFolderKind(context, kinds: handheldFolderKinds);
    if (kind == null) return false;
    final folder = await _pickAndroidFolder(
      audio: kind.takesAudio,
      video: kind.takesVideo,
    );
    if (folder == null) return false;
    await folders.add(folder, kind: kind);
    return true;
  }

  /// The audio and video files the user picks, in one go, that Amped plays:
  /// the videos where they are, then the copies it keeps of the sounds.
  Future<List<String>> pickMedia() async {
    try {
      final picked = await bridge.pickMedia(
        Playlist.videoExtensions,
        handheldExtensions,
      );
      var unsupported = picked.skipped;
      var failed = picked.failed;
      final kept = <String>[];
      if (picked.files.isNotEmpty) {
        final support = await getApplicationSupportDirectory();
        final store = ImportedTracks(Directory("${support.path}/amped/Music"));
        for (final staged in picked.files) {
          final name = staged.split("/").last;
          try {
            // By name first: the check by content reads the file.
            if (isHandheldName(name)) {
              final path = await store.keep(staged, name);
              if (isHandheldPlayable(path)) {
                kept.add(path);
              } else {
                unsupported++;
                await File(path).delete();
              }
            } else {
              unsupported++;
            }
            await File(staged).delete();
          } on Object catch (error) {
            // The others picked with it are still added.
            failed++;
            Arcane.log(
              "Could not add a picked file",
              metadata: {"error": "$error"},
              level: Level.warning,
              module: "MobileFilePicker",
            );
          }
        }
      }
      if (unsupported > 0) {
        _showMessage(localizations.mobileUnsupportedFiles(unsupported));
      }
      if (failed > 0) _showMessage(localizations.mobileFilesFailed(failed));
      return [...picked.videos, ...kept];
    } on Object catch (error) {
      Arcane.log(
        "Could not add the picked files",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "MobileFilePicker",
      );
      _showMessage(localizations.mobileImportFailed);
      return const [];
    }
  }

  /// Picked files replace the playlist and play.
  Future<void> openFiles() async {
    final tracks = await pickMedia();
    if (tracks.isEmpty) return;
    player.stop();
    player.playlist.clear();
    await player.playlist.add(tracks);
    await player.playIndex(0);
  }

  Future<void> addFiles() async {
    final tracks = await pickMedia();
    if (tracks.isNotEmpty) await player.playlist.add(tracks);
  }

  Future<void> addUrl() async {
    final url = await _promptUrl();
    if (url != null) await player.playlist.add([url]);
  }

  Future<void> openUrl() async {
    final url = await _promptUrl();
    if (url == null) return;
    player.stop();
    player.playlist.clear();
    await player.playlist.add([url]);
    await player.playIndex(0);
  }

  Future<String?> _promptUrl() async {
    final context = _context();
    if (context == null) return null;
    var entered = "";
    final url = await showPlatformDialog<String>(
      context: context,
      builder: (context) => PlatformDialog(
        title: Text(localizations.addUrl),
        content: PlatformTextField(
          autofocus: true,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: const InputDecoration(hintText: "https://"),
          onChanged: (value) => entered = value,
          onSubmitted: (value) => Navigator.of(context).pop(value),
        ),
        actions: [
          PlatformTextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(localizations.cancel),
          ),
          PlatformTextButton(
            onPressed: () => Navigator.of(context).pop(entered),
            child: Text(localizations.ok),
          ),
        ],
      ),
    );
    final trimmed = url?.trim() ?? "";
    return trimmed.contains("://") ? trimmed : null;
  }

  Future<void> openFolder() async {
    final tracks = await pickFolderTracks();
    if (tracks.isNotEmpty) await _play(tracks);
  }

  Future<void> addFolder() async {
    final tracks = await pickFolderTracks();
    if (tracks.isNotEmpty) await player.playlist.add(tracks);
  }
}
