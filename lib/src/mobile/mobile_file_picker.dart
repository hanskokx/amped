import "dart:async";
import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_playlist/amped_playlist.dart";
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
    required this._ask,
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

  /// Says that the app may not read audio files, and where to allow it.
  final VoidCallback _accessNeeded;
  final BuildContext? Function() _context;

  /// Replaces the playlist with the tracks and plays them.
  final Future<void> Function(List<String> locations) _play;

  /// Android's folder picker, once the app may read audio files.
  Future<String?> _pickAndroidFolder() async {
    if (!await bridge.audioAccess()) {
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

  /// Android: adds a folder to the Media Library, watched for changes.
  Future<void> addMusicFolder([FolderKind kind = FolderKind.mixed]) async {
    final folders = _music();
    if (folders is! FolderMusic) return;
    final folder = await _pickAndroidFolder();
    if (folder != null) await folders.add(folder, kind: kind);
  }

  /// Picks tracks, keeps copies of them and returns the copies' paths.
  Future<List<String>> pickTracks() async {
    try {
      final picked = await picker.openFiles(
        acceptedTypeGroups: const [
          picker.XTypeGroup(
            label: "audio",
            mimeTypes: ["audio/*", "application/ogg"],
            uniformTypeIdentifiers: ["public.audio"],
          ),
        ],
      );
      if (picked.isEmpty) return const [];
      final support = await getApplicationSupportDirectory();
      final store = ImportedTracks(Directory("${support.path}/amped/Music"));
      final kept = <String>[];
      var unsupported = 0;
      for (final file in picked) {
        // By name first: the check by content reads the picked file.
        if (!isHandheldName(file.name)) {
          unsupported++;
          continue;
        }
        final path = await store.keep(file.path, file.name);
        if (isHandheldPlayable(path)) {
          kept.add(path);
        } else {
          unsupported++;
          await File(path).delete();
        }
      }
      if (unsupported > 0) {
        _showMessage(localizations.mobileUnsupportedFiles(unsupported));
      }
      return kept;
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

  /// Asks whether to pick audio or video files, and runs the answer; neither
  /// when the question is left.
  final void Function(VoidCallback audio, VoidCallback video) _ask;

  /// Eject: asks what kind, then the picked tracks replace the playlist.
  void openChosen() =>
      _ask(() => unawaited(openFiles()), () => unawaited(openVideos()));

  /// Asks what kind, then adds the picked tracks.
  void addChosen() =>
      _ask(() => unawaited(addFiles()), () => unawaited(addVideos()));

  /// Video files that the user picks replace the playlist and play.
  Future<void> openVideos() async {
    final videos = await pickVideos();
    if (videos.isEmpty) return;
    player.stop();
    player.playlist.clear();
    await player.playlist.add(videos);
    await player.playIndex(0);
  }

  /// Picked audio replaces the playlist and plays.
  Future<void> openFiles() async {
    final tracks = await pickTracks();
    if (tracks.isEmpty) return;
    player.stop();
    player.playlist.clear();
    await player.playlist.add(tracks);
    await player.playIndex(0);
  }

  Future<void> addFiles() async {
    final tracks = await pickTracks();
    if (tracks.isNotEmpty) await player.playlist.add(tracks);
  }

  /// Adds video files the user picks to the playlist, to play where they are.
  Future<void> addVideos() async {
    final videos = await pickVideos();
    if (videos.isNotEmpty) await player.playlist.add(videos);
  }

  /// The video files the user picks that Amped plays.
  Future<List<String>> pickVideos() async {
    try {
      final picked = await bridge.pickVideos();
      final videos = [
        for (final location in picked)
          if (Playlist.isVideo(location)) location,
      ];
      if (videos.length < picked.length) {
        _showMessage(
          localizations.mobileUnsupportedFiles(picked.length - videos.length),
        );
      }
      return videos;
    } on Object catch (error) {
      Arcane.log(
        "Could not add the picked videos",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "MobileFilePicker",
      );
      _showMessage(localizations.mobileImportFailed);
      return const [];
    }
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
