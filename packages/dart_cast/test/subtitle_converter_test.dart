import "package:dart_cast/dart_cast.dart";
import "package:test/test.dart";

void main() {
  group("SRT to VTT", () {
    test("adds the header, drops the numbers and dots the times", () {
      const srt = "1\n00:00:01,000 --> 00:00:04,000\nHello world\n";

      final vtt = SubtitleConverter.srtToVtt(srt);

      expect(
        vtt,
        "WEBVTT\n\n00:00:01.000 --> 00:00:04.000\nHello world\n\n",
      );
    });

    test("keeps a line of text that is only a number out of the cue", () {
      // A caption that is just "42" cannot be told from a sequence number.
      const srt = "1\n00:00:01,000 --> 00:00:02,000\n42\n";

      expect(SubtitleConverter.srtToVtt(srt), isNot(contains("\n42\n")));
    });
  });

  group("VTT to SRT", () {
    test("numbers the cues and puts commas in the times", () {
      const vtt =
          "WEBVTT\n\n00:00:01.000 --> 00:00:04.000\nHello\n\n"
          "00:00:05.500 --> 00:00:06.000\nAgain\n";

      final srt = SubtitleConverter.vttToSrt(vtt);

      expect(
        srt,
        "1\n00:00:01,000 --> 00:00:04,000\nHello\n\n"
        "2\n00:00:05,500 --> 00:00:06,000\nAgain",
      );
    });

    test("widens times without hours", () {
      const vtt = "WEBVTT\n\n01:02.003 --> 01:03.004\nShort\n";

      expect(
        SubtitleConverter.vttToSrt(vtt),
        contains("00:01:02,003 --> 00:01:03,004"),
      );
    });

    test("leaves out the header, the timestamp map and notes", () {
      const vtt =
          "WEBVTT - title\nX-TIMESTAMP-MAP=MPEGTS:900000,LOCAL:00:00:00.000\n"
          "NOTE a comment\n\n00:00:01.000 --> 00:00:02.000\nText\n";

      final srt = SubtitleConverter.vttToSrt(vtt);

      expect(srt, startsWith("1\n00:00:01,000"));
      expect(srt, isNot(contains("WEBVTT")));
      expect(srt, isNot(contains("TIMESTAMP")));
    });

    test("only changes the dot between seconds and milliseconds", () {
      const vtt = "WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nVersion 1.2.3.\n";

      expect(SubtitleConverter.vttToSrt(vtt), contains("Version 1.2.3."));
    });
  });

  group("telling SRT from VTT", () {
    test("an SRT starts with a number", () {
      expect(
        SubtitleConverter.isSrt("1\n00:00:01,000 --> 00:00:02,000\nA"),
        isTrue,
      );
    });

    test("a VTT is not an SRT", () {
      expect(SubtitleConverter.isSrt("WEBVTT\n\n1\n00:00:01.000"), isFalse);
    });

    test("plain text is not an SRT", () {
      expect(SubtitleConverter.isSrt("just words"), isFalse);
    });
  });

  group("the timestamp map", () {
    test("is removed, whatever its case", () {
      const vtt =
          "WEBVTT\nX-TIMESTAMP-MAP=MPEGTS:1,LOCAL:00:00:00.000\n\n"
          "00:00:01.000 --> 00:00:02.000\nA\n";

      final stripped = SubtitleConverter.stripTimestampMap(vtt);

      expect(stripped, "WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nA\n");
      expect(
        SubtitleConverter.stripTimestampMap("x-timestamp-map=a\nB"),
        "B",
      );
    });

    test("is put after the header with the first PTS", () {
      final vtt = SubtitleConverter.injectTimestampMap(
        "WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nA\n",
        900000,
      );

      expect(
        vtt,
        startsWith(
          "WEBVTT\nX-TIMESTAMP-MAP=MPEGTS:900000,LOCAL:00:00:00.000\n",
        ),
      );
    });

    test("injecting and stripping give back the original", () {
      const original = "WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nA\n";

      final back = SubtitleConverter.stripTimestampMap(
        SubtitleConverter.injectTimestampMap(original, 123),
      );

      expect(back, original);
    });
  });

  group("ASS", () {
    test("carries the style asked for and a dialogue line per cue", () {
      const vtt = "WEBVTT\n\n00:00:01.500 --> 00:00:04.000\nHello\n";

      final ass = SubtitleConverter.toAss(vtt, fontSize: 30, marginV: 12);

      expect(ass, contains("[Script Info]"));
      expect(ass, contains("Dialogue:"));
      expect(ass, contains("Hello"));
      expect(ass, contains("0:00:01.50"));
      expect(ass, contains("30"));
    });

    test("takes SRT as well", () {
      const srt = "1\n00:00:01,000 --> 00:00:02,000\nHi\n";

      expect(SubtitleConverter.toAss(srt), contains("Dialogue:"));
    });
  });
}
