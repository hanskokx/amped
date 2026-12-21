import "dart:convert";
import "dart:typed_data";

import "package:crypto/crypto.dart";
import "package:dart_cast/dart_cast.dart";
import "package:dart_cast/src/protocols/fcast/spki.dart";
import "package:test/test.dart";

/// Encodes one DER TLV with [tag] and [content].
Uint8List _der(int tag, List<int> content) {
  final length = content.length;
  final Uint8List lengthBytes;
  if (length < 0x80) {
    lengthBytes = Uint8List.fromList([length]);
  } else if (length < 0x100) {
    lengthBytes = Uint8List.fromList([0x81, length]);
  } else if (length < 0x10000) {
    lengthBytes = Uint8List.fromList([
      0x82,
      length >> 8,
      length & 0xff,
    ]);
  } else {
    lengthBytes = Uint8List.fromList([
      0x83,
      length >> 16,
      (length >> 8) & 0xff,
      length & 0xff,
    ]);
  }
  return Uint8List.fromList([tag, ...lengthBytes, ...content]);
}

/// Builds a synthetic DER certificate whose SubjectPublicKeyInfo is [spki]
/// — a TLV the test chose, so extraction can be checked byte for byte.
///
/// [withVersion] toggles the optional v3 version field; v1 certificates
/// (the common case for self-signed receiver certs) omit it.
Uint8List _certificate({required Uint8List spki, bool withVersion = true}) {
  final tbs = <int>[
    if (withVersion) ..._der(0xa0, _der(0x02, [0x02, 0x01])),
    ..._der(0x02, [0x02, 0x01]), // serialNumber
    ..._der(0x30, []), // signature algorithm
    ..._der(0x30, []), // issuer
    ..._der(0x30, []), // validity
    ..._der(0x30, []), // subject
    ...spki,
  ];
  return _der(0x30, [
    ..._der(0x30, tbs),
    ..._der(0x30, []), // certificate signature algorithm
    ..._der(0x03, [0x00]), // certificate signature value
  ]);
}

void main() {
  // A plausible SPKI: SEQUENCE { AlgorithmIdentifier, BIT STRING }.
  final spki = _der(0x30, [
    ..._der(0x30, [
      ..._der(0x06, [
        0x2a,
        0x86,
        0x48,
        0xce,
        0x3d,
        0x02,
        0x01,
      ]), // id-ecPublicKey
      ..._der(0x30, [
        ..._der(0x06, [0x2a, 0x86, 0x48, 0xce, 0x38, 0x01, 0x03]), // prime256v1
      ]),
    ]),
    ..._der(0x03, [0x00, ...List.filled(65, 0x42)]),
  ]);

  group("extractSubjectPublicKeyInfo", () {
    test("isolates the SPKI TLV, header included", () {
      final cert = _certificate(spki: spki);
      expect(extractSubjectPublicKeyInfo(cert), equals(spki));
    });

    test("works for v1 certificates without the version field", () {
      final cert = _certificate(spki: spki, withVersion: false);
      expect(extractSubjectPublicKeyInfo(cert), equals(spki));
    });

    test("handles long-form SPKI lengths", () {
      final bigSpki = _der(0x30, [
        ..._der(0x06, [0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01]),
        ..._der(0x03, [0x00, ...List.filled(300, 0x77)]),
      ]);
      final cert = _certificate(spki: bigSpki);
      expect(extractSubjectPublicKeyInfo(cert), equals(bigSpki));
    });
  });

  group("computeSpkiFingerprint", () {
    test("is the standard base64 of the SPKI's SHA-256", () {
      final cert = _certificate(spki: spki);
      final expected = base64.encode(sha256.convert(spki).bytes);
      expect(computeSpkiFingerprint(cert), expected);
      // Standard base64 always carries padding and never URL characters.
      expect(expected, endsWith("="));
    });
  });

  group("malformed certificates are rejected", () {
    void expectProtocolError(List<int> bytes, String detail) {
      expect(
        () => extractSubjectPublicKeyInfo(Uint8List.fromList(bytes)),
        throwsA(
          isA<ProtocolException>()
              .having((e) => e.protocol, "protocol", CastProtocol.fcast)
              .having((e) => e.message, "message", contains(detail)),
        ),
      );
    }

    test("an empty buffer has no certificate tag", () {
      expectProtocolError([], "truncated tag");
    });

    test("a wrong outer tag is refused", () {
      expectProtocolError(_der(0x31, []), "expected tag 0x30");
    });

    test("a high tag number form is refused", () {
      expectProtocolError([0x3f, 0x00], "high tag number form");
    });

    test("an indefinite length is refused", () {
      expectProtocolError([0x30, 0x80], "indefinite length");
    });

    test("a non-minimal length is refused", () {
      expectProtocolError([0x30, 0x81, 0x00], "non-minimal length");
    });

    test("a length over four bytes is refused", () {
      expectProtocolError([0x30, 0x85], "length over 4 bytes");
    });

    test("content longer than declared is refused", () {
      expectProtocolError([0x30, 0x05, 0x01], "truncated content");
    });

    test("a missing TBSCertificate is refused", () {
      // Outer SEQUENCE with content that starts with something else.
      expectProtocolError([0x30, 0x03, 0x31, 0x01, 0x00], "TBSCertificate");
    });

    test("a certificate truncated mid-walk is refused", () {
      final cert = _certificate(spki: spki);
      expectProtocolError(cert.sublist(0, cert.length ~/ 2), "truncated");
    });
  });
}
