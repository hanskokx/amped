import "dart:convert";
import "dart:typed_data";

import "package:dart_cast/dart_cast.dart";
import "package:dart_cast/src/protocols/fcast/fcast_framing.dart";
import "package:test/test.dart";

Uint8List _bytes(List<int> list) => Uint8List.fromList(list);

void main() {
  group("frame encoding", () {
    test("writes size of opcode + body, then the opcode byte", () {
      final frame = buildFcastFrame(FcastOpcode.flatbuf, _bytes([1, 2, 3]));
      expect(frame, hasLength(8));
      expect(
        ByteData.sublistView(frame).getUint32(0, Endian.little),
        4, // opcode + 3 body bytes
      );
      expect(frame[4], FcastOpcode.flatbuf.value);
      expect(frame.sublist(5), _bytes([1, 2, 3]));
    });

    test("an empty body still carries the opcode", () {
      final frame = buildFcastFrame(FcastOpcode.ping);
      expect(frame, _bytes([1, 0, 0, 0, FcastOpcode.ping.value]));
    });

    test("the Version{4} packet carries the JSON body", () {
      final frame = buildFcastVersionPacket();
      expect(
        ByteData.sublistView(frame).getUint32(0, Endian.little),
        1 + utf8.encode(fcastVersion4Body).length,
      );
      expect(frame[4], FcastOpcode.version.value);
      expect(
        utf8.decode(frame.sublist(5)),
        '{"version":4}',
      );
    });

    test("opcode wire values match the protocol", () {
      expect(FcastOpcode.version.value, 11);
      expect(FcastOpcode.ping.value, 12);
      expect(FcastOpcode.pong.value, 13);
      expect(FcastOpcode.flatbuf.value, 20);
      expect(FcastOpcode.resource.value, 21);
      expect(FcastOpcode.fromValue(20), FcastOpcode.flatbuf);
      expect(FcastOpcode.fromValue(99), isNull);
    });
  });

  group("frame decoding", () {
    test("round-trips every opcode", () {
      final decoder = FcastFrameDecoder();
      final packets = <FcastPacket>[];
      for (final opcode in FcastOpcode.values) {
        packets.addAll(
          decoder.add(buildFcastFrame(opcode, _bytes([opcode.value]))),
        );
      }
      expect(packets.map((p) => p.opcode), FcastOpcode.values);
      expect(packets.every((p) => p.body!.single == p.opcode.value), isTrue);
    });

    test("decodes several packets from one chunk", () {
      final decoder = FcastFrameDecoder();
      final chunk =
          BytesBuilder()
            ..add(buildFcastFrame(FcastOpcode.ping))
            ..add(buildFcastVersionPacket())
            ..add(buildFcastFrame(FcastOpcode.pong));
      final packets = decoder.add(chunk.toBytes());
      expect(packets.map((p) => p.opcode), [
        FcastOpcode.ping,
        FcastOpcode.version,
        FcastOpcode.pong,
      ]);
    });

    test("buffers a packet split across chunks", () {
      final decoder = FcastFrameDecoder();
      final frame = buildFcastFrame(
        FcastOpcode.flatbuf,
        _bytes(List.generate(100, (i) => i % 251)),
      );
      final found = <FcastPacket>[];
      for (final byte in frame) {
        found.addAll(decoder.add(_bytes([byte])));
      }
      expect(found, hasLength(1));
      expect(found.single.body, _bytes(List.generate(100, (i) => i % 251)));
    });

    test("keeps the tail after a full packet in the same chunk", () {
      final decoder = FcastFrameDecoder();
      final frameA = buildFcastFrame(FcastOpcode.ping);
      final frameB = buildFcastFrame(FcastOpcode.flatbuf, _bytes([1, 2, 3]));
      // One chunk ends with a complete packet followed by the start of
      // the next: the first decodes now, the tail waits for the next
      // feed instead of being dropped or re-decoded.
      final first = decoder.add(
        Uint8List.fromList([...frameA, ...frameB.sublist(0, 4)]),
      );
      expect(first.single.opcode, FcastOpcode.ping);
      final second = decoder.add(frameB.sublist(4));
      expect(second.single.opcode, FcastOpcode.flatbuf);
      expect(second.single.body, _bytes([1, 2, 3]));
    });

    test("holds a partial header until the size is complete", () {
      final decoder = FcastFrameDecoder();
      final frame = buildFcastFrame(FcastOpcode.pong);
      expect(decoder.add(Uint8List.sublistView(frame, 0, 3)), isEmpty);
      final packets = decoder.add(Uint8List.sublistView(frame, 3));
      expect(packets.single.opcode, FcastOpcode.pong);
      expect(packets.single.body, isEmpty);
    });

    test("body-less packets decode to an empty body, not null", () {
      final decoder = FcastFrameDecoder();
      final packets = decoder.add(buildFcastFrame(FcastOpcode.ping));
      expect(packets.single.body, isEmpty);
    });

    test("rejects a zero size field", () {
      final decoder = FcastFrameDecoder();
      expect(
        () => decoder.add(_bytes([0, 0, 0, 0, FcastOpcode.ping.value])),
        throwsA(
          isA<ProtocolException>()
              .having((e) => e.protocol, "protocol", CastProtocol.fcast)
              .having((e) => e.message, "message", contains("size 0")),
        ),
      );
    });

    test("rejects a size above the v4 packet limit", () {
      final decoder = FcastFrameDecoder();
      final header =
          ByteData(5)
            ..setUint32(0, fcastMaxPacketSize + 1, Endian.little)
            ..setUint8(4, FcastOpcode.flatbuf.value);
      expect(
        () => decoder.add(header.buffer.asUint8List()),
        throwsA(isA<ProtocolException>()),
      );
    });

    test("rejects an unknown opcode", () {
      final bad = _bytes([1, 0, 0, 0, 99]);
      expect(
        () => FcastFrameDecoder().add(bad),
        throwsA(
          isA<ProtocolException>().having(
            (e) => e.message,
            "message",
            contains("unknown opcode"),
          ),
        ),
      );
    });
  });
}
