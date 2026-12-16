import "dart:convert";
import "dart:typed_data";

import "package:dart_cast/dart_cast.dart";
import "package:dart_cast/src/protocols/airplay/auth/binary_plist.dart";
import "package:test/test.dart";

/// Assembles a bplist from raw object byte lists (1-byte offsets and refs).
Uint8List bplist(List<List<int>> objects, {int top = 0}) {
  final b = BytesBuilder()..add(ascii.encode("bplist00"));
  final offsets = <int>[];
  for (final o in objects) {
    offsets.add(b.length);
    b.add(o);
  }
  final tableOffset = b.length;
  b.add(offsets);
  final trailer =
      ByteData(32)
        ..setUint8(6, 1)
        ..setUint8(7, 1)
        ..setUint32(12, objects.length)
        ..setUint32(20, top)
        ..setUint32(28, tableOffset);
  b.add(trailer.buffer.asUint8List());
  return b.toBytes();
}

void main() {
  group("BinaryPlistDecoder", () {
    test("decodes a hand-built {a: 1} golden file", () {
      final bytes = bplist([
        [0xD1, 1, 2],
        [0x51, 0x61],
        [0x10, 0x01],
      ]);
      expect(BinaryPlistDecoder.decode(bytes), {"a": 1});
    });

    test("decodes every scalar type", () {
      final f32 = ByteData(4)..setFloat32(0, 1.5);
      final f64 = ByteData(8)..setFloat64(0, 2.25);
      final date = ByteData(8)..setFloat64(0, 100.0);
      final objs = <List<int>>[
        [0xAA, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10], // 0: array of 10
        [0x00], // 1: null
        [0x08], // 2: false
        [0x09], // 3: true
        [0x0F], // 4: fill
        [0x0C], // 5: unknown singleton
        [0x22, ...f32.buffer.asUint8List()], // 6
        [0x23, ...f64.buffer.asUint8List()], // 7
        [0x33, ...date.buffer.asUint8List()], // 8
        [0x42, 0xDE, 0xAD], // 9: data
        [0x62, 0x00, 0x48, 0x00, 0xE9], // 10: "Hé"
      ];
      final out = BinaryPlistDecoder.decodeAny(bplist(objs)) as List;
      expect(out[0], isNull);
      expect(out[1], false);
      expect(out[2], true);
      expect(out[3], isNull);
      expect(out[4], isNull);
      expect(out[5], 1.5);
      expect(out[6], 2.25);
      expect(out[7], 100.0);
      expect(out[8], [0xDE, 0xAD]);
      expect(out[9], "Hé");
    });

    test("integers of each width and extended sizes", () {
      final objs = <List<int>>[
        [0xA3, 1, 2, 3],
        [0x11, 0x01, 0x00],
        [0x12, 0, 1, 0, 0],
        [0x13, 0, 0, 0, 0, 0, 0, 1, 0],
      ];
      final out = BinaryPlistDecoder.decodeAny(bplist(objs)) as List;
      expect(out, [256, 65536, 256]);
    });

    test("extended-size strings and arrays", () {
      final str = List.filled(20, 0x61);
      final out = BinaryPlistDecoder.decodeAny(
        bplist([
          [0x5F, 0x10, 20, ...str],
        ]),
      );
      expect(out, "a" * 20);
      final arr = BinaryPlistDecoder.decodeAny(
        bplist([
          [0xAF, 0x10, 16, ...List.filled(16, 1)],
          [0x10, 7],
        ]),
      );
      expect(arr, List.filled(16, 7));
    });

    test("rejects bad input", () {
      expect(
        () => BinaryPlistDecoder.decode(Uint8List(10)),
        throwsArgumentError,
      );
      final bad = Uint8List(40)..setAll(0, ascii.encode("notaplist"));
      expect(() => BinaryPlistDecoder.decode(bad), throwsArgumentError);
      final empty = bplist([
        [0x00],
      ]);
      ByteData.sublistView(empty).setUint32(empty.length - 32 + 12, 0);
      expect(() => BinaryPlistDecoder.decode(empty), throwsArgumentError);
      // Root that isn't a dict.
      expect(
        () => BinaryPlistDecoder.decode(
          bplist([
            [0x10, 1],
          ]),
        ),
        throwsArgumentError,
      );
      // Unsupported object type (set 0xC).
      expect(
        () => BinaryPlistDecoder.decodeAny(
          bplist([
            [0xC1, 0],
          ]),
        ),
        throwsArgumentError,
      );
      // 2-byte reals are not supported.
      expect(
        () => BinaryPlistDecoder.decodeAny(
          bplist([
            [0x21, 0, 0],
          ]),
        ),
        throwsArgumentError,
      );
    });
  });

  group("BinaryPlistEncoder", () {
    test("round-trips nested structures", () {
      final dict = <String, dynamic>{
        "name": "Amped",
        "unicode": "héllo ☃",
        "int": 42,
        "big": 1 << 40,
        "mid": 70000,
        "short": 300,
        "real": 1.25,
        "yes": true,
        "no": false,
        "nothing": null,
        "list": [
          1,
          "two",
          3.0,
          true,
          null,
          [4],
        ],
        "nested": {"k": "v", "k2": <String, dynamic>{}},
        "long": "x" * 40,
      };
      final bytes = BinaryPlistEncoder.encode(dict);
      expect(ascii.decode(bytes.sublist(0, 8)), "bplist00");
      expect(BinaryPlistDecoder.decode(bytes), dict);
    });

    test("uses wider refs for large documents", () {
      final dict = <String, dynamic>{
        for (var i = 0; i < 200; i++) "k$i": "value number $i",
      };
      final out = BinaryPlistDecoder.decode(BinaryPlistEncoder.encode(dict));
      expect(out.length, 200);
      expect(out["k199"], "value number 199");
    });

    test("rejects unsupported types", () {
      expect(
        () => BinaryPlistEncoder.encode({"x": DateTime(2020)}),
        throwsArgumentError,
      );
    });
  });

  group("PlistCodec", () {
    const xml = '''
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
  <key>duration</key><real>120.5</real>
  <key>position</key><real>3.25</real>
  <key>rate</key><real>1.0</real>
  <key>readyToPlay</key><true/>
  <key>playbackBufferEmpty</key><false/>
  <key>playbackLikelyToKeepUp</key><true/>
  <key>deviceid</key><string>AA:BB</string>
  <key>features</key><integer>130367356919</integer>
  <key>model</key><string>AppleTV5,3</string>
  <key>list</key><array><integer>1</integer><string>x</string><dict><key>a</key><integer>2</integer></dict></array>
  <key>nested</key><dict><key>inner</key><dict><key>z</key><integer>9</integer></dict></dict>
  <key>bad</key><bogus/>
</dict>
</plist>''';

    test("parses XML plists", () {
      final m = PlistCodec.parseXmlPlist(xml);
      expect(m["duration"], 120.5);
      expect(m["readyToPlay"], true);
      expect(m["playbackBufferEmpty"], false);
      expect(m["features"], 130367356919);
      expect(m["list"], [
        1,
        "x",
        {"a": 2},
      ]);
      expect(m["nested"], {
        "inner": {"z": 9},
      });
      expect(m["bad"], isNull);
      expect(PlistCodec.parseXmlPlist(""), isEmpty);
      expect(PlistCodec.parseXmlPlist("<html/>"), isEmpty);
    });

    test("parsePlaybackInfo and ServerInfo", () {
      final info = PlistCodec.parsePlaybackInfo(xml);
      expect(info.duration, 120.5);
      expect(info.position, 3.25);
      expect(info.rate, 1.0);
      expect(info.readyToPlay, isTrue);
      expect(info.playbackLikelyToKeepUp, isTrue);
      expect(info.hasDuration, isTrue);
      expect(info.error, isNull);
      expect(info.toString(), contains("120.5"));
      final server = PlistCodec.parseServerInfo(xml);
      expect(server.deviceId, "AA:BB");
      expect(server.model, "AppleTV5,3");
      expect(server.features, 130367356919);
      expect(server.toString(), contains("AA:BB"));
      final none = PlistCodec.parseServerInfo("");
      expect(none.deviceId, "");
      expect(none.features, 0);
    });

    test("playback errors are surfaced", () {
      final info = PlistCodec.parsePlaybackInfoBytes(
        BinaryPlistEncoder.encode({
          "error": {"code": -1, "domain": "CoreMedia"},
        }),
      );
      expect(info.error!.code, -1);
      expect(info.error!.domain, "CoreMedia");
      expect(info.hasDuration, isFalse);
      expect(info.toString(), contains("CoreMedia"));
      expect(const PlaybackError().toString(), contains("unknown"));
    });

    test("binary and XML bodies are both detected", () {
      final bin = BinaryPlistEncoder.encode({"duration": 5.0, "rate": 1.0});
      expect(PlistCodec.isBinaryPlist(bin), isTrue);
      expect(PlistCodec.isBinaryPlist([1, 2]), isFalse);
      expect(PlistCodec.isBinaryPlist(ascii.encode("xxxxxxxx")), isFalse);
      expect(PlistCodec.parsePlist(bin)["duration"], 5.0);
      expect(
        PlistCodec.parsePlist(
          bin,
          contentType: PlistCodec.binaryPlistContentType,
        )["rate"],
        1.0,
      );
      expect(PlistCodec.parsePlist(utf8.encode(xml))["model"], "AppleTV5,3");
      expect(PlistCodec.parsePlist(const []), isEmpty);
      // Mislabelled / corrupt bodies degrade instead of throwing.
      expect(
        PlistCodec.parsePlist(
          utf8.encode(xml),
          contentType: "application/x-apple-binary-plist",
        )["model"],
        "AppleTV5,3",
      );
      expect(
        PlistCodec.parsePlist([...ascii.encode("bplist00"), ...Uint8List(40)]),
        isEmpty,
      );
      expect(PlistCodec.parsePlaybackInfoBytes(utf8.encode(xml)).rate, 1.0);
    });
  });
}
