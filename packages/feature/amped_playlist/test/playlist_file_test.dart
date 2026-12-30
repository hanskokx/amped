import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync("playlist_file_test"));
  tearDown(() => dir.deleteSync(recursive: true));

  List<String> names() => [
    for (final entity in dir.listSync())
      entity.uri.pathSegments.lastWhere(
        (segment) => segment.isNotEmpty,
      ),
  ]..sort();

  group("encode", () {
    test("a pls names the files below its folder relatively", () {
      final below = PlaylistEntry("/music/sub/a.mp3")
        ..title = "Song A"
        ..duration = const Duration(seconds: 61);

      expect(
        PlaylistFile.encode(
          [
            below,
            PlaylistEntry("/musical/b.mp3"),
            PlaylistEntry("https://example.com/c.mp3"),
          ],
          pls: true,
          folder: "/music",
          separator: "/",
        ),
        "[playlist]\r\nFile1=sub/a.mp3\r\nTitle1=Song A\r\nLength1=61\r\n"
        "File2=/musical/b.mp3\r\nFile3=https://example.com/c.mp3\r\n"
        "NumberOfEntries=3\r\nVersion=2\r\n",
      );
    });

    test("a pls takes the separator it is given", () {
      expect(
        PlaylistFile.encode(
          [PlaylistEntry(r"C:\music\a.mp3")],
          pls: true,
          folder: r"C:\music",
          separator: r"\",
        ),
        contains("File1=a.mp3\r\n"),
      );
    });

    test("an m3u keeps whole paths, and titles that say something", () {
      final station = PlaylistEntry("https://example.com/one.mp3")
        ..title = "Radio One";

      expect(
        PlaylistFile.encode(
          [PlaylistEntry("/music/a.mp3"), station],
          pls: false,
          folder: "/music",
          separator: "/",
        ),
        "#EXTM3U\n/music/a.mp3\n"
        "#EXTINF:-1,Radio One\nhttps://example.com/one.mp3\n",
      );
    });
  });

  group("write", () {
    test("replaces the file and leaves nothing beside it", () async {
      final list = File("${dir.path}/l.m3u")..writeAsStringSync("a longer one");

      final written = await PlaylistFile.write(list.path, "new");

      expect(written.isSuccess, isTrue);
      expect(list.readAsStringSync(), "new");
      expect(names(), ["l.m3u"]);
    });

    test("a write that fails leaves the old file as it was", () async {
      final folder = Directory("${dir.path}/locked")..createSync();
      final list = File("${folder.path}/l.m3u")..writeAsStringSync("old\r\n");
      final before = list.readAsBytesSync();
      Process.runSync("chmod", ["555", folder.path]);
      addTearDown(() => Process.runSync("chmod", ["755", folder.path]));

      final written = await PlaylistFile.write(list.path, "new");

      expect(written.error, isA<UnexpectedError>());
      expect(list.readAsBytesSync(), before);
      expect(folder.listSync(), hasLength(1));
    }, skip: Platform.isWindows);

    test("a rename that fails removes the temporary file", () async {
      // A folder is in the way of the name.
      Directory("${dir.path}/l.m3u").createSync();
      File("${dir.path}/l.m3u/inside").createSync();

      final written = await PlaylistFile.write("${dir.path}/l.m3u", "new");

      expect(written.isFailure, isTrue);
      expect(names(), ["l.m3u"]);
      expect(File("${dir.path}/l.m3u/inside").existsSync(), isTrue);
    });

    test("a write-protected list is not replaced", () async {
      final list = File("${dir.path}/l.m3u")..writeAsStringSync("old");
      Process.runSync("chmod", ["444", list.path]);

      final written = await PlaylistFile.write(list.path, "new");

      expect(written.isFailure, isTrue);
      expect(list.readAsStringSync(), "old");
      expect(names(), ["l.m3u"]);
    }, skip: Platform.isWindows);

    test("a link stays one, and its target is written", () async {
      final folder = Directory("${dir.path}/real")..createSync();
      final target = File("${folder.path}/l.m3u")..writeAsStringSync("old");
      final link = Link("${dir.path}/link.m3u")..createSync("real/l.m3u");

      final written = await PlaylistFile.write(link.path, "new");

      expect(written.isSuccess, isTrue);
      expect(link.targetSync(), "real/l.m3u");
      expect(target.readAsStringSync(), "new");
      expect(names(), ["link.m3u", "real"]);
      expect(folder.listSync(), hasLength(1));
    }, skip: Platform.isWindows);

    test("a link whose target is gone makes the target", () async {
      final link = Link("${dir.path}/link.m3u")..createSync("l.m3u");

      final written = await PlaylistFile.write(link.path, "new");

      expect(written.isSuccess, isTrue);
      expect(link.targetSync(), "l.m3u");
      expect(File("${dir.path}/l.m3u").readAsStringSync(), "new");
    }, skip: Platform.isWindows);
  });
}
