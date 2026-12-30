import "dart:io";

import "package:amped/src/app/playlist_persistence.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

/// What the phone app keeps [player]'s playlist with, in a scratch folder that
/// goes when the test ends.
PlaylistPersistence scratchPersistence(PlayerState player) {
  final directory = Directory.systemTemp.createTempSync("mobile_persistence");
  addTearDown(() => directory.deleteSync(recursive: true));
  return PlaylistPersistence.playlistOnly(
    playlist: player.playlist,
    store: Injector.instance<KeyValueStore>(),
    directory: directory,
    openTagCache: () async => null,
  );
}
