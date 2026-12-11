import "dart:typed_data";

import "package:dart_cast/dart_cast.dart";
import "package:test/test.dart";

void main() {
  group("TLV8", () {
    test("encodes each item as its tag, length and value", () {
      final bytes = Tlv8.encode([
        (Tlv8.tagSeqNo, [1]),
        (Tlv8.tagMethod, [0]),
      ]);

      expect(bytes, [0x06, 1, 1, 0x00, 1, 0]);
    });

    test("encodes an empty value as a tag with no length", () {
      expect(Tlv8.encode([(Tlv8.tagFlags, const <int>[])]), [0x13, 0]);
    });

    test("splits a value of more than 255 bytes across entries", () {
      final value = List<int>.generate(300, (i) => i % 256);

      final bytes = Tlv8.encode([(Tlv8.tagPublicKey, value)]);

      expect(bytes.sublist(0, 2), [0x03, 255]);
      expect(bytes[2 + 255], 0x03);
      expect(bytes[2 + 255 + 1], 45);
      expect(bytes.length, 2 + 255 + 2 + 45);
    });

    test("decodes what it encoded, joining the split value", () {
      final value = List<int>.generate(600, (i) => (i * 7) % 256);
      final bytes = Tlv8.encodeMap({
        Tlv8.tagIdentifier: [65, 66],
        Tlv8.tagPublicKey: value,
      });

      final decoded = Tlv8.decode(bytes);

      expect(decoded[Tlv8.tagIdentifier], [65, 66]);
      expect(decoded[Tlv8.tagPublicKey], value);
    });

    test("keeps entries of the same tag apart when something sits between", () {
      final decoded = Tlv8.decode([0x01, 1, 9, 0x02, 1, 8, 0x01, 1, 7]);

      // The later entry replaces the earlier one: they are not consecutive.
      expect(decoded[0x01], [7]);
      expect(decoded[0x02], [8]);
    });

    test("decodes nothing from no data", () {
      expect(Tlv8.decode(const <int>[]), isEmpty);
    });

    test("refuses a tag with no length", () {
      expect(() => Tlv8.decode([0x01]), throwsFormatException);
    });

    test("refuses a value that runs past the data", () {
      expect(() => Tlv8.decode([0x01, 5, 1, 2]), throwsFormatException);
    });

    test("accepts any list of bytes", () {
      expect(Tlv8.decode(Uint8List.fromList([0x07, 1, 2])), {
        0x07: [2],
      });
    });
  });
}
