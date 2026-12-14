import "dart:typed_data";

import "package:dart_cast/dart_cast.dart";
import "package:test/test.dart";

void main() {
  group("HapCredentials", () {
    final creds = HapCredentials(
      clientPrivateKey: Uint8List.fromList(List.generate(32, (i) => i)),
      clientPublicKey: Uint8List.fromList(List.generate(32, (i) => 255 - i)),
      clientId: "client-1",
      devicePublicKey: Uint8List.fromList([1, 2, 3, 0xAB]),
      deviceId: "AA:BB:CC",
    );

    void expectSame(HapCredentials a) {
      expect(a.clientPrivateKey, creds.clientPrivateKey);
      expect(a.clientPublicKey, creds.clientPublicKey);
      expect(a.clientId, "client-1");
      expect(a.devicePublicKey, [1, 2, 3, 0xAB]);
      expect(a.deviceId, "AA:BB:CC");
    }

    test("round-trips through JSON", () {
      final json = creds.toJson();
      expect(json["devicePublicKey"], "010203ab");
      expectSame(HapCredentials.fromJson(json));
    });

    test("round-trips through its string form", () {
      final s = creds.serialize();
      expect(s.split("|").length, 5);
      expectSame(HapCredentials.deserialize(s));
      expect(creds.toString(), contains("client-1"));
    });

    test("rejects malformed input", () {
      expect(() => HapCredentials.deserialize("a|b"), throwsFormatException);
      expect(
        () => HapCredentials.deserialize("abc|00|id|00|dev"),
        throwsFormatException,
      );
    });
  });

  group("AirPlayFeatures", () {
    test("parses the two-word hex form", () {
      final f = AirPlayFeatures.parse("0x5A7FFFF7,0x1E");
      expect(f.rawValue, (0x1E << 32) | 0x5A7FFFF7);
      expect(f.supportsVideoV1, isTrue);
      expect(f.supportsPhoto, isTrue);
      expect(f.supportsHLS, isTrue);
      expect(f.supportsScreen, isTrue);
      expect(f.supportsAudio, isTrue);
      expect(f.supportsLegacyPairing, isTrue);
      expect(f.supportsVideo, isTrue);
      expect(f.isV2Protocol, isFalse);
      expect(f.toString(), contains("video=true"));
    });

    test("bit-specific flags", () {
      expect(const AirPlayFeatures(1 << 49).supportsVideoV2, isTrue);
      expect(const AirPlayFeatures(1 << 49).supportsVideo, isTrue);
      expect(const AirPlayFeatures(1 << 43).supportsSystemPairing, isTrue);
      expect(const AirPlayFeatures(1 << 43).requiresHapPairing, isTrue);
      expect(const AirPlayFeatures(1 << 43).supportsTransientPairing, isTrue);
      expect(const AirPlayFeatures(1 << 46).requiresHapPairing, isTrue);
      expect(const AirPlayFeatures(1 << 46).supportsTransientPairing, isFalse);
      expect(const AirPlayFeatures(1 << 48).supportsCoreUtilsPairing, isTrue);
      expect(const AirPlayFeatures(1 << 48).isV2Protocol, isTrue);
      expect(const AirPlayFeatures(0).supportsVideo, isFalse);
      expect(const AirPlayFeatures(0).requiresHapPairing, isFalse);
    });

    test("single word, empty and garbage values", () {
      expect(AirPlayFeatures.parse("0x1").rawValue, 1);
      expect(AirPlayFeatures.parse("ff").rawValue, 255);
      expect(AirPlayFeatures.parse("0x").rawValue, 0);
      expect(AirPlayFeatures.parse("").rawValue, 0);
      expect(AirPlayFeatures.parse("zzz").rawValue, 0);
    });
  });
}
