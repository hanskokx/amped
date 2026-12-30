import "dart:io";

import "package:amped/src/player/crossfade_rule.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  group("a crossfade is due", () {
    test("in the last five seconds", () {
      const Duration total = Duration(seconds: 100);
      bool isDue(int milliseconds) => CrossfadeRule.isDue(
        elapsed: Duration(milliseconds: milliseconds),
        total: total,
      );
      expect(isDue(94999), isFalse);
      expect(isDue(95000), isTrue);
      expect(isDue(100000), isTrue);
    });

    test("only in a track of ten seconds or more", () {
      bool isDue(int milliseconds) => CrossfadeRule.isDue(
        elapsed: Duration(milliseconds: milliseconds),
        total: Duration(milliseconds: milliseconds),
      );
      expect(isDue(9999), isFalse);
      expect(isDue(10000), isTrue);
    });
  });

  group("the next track can be faded into", () {
    late Directory dir;

    setUp(() {
      dir = Directory.systemTemp.createTempSync("crossfade_rule_test");
      final bool systemAudio = MediaFiles.soLoudPlaysSystemAudio;
      MediaFiles.soLoudPlaysSystemAudio = false;
      SourceLocation.shareCheck = (location) =>
          SourceLocation.parse(location)?.sourceId == "nas";
      addTearDown(() {
        MediaFiles.soLoudPlaysSystemAudio = systemAudio;
        SourceLocation.shareCheck = null;
        dir.deleteSync(recursive: true);
      });
    });

    /// A file called [name] of [bytes] bytes, none of them written.
    String file(String name, int bytes) {
      final File file = File("${dir.path}/$name");
      final RandomAccessFile open = file.openSync(mode: FileMode.write);
      open
        ..truncateSync(bytes)
        ..closeSync();
      return file.path;
    }

    test("when it is a song", () {
      expect(CrossfadeRule.canFadeInto("/music/a.mp3"), isTrue);
    });

    test("not when it is a video", () {
      expect(CrossfadeRule.canFadeInto("/music/a.mkv"), isFalse);
    });

    test("not when it is a long AAC or an audiobook", () {
      const int limit = MediaFiles.longSystemAudioBytes;
      expect(CrossfadeRule.canFadeInto(file("a.m4a", limit)), isTrue);
      expect(CrossfadeRule.canFadeInto(file("b.m4a", limit + 1)), isFalse);
      expect(CrossfadeRule.canFadeInto(file("c.m4b", 1)), isFalse);
    });

    test("when it is a share's short AAC, but not a media server's", () {
      String track(String source) => SourceLocation.build(source, "a.m4a");
      expect(CrossfadeRule.canFadeInto(track("nas")), isTrue);
      expect(CrossfadeRule.canFadeInto(track("server")), isFalse);
    });
  });
}
