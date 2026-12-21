import "dart:convert";
import "dart:typed_data";

import "cur_codec.dart";
import "cursor_limits.dart";
import "cursor_model.dart";
import "cursor_read.dart";

const int _defaultJiffies = 10;
const int _flagIcon = 1;
const int _flagSequence = 2;

String _id(Uint8List bytes, int at) =>
    String.fromCharCodes(bytes.sublist(at, at + 4));

/// One RIFF chunk: where its data starts and how long it is.
typedef _Chunk = ({String id, int start, int length});

/// The chunks laid end to end between [from] and [to], each padded to an even
/// length. Throws a [CursorFailure] when one runs past [to].
List<_Chunk> _chunks(Uint8List bytes, int from, int to) {
  final data = ByteData.sublistView(bytes);
  final chunks = <_Chunk>[];
  var at = from;
  while (at + 8 <= to) {
    final length = data.getUint32(at + 4, Endian.little);
    final start = at + 8;
    if (start + length > to) {
      throw const CursorFailure(CursorProblem.truncated);
    }
    chunks.add((id: _id(bytes, at), start: start, length: length));
    at = start + length + (length & 1);
  }
  return chunks;
}

/// Reads an animated `.ani` file (RIFF `ACON`): frames, the order they play
/// in and each step's time. Frames must be `.cur` data, as in every cursor
/// made for Windows. Never throws.
CursorRead<AnimatedCursor> readAni(Uint8List bytes) {
  try {
    if (bytes.length > CursorLimits.maxFileBytes) {
      return const CursorReadFailed(CursorProblem.tooLarge);
    }
    return CursorReadSucceeded(_readAni(bytes));
  } on CursorFailure catch (failure) {
    return CursorReadFailed(failure.problem);
  } on Object {
    return const CursorReadFailed(CursorProblem.malformed);
  }
}

AnimatedCursor _readAni(Uint8List bytes) {
  if (bytes.length < 12 || _id(bytes, 0) != "RIFF" || _id(bytes, 8) != "ACON") {
    throw const CursorFailure(CursorProblem.notACursor);
  }
  final data = ByteData.sublistView(bytes);
  final declared = data.getUint32(4, Endian.little) + 8;
  if (declared < 12) throw const CursorFailure(CursorProblem.malformed);
  final end = declared < bytes.length ? declared : bytes.length;

  int? frameCount;
  var defaultJiffies = _defaultJiffies;
  var hasSequenceFlag = false;
  List<int>? rates;
  List<int>? sequence;
  final frameBytes = <Uint8List>[];
  String? title;
  String? author;

  for (final chunk in _chunks(bytes, 12, end)) {
    switch (chunk.id) {
      case "anih":
        if (chunk.length < 36) {
          throw const CursorFailure(CursorProblem.malformed);
        }
        frameCount = data.getUint32(chunk.start + 4, Endian.little);
        final rate = data.getUint32(chunk.start + 28, Endian.little);
        if (rate != 0) defaultJiffies = rate;
        final flags = data.getUint32(chunk.start + 32, Endian.little);
        if (flags & _flagIcon == 0) {
          throw const CursorFailure(CursorProblem.unsupported);
        }
        hasSequenceFlag = flags & _flagSequence != 0;
        if (frameCount > CursorLimits.maxFrames ||
            data.getUint32(chunk.start + 8, Endian.little) >
                CursorLimits.maxSteps) {
          throw const CursorFailure(CursorProblem.tooManyFrames);
        }
      case "rate":
        rates = _words(data, chunk);
      case "seq ":
        sequence = _words(data, chunk);
      case "LIST":
        if (chunk.length < 4) break;
        final type = _id(bytes, chunk.start);
        final inner = _chunks(
          bytes,
          chunk.start + 4,
          chunk.start + chunk.length,
        );
        for (final item in inner) {
          if (type == "fram" && item.id == "icon") {
            if (frameBytes.length >= CursorLimits.maxFrames) {
              throw const CursorFailure(CursorProblem.tooManyFrames);
            }
            frameBytes.add(
              Uint8List.sublistView(
                bytes,
                item.start,
                item.start + item.length,
              ),
            );
          } else if (type == "INFO" && item.id == "INAM") {
            title = _text(bytes, item);
          } else if (type == "INFO" && item.id == "IART") {
            author = _text(bytes, item);
          }
        }
    }
  }

  if (frameCount == null || frameBytes.isEmpty) {
    throw const CursorFailure(CursorProblem.malformed);
  }
  final budget = PixelBudget();
  final frames = [for (final raw in frameBytes) readCurFrame(raw, budget)];

  final order = hasSequenceFlag && sequence != null
      ? sequence
      : [for (var i = 0; i < frames.length; i++) i];
  if (order.isEmpty || order.length > CursorLimits.maxSteps) {
    throw const CursorFailure(CursorProblem.malformed);
  }
  final steps = <CursorStep>[];
  for (var i = 0; i < order.length; i++) {
    if (order[i] >= frames.length) {
      throw const CursorFailure(CursorProblem.malformed);
    }
    steps.add(
      CursorStep(
        order[i],
        rates != null && i < rates.length ? rates[i] : defaultJiffies,
      ),
    );
  }
  return AnimatedCursor(
    frames: frames,
    steps: steps,
    title: title,
    author: author,
  );
}

