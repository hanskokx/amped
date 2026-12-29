import "dart:io";
import "dart:typed_data";

import "package:amped/src/mobile/mobile_files.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Directory root;
  late ImportedTracks store;

  setUp(() async {
    root = await Directory.systemTemp.createTemp("imported_tracks");
    store = ImportedTracks(Directory("${root.path}/Music"));
  });
  tearDown(() => root.delete(recursive: true));

  Future<String> picked(String folder, String contents) async {
    final file = File("${root.path}/$folder/song.mp3");
    await file.create(recursive: true);
    await file.writeAsString(contents);
    return file.path;
  }

  test("the copy outlives the picker's temporary file", () async {
    final source = await picked("tmp", "one");
    final kept = await store.keep(source, "song.mp3");
    await File(source).delete();
    expect(await File(kept).readAsString(), "one");
  });

  test("the same file picked again is not copied twice", () async {
    final first = await store.keep(await picked("a", "one"), "song.mp3");
    final again = await store.keep(await picked("b", "one"), "song.mp3");
    expect(again, first);
    expect(store.folder.listSync(), hasLength(1));
  });

  test("another file of the same name gets a number", () async {
    await store.keep(await picked("a", "one"), "song.mp3");
    final other = await store.keep(await picked("b", "two"), "song.mp3");
    expect(other, endsWith("/song (2).mp3"));
    expect(await File(other).readAsString(), "two");
  });

  test("a name cannot reach outside the folder", () async {
    final kept = await store.keep(await picked("a", "one"), "../../x.mp3");
    expect(kept, "${store.folder.path}/x.mp3");
  });

  test("a .wsz that Android's picker renamed gets its name back", () {
    final zip = Uint8List.fromList([0x50, 0x4B, 3, 4]);
    expect(pickedSkinName("My Skin.bin", zip), "My Skin.wsz");
    expect(pickedSkinName("My Skin.zip", zip), "My Skin.zip");
    expect(pickedSkinName("My Skin.wsz", zip), "My Skin.wsz");
    // Not a zip: whatever it was, it was no .wsz.
    final other = Uint8List.fromList([0x1F, 0x8B]);
    expect(pickedSkinName("skin.bin", other), "skin.bin");
  });

  test("videos are not sounds, formats the video engine decodes are", () {
    expect(isHandheldName("/m/a.mp3"), isTrue);
    expect(isHandheldName("/m/a.flac"), isTrue);
    expect(isHandheldName("/m/a.m4a"), isTrue);
    expect(isHandheldName("/m/a.mp4"), isFalse);
    for (final extension in Playlist.decodedExtensions) {
      // The phones' video engine has no Speex decoder.
      expect(
        isHandheldName("/m/a.$extension"),
        extension != "spx",
        reason: extension,
      );
    }
  });
}
