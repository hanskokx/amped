import "dart:io";

import "package:amped/src/player/subtitle_files.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("subtitles are matched by the video's name, with language tags", () {
    final found = SubtitleFiles.match(
      "Heat (1995).mkv",
      [
        "Heat (1995).srt",
        "Heat (1995).en.srt",
        "Heat (1995).fr.forced.ass",
        "Heat (1995).sub",
        "Heat (1995) extras.srt",
        "Alien.srt",
        "Heat (1995).mkv",
      ],
      (name) => "/m/$name",
    );
    expect(
      [for (final e in found) e.key],
      [
        "Heat (1995).en.srt",
        "Heat (1995).fr.forced.ass",
        "Heat (1995).srt",
      ],
    );
    expect(found[0].value.language, "en");
    expect(found[1].value.language, "fr");
    expect(found[2].value.language, isNull);
    expect(found[0].value.location, "/m/Heat (1995).en.srt");
  });

  test(
    "local subtitles come from beside the video and a Subs folder",
    () async {
      final dir = Directory.systemTemp.createTempSync("subs");
      addTearDown(() => dir.deleteSync(recursive: true));
      File("${dir.path}/Movie.mkv").createSync();
      File("${dir.path}/Movie.en.srt").createSync();
      File("${dir.path}/Other.srt").createSync();
      Directory("${dir.path}/Subs").createSync();
      File("${dir.path}/Subs/Movie.de.srt").createSync();
      final found = (await SubtitleFiles.beside(
        "${dir.path}/Movie.mkv",
      )).value;
      expect(
        [for (final f in found) f.title],
        ["Movie.en.srt", "Movie.de.srt"],
      );
      expect(found.last.location, "${dir.path}/Subs/Movie.de.srt");
    },
  );

  test("a folder that can't be read is an error", () async {
    final found = await SubtitleFiles.beside("/no/such/folder/Movie.mkv");
    expect(found.isFailure, isTrue);
  });

  test("a Subs folder that can't be read leaves the others", () async {
    final dir = Directory.systemTemp.createTempSync("subs");
    final subs = Directory("${dir.path}/Subs")..createSync();
    addTearDown(() {
      Process.runSync("chmod", ["700", subs.path]);
      dir.deleteSync(recursive: true);
    });
    File("${dir.path}/Movie.srt").createSync();
    Process.runSync("chmod", ["000", subs.path]);
    final found = await SubtitleFiles.beside("${dir.path}/Movie.mkv");
    expect([for (final file in found.value) file.title], ["Movie.srt"]);
  }, skip: Platform.isWindows ? "chmod is not on Windows" : false);
}
