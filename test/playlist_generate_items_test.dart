import "dart:ui" show Locale;

import "package:amped/src/app/playlist_generate_items.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

void main() {
  final text = lookupAppLocalizations(const Locale("en"));
  late Playlist playlist;
  late List<(List<String>, bool)> opened;

  setUp(() {
    playlist = Playlist();
    opened = [];
  });

  const tags = {
    "/a.mp3": TrackTags("/a.mp3", artist: "A"),
    "/a2.mp3": TrackTags("/a2.mp3", artist: "A"),
    "/a3.mp3": TrackTags("/a3.mp3", artist: "A"),
  };

  Future<List<NativeMenuItem>> menu(Set<int> selected) async {
    final local = MediaLibrary(
      readTags: (files) async => [for (final file in files) tags[file]],
    );
    await local.add([...tags.keys]);
    return playlistGenerateMenuItems(
      PlaylistGeneration(
        local: local,
        libraryOf: (path) async => local.tagsOf(path) == null ? null : local,
        similarTo: (seeds, {limit = 50}) async => const [],
      ),
      text,
      playlist,
      [for (final index in selected) playlist.entries[index]],
      open: (paths, {required play}) async => opened.add((paths, play)),
      save: (paths) async {},
    );
  }

  NativeMenuItem pick(List<NativeMenuItem> items, String label) =>
      items.firstWhere((item) => item.label == label);

  Future<void> choose(List<NativeMenuItem> items, String action) async {
    final sameArtist = pick(items.single.children, text.mlGenerateSameArtist);
    pick(sameArtist.children, action).onSelected!();
    await pumpEventQueue();
  }

  test("enqueueing adds only what the playlist does not have", () async {
    await playlist.add(["/a.mp3", "/a2.mp3"]);

    await choose(await menu({0}), text.mlMenuEnqueue(2));

    expect(opened.single.$1, ["/a3.mp3"]);
    expect(opened.single.$2, isFalse);
  });

  test("playing keeps the selection first", () async {
    await playlist.add(["/a2.mp3"]);

    await choose(await menu({0}), text.mlMenuPlay(2));

    expect(opened.single.$1.first, "/a2.mp3");
    expect(opened.single.$1, hasLength(3));
  });

  test("a radio stream alone offers nothing", () async {
    await playlist.add(["http://radio.test/live"]);

    expect(await menu({0}), isEmpty);
  });
}