List<int> _words(ByteData data, _Chunk chunk) {
  final count = chunk.length ~/ 4;
  if (count > CursorLimits.maxSteps) {
    throw const CursorFailure(CursorProblem.tooManyFrames);
  }
  return [
    for (var i = 0; i < count; i++)
      data.getUint32(chunk.start + i * 4, Endian.little),
  ];
}

String? _text(Uint8List bytes, _Chunk chunk) {
  var end = chunk.start + chunk.length;
  while (end > chunk.start && bytes[end - 1] == 0) {
    end--;
  }
  if (end == chunk.start) return null;
  return latin1.decode(bytes.sublist(chunk.start, end));
}

/// Writes [cursor] as an `.ani` file. Frames are `.cur` data in [encoding].
/// The sequence chunk is left out when the steps are the frames in order.
Uint8List writeAni(
  AnimatedCursor cursor, {
  CurEncoding encoding = CurEncoding.bmp,
}) {
  final body = BytesBuilder();
  void u32(BytesBuilder to, int value) => to.add(
    (ByteData(4)..setUint32(0, value, Endian.little)).buffer.asUint8List(),
  );
  void chunk(BytesBuilder to, String id, List<int> content) {
    to.add(latin1.encode(id));
    u32(to, content.length);
    to.add(content);
    if (content.length.isOdd) to.addByte(0);
  }

  Uint8List words(Iterable<int> values) {
    final b = BytesBuilder();
    for (final v in values) {
      u32(b, v);
    }
    return b.toBytes();
  }

  List<int> text(String value) => [
    for (final unit in value.codeUnits) unit < 256 ? unit : 0x3F,
    0,
  ];

  body.add(latin1.encode("ACON"));

  if (cursor.title != null || cursor.author != null) {
    final info = BytesBuilder()..add(latin1.encode("INFO"));
    if (cursor.title != null) chunk(info, "INAM", text(cursor.title!));
    if (cursor.author != null) chunk(info, "IART", text(cursor.author!));
    chunk(body, "LIST", info.toBytes());
  }

  final largest = cursor.frames.first.largest;
  final inOrder = cursor.isInOrder;
  final anih = BytesBuilder();
  u32(anih, 36);
  u32(anih, cursor.frames.length);
  u32(anih, cursor.steps.length);
  u32(anih, largest.width);
  u32(anih, largest.height);
  u32(anih, 32);
  u32(anih, 1);
  u32(anih, cursor.steps.first.jiffies);
  u32(anih, _flagIcon | (inOrder ? 0 : _flagSequence));
  chunk(body, "anih", anih.toBytes());

  chunk(body, "rate", words(cursor.steps.map((s) => s.jiffies)));
  if (!inOrder) chunk(body, "seq ", words(cursor.steps.map((s) => s.frame)));

  final fram = BytesBuilder()..add(latin1.encode("fram"));
  for (final frame in cursor.frames) {
    chunk(fram, "icon", writeCur(frame, encoding: encoding));
  }
  chunk(body, "LIST", fram.toBytes());

  final content = body.toBytes();
  final out = BytesBuilder()..add(latin1.encode("RIFF"));
  u32(out, content.length);
  out.add(content);
  return out.toBytes();
}
