import "dart:async";
import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter/foundation.dart" show Uint8List, VoidCallback;
import "package:path_provider/path_provider.dart";

import "../player/player_state.dart";
import "device_bridge.dart";
import "device_music.dart";

/// The music on the phone itself, and the access to it: the Music library on
/// iOS, the watched folders on Android and webOS. It gives the address and the cover of
/// a song of either, or of a remote source, and asks for the permission to
/// read a track Android won't open.
class MobileDeviceMusic {
  MobileDeviceMusic({
    required this.bridge,
    required this.player,
    required this.sources,
    required DeviceMusic? music,
    required Future<void> Function(List<TrackTags> tracks) keepTags,
    required this._accessNeeded,
    bool webOS = kIsWebOS,
  }) {
    this.music = music ?? _make(keepTags, webOS: webOS);
    if (this.music case final FolderMusic folders) {
      sources.attachFolders(folders.watched, library: folders.library);
    }
  }

  final DeviceBridge bridge;
  final PlayerState player;
  final LibrarySourceManager sources;
  final VoidCallback _accessNeeded;

  /// The music on the phone itself: the Music library on iOS, folders on
  /// Android and webOS; null elsewhere.
  late final DeviceMusic? music;

  DeviceMusic? _make(
    Future<void> Function(List<TrackTags> tracks) keepTags, {
    required bool webOS,
  }) => Platform.isIOS
      ? MusicAppLibrary(
          bridge,
          exportFolder: () async =>
              "${(await getTemporaryDirectory()).path}/amped_music",
          onTracks: (tracks) => unawaited(keepTags(tracks)),
        )
      : Platform.isAndroid
      ? FolderMusic(bridge, store: sources.store)
      : webOS
      // webOS has no permission to ask for.
      ? FolderMusic(bridge, store: sources.store, access: () async => true)
      : null;

  /// The song of the Music library [location] names, or null.
  (MusicAppLibrary, String)? song(String location) {
    final library = music;
    final parsed = SourceLocation.parse(location);
    return library is MusicAppLibrary && parsed?.sourceId == musicSourceId
        ? (library, parsed!.itemId)
        : null;
  }

  /// The address to play [location] from: a file of a Music library song, or
  /// what a remote source gives.
  Future<String> resolveLocation(String location) async {
    if (song(location) case (final library, final id)) {
      return library.resolve(id);
    }
    return sources.resolve(location);
  }

  /// The cover of the source track [location].
  Future<Uint8List?> artworkOf(String location) async {
    if (song(location) case (final library, final id)) {
      return library.artwork(id);
    }
    return sources.artwork(location);
  }

  /// Tracks that were tried again after asking for access.
  final Set<String> _askedFor = {};

  /// Android: a track that won't open may only be one Amped is not allowed
  /// to read, such as when the permission was refused or taken back. Asks
  /// for it and plays the track again, or says what to do. Returns whether
  /// that was the trouble.
  Future<bool> recoverAccess(PlaylistEntry entry, int index) async {
    if (entry.isUrl) return false;
    try {
      final file = await File(entry.location).open();
      await file.close();
      return false;
    } on FileSystemException catch (error) {
      // EACCES: the file is there, and Android won't let Amped read it.
      if (error.osError?.errorCode != 13) return false;
    } on Object {
      return false;
    }
    if (_askedFor.add(entry.location) && await bridge.audioAccess()) {
      unawaited(player.playIndex(index));
    } else {
      _accessNeeded();
    }
    return true;
  }
}
