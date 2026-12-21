/// FCast wire framing: the 5-byte packet header, opcodes, and an
/// incremental frame decoder.
///
/// Every FCast packet is a little-endian uint32 giving the size of
/// opcode + body, followed by the opcode byte, followed by the body.
library;

import "dart:convert";
import "dart:typed_data";

import "../../core/cast_device.dart";
import "../../core/cast_exceptions.dart";

/// The maximum size of an FCast v4 packet (opcode + body) in bytes.
const int fcastMaxPacketSize = 512 * 1024;

/// The JSON body both peers exchange in their [FcastOpcode.version]
/// packet right after the TCP connect.
const String fcastVersion4Body = '{"version":4}';

/// Opcodes defined by the FCast protocol.
enum FcastOpcode {
  /// Version negotiation; the body is a JSON object like
  /// `{"version":4}`.
  version(11),

  /// Keep-alive request with an empty body.
  ping(12),

  /// Answer to a [ping], with an empty body.
  pong(13),

  /// A FlatBuffers-encoded v4 `Packet`; see `fcast_schema.dart`.
  flatbuf(20),

  /// A companion resource chunk. This implementation does not use
  /// companion resources, so these packets are ignored.
  resource(21);

  const FcastOpcode(this.value);

  /// The wire value of this opcode.
  final int value;

  /// The opcode with the given wire [value], or null when unknown.
  static FcastOpcode? fromValue(int value) {
    for (final opcode in values) {
      if (opcode.value == value) return opcode;
    }
    return null;
  }
}

/// One decoded FCast packet.
class FcastPacket {
  const FcastPacket(this.opcode, [this.body]);

  /// The packet opcode.
  final FcastOpcode opcode;

  /// The packet body, excluding the opcode byte. Empty for opcodes that
  /// carry no body (ping, pong).
  final Uint8List? body;
}

/// Encodes one FCast packet: a 5-byte header followed by [body].
///
/// The header holds the size of opcode + body as a little-endian
/// uint32, then the opcode byte.
Uint8List buildFcastFrame(FcastOpcode opcode, [Uint8List? body]) {
  final bodyBytes = body ?? Uint8List(0);
  final frame = Uint8List(5 + bodyBytes.length);
  final header = ByteData.sublistView(frame);
  header.setUint32(0, 1 + bodyBytes.length, Endian.little);
  header.setUint8(4, opcode.value);
  frame.setRange(5, frame.length, bodyBytes);
  return frame;
}

/// The Version{4} packet a sender sends right after the TCP connect.
Uint8List buildFcastVersionPacket() => buildFcastFrame(
  FcastOpcode.version,
  Uint8List.fromList(utf8.encode(fcastVersion4Body)),
);

/// Incremental decoder for the FCast framing.
///
/// Feed socket chunks with [add]; it returns every packet that became
/// complete. Throws a [ProtocolException] on a size field of zero, a
/// size above [fcastMaxPacketSize], or an unknown opcode — the
/// reference implementation disconnects on any of these, and so do we.
class FcastFrameDecoder {
  final BytesBuilder _buffer = BytesBuilder(copy: false);

  /// Adds [chunk] and returns the packets now complete, possibly none.
  List<FcastPacket> add(Uint8List chunk) {
    _buffer.add(chunk);
    final view = _buffer.toBytes();
    final packets = <FcastPacket>[];
    var offset = 0;
    while (true) {
      if (view.length - offset < 4) break;
      final size = ByteData.sublistView(view, offset, offset + 4).getUint32(
        0,
        Endian.little,
      );
      if (size > fcastMaxPacketSize) {
        throw ProtocolException(
          "FCast packet size $size exceeds the $fcastMaxPacketSize-byte "
          "limit",
          CastProtocol.fcast,
        );
      }
      if (size == 0) {
        throw ProtocolException(
          "FCast packet size 0 leaves no room for an opcode",
          CastProtocol.fcast,
        );
      }
      if (view.length - offset < 4 + size) break;
      final opcodeValue = view[offset + 4];
      final opcode = FcastOpcode.fromValue(opcodeValue);
      if (opcode == null) {
        throw ProtocolException(
          "FCast unknown opcode $opcodeValue",
          CastProtocol.fcast,
        );
      }
      packets.add(
        FcastPacket(
          opcode,
          Uint8List.sublistView(view, offset + 5, offset + 4 + size),
        ),
      );
      offset += 4 + size;
    }
    if (offset > 0) {
      _buffer.clear();
      if (offset < view.length) {
        _buffer.add(Uint8List.sublistView(view, offset));
      }
    }
    return packets;
  }
}
