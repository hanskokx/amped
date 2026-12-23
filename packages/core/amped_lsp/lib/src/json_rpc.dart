import "dart:async";
import "dart:convert";
import "dart:typed_data";

/// Reads the `Content-Length` framed JSON messages of the Language Server
/// Protocol from a byte stream.
///
/// A frame that is not valid is reported through [onMalformed] and skipped, so
/// one bad message does not end the session. The stream's end ends the
/// returned stream.
Stream<Object?> readFrames(
  Stream<List<int>> input, {
  void Function(String problem)? onMalformed,
}) async* {
  var buffer = Uint8List(0);
  await for (final chunk in input) {
    buffer = Uint8List.fromList([...buffer, ...chunk]);
    while (true) {
      final headerEnd = _indexOf(buffer, const [13, 10, 13, 10]);
      if (headerEnd < 0) break;
      final header = ascii.decode(
        buffer.sublist(0, headerEnd),
        allowInvalid: true,
      );
      final length = _contentLength(header);
      if (length == null) {
        onMalformed?.call("missing Content-Length");
        buffer = buffer.sublist(headerEnd + 4);
        continue;
      }
      final bodyStart = headerEnd + 4;
      if (buffer.length < bodyStart + length) break;
      final body = buffer.sublist(bodyStart, bodyStart + length);
      buffer = buffer.sublist(bodyStart + length);
      try {
        yield jsonDecode(utf8.decode(body));
      } on FormatException catch (error) {
        onMalformed?.call(error.message);
      }
    }
  }
}

/// The bytes of [message] as one framed LSP message.
List<int> frameMessage(Object? message) {
  final body = utf8.encode(jsonEncode(message));
  return [...ascii.encode("Content-Length: ${body.length}\r\n\r\n"), ...body];
}

int? _contentLength(String header) {
  for (final line in header.split("\r\n")) {
    final colon = line.indexOf(":");
    if (colon > 0 &&
        line.substring(0, colon).toLowerCase() == "content-length") {
      return int.tryParse(line.substring(colon + 1).trim());
    }
  }
  return null;
}

int _indexOf(List<int> bytes, List<int> pattern) {
  for (var i = 0; i + pattern.length <= bytes.length; i++) {
    var match = true;
    for (var j = 0; j < pattern.length; j++) {
      if (bytes[i + j] != pattern[j]) {
        match = false;
        break;
      }
    }
    if (match) return i;
  }
  return -1;
}
