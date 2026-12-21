/// SubjectPublicKeyInfo (SPKI) extraction and fingerprinting for FCast
/// certificate pinning.
///
/// FCast receivers advertise an SPKI fingerprint in their mDNS TXT
/// record (the `fp` key: standard base64, with padding, of the SHA-256
/// hash of the DER-encoded SPKI). Senders pin against it instead of a
/// certificate authority chain — a receiver's self-signed certificate
/// keeps its identity as long as its key does.
library;

import "dart:convert";
import "dart:typed_data";

import "package:crypto/crypto.dart";

import "../../core/cast_device.dart";
import "../../core/cast_exceptions.dart";

/// Extracts the DER-encoded SubjectPublicKeyInfo from a DER-encoded
/// [certificate].
///
/// Mirrors the reference implementation's walk: Certificate →
/// TBSCertificate → (optional version) → serialNumber → signature →
/// issuer → validity → subject → subjectPublicKeyInfo. Indefinite,
/// non-minimal, or oversized lengths are rejected exactly as the Rust
/// walker rejects them — a certificate that parsed differently here
/// than there would silently break the pin.
///
/// Throws a [ProtocolException] when [certificate] is not a DER
/// certificate with that structure.
Uint8List extractSubjectPublicKeyInfo(Uint8List certificate) {
  final cursor = _DerCursor(certificate);
  cursor.readHeader(0x30, "Certificate");
  cursor.readHeader(0x30, "TBSCertificate");
  // The version is an explicit [0] tag and absent in v1 certificates.
  if (cursor.position < cursor.buffer.length &&
      cursor.buffer[cursor.position] == 0xa0) {
    cursor.skip(0xa0, "version");
  }
  cursor.skip(0x02, "serialNumber");
  cursor.skip(0x30, "signature");
  cursor.skip(0x30, "issuer");
  cursor.skip(0x30, "validity");
  cursor.skip(0x30, "subject");
  final start = cursor.position;
  final length = cursor.readHeader(0x30, "subjectPublicKeyInfo");
  return Uint8List.sublistView(certificate, start, cursor.position + length);
}

/// Computes the FCast fingerprint of a DER-encoded [certificate]: the
/// standard base64 (with padding) of the SHA-256 hash of its
/// SubjectPublicKeyInfo.
String computeSpkiFingerprint(Uint8List certificate) => base64.encode(
  sha256.convert(extractSubjectPublicKeyInfo(certificate)).bytes,
);

/// A cursor over DER bytes that reads tag+length headers strictly.
class _DerCursor {
  _DerCursor(this.buffer);

  /// The bytes being walked.
  final Uint8List buffer;

  /// The current read position.
  int get position => _pos;
  int _pos = 0;

  /// Reads a tag+length header expecting [tag], leaving the cursor at
  /// the content start and returning the content length.
  ///
  /// [what] names the element in error messages.
  int readHeader(int tag, String what) {
    if (_pos >= buffer.length) {
      throw ProtocolException(
        "FCast certificate: $what truncated tag",
        CastProtocol.fcast,
      );
    }
    final actualTag = buffer[_pos++];
    if (actualTag & 0x1f == 0x1f) {
      throw ProtocolException(
        "FCast certificate: $what high tag number form",
        CastProtocol.fcast,
      );
    }
    if (actualTag != tag) {
      throw ProtocolException(
        "FCast certificate: $what expected tag "
        "0x${tag.toRadixString(16)}, got 0x${actualTag.toRadixString(16)}",
        CastProtocol.fcast,
      );
    }
    if (_pos >= buffer.length) {
      throw ProtocolException(
        "FCast certificate: $what truncated length",
        CastProtocol.fcast,
      );
    }
    final first = buffer[_pos++];
    final int length;
    if (first <= 0x7f) {
      length = first;
    } else if (first == 0x80) {
      throw ProtocolException(
        "FCast certificate: $what indefinite length",
        CastProtocol.fcast,
      );
    } else {
      final numBytes = first & 0x7f;
      if (numBytes > 4) {
        throw ProtocolException(
          "FCast certificate: $what length over 4 bytes",
          CastProtocol.fcast,
        );
      }
      var accumulated = 0;
      for (var i = 0; i < numBytes; i++) {
        if (_pos >= buffer.length) {
          throw ProtocolException(
            "FCast certificate: $what truncated length bytes",
            CastProtocol.fcast,
          );
        }
        final byte = buffer[_pos++];
        if (i == 0 && byte == 0) {
          throw ProtocolException(
            "FCast certificate: $what non-minimal length",
            CastProtocol.fcast,
          );
        }
        accumulated = (accumulated << 8) | byte;
      }
      if (accumulated < 0x80) {
        throw ProtocolException(
          "FCast certificate: $what non-minimal long-form length",
          CastProtocol.fcast,
        );
      }
      length = accumulated;
    }
    if (length > buffer.length - _pos) {
      throw ProtocolException(
        "FCast certificate: $what truncated content",
        CastProtocol.fcast,
      );
    }
    return length;
  }

  /// Skips the element with tag [tag].
  void skip(int tag, String what) {
    // Not `_pos += readHeader(...)`: Dart reads the left-hand side of
    // `+=` before evaluating the right, so the compound form would add
    // the content length to the pre-header position and lose the two
    // header bytes readHeader just consumed.
    final length = readHeader(tag, what);
    _pos += length;
  }
}
