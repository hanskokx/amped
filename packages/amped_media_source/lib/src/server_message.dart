import "dart:convert";

/// What a server said was wrong, in its own words, from the [body] of an
/// error response: the message of a JSON error (`message`, `error`, `detail`,
/// `title` or the first of `errors`), or a short plain-text body as it is.
/// Null when it said nothing that reads as a message (nothing, markup, or a
/// whole page), and the caller says what it knows instead.
String? serverMessage(String body) {
  final text = body.trim();
  if (text.isEmpty) return null;
  if (text.startsWith("{") || text.startsWith("[")) {
    try {
      return _fromJson(jsonDecode(text));
    } on FormatException {
      return null;
    }
  }
  return _plain(text);
}

/// The message of the response [body], read up to the first few kilobytes: an
/// error answer is short, and a page that is not is not a message.
Future<String?> readServerMessage(Stream<List<int>> body) async {
  const limit = 4096;
  final bytes = <int>[];
  await for (final chunk in body) {
    bytes.addAll(chunk);
    if (bytes.length >= limit) break;
  }
  return serverMessage(utf8.decode(bytes, allowMalformed: true));
}

const _keys = ["message", "error_description", "error", "detail", "title"];

String? _fromJson(Object? json) {
  switch (json) {
    case final String text:
      return _plain(text.trim());
    case final List<dynamic> list:
      for (final item in list) {
        if (_fromJson(item) case final found?) return found;
      }
      return null;
    case final Map<String, dynamic> map:
      for (final key in _keys) {
        if (_fromJson(map[key]) case final found?) return found;
      }
      return _fromJson(map["errors"]);
    default:
      return null;
  }
}

String? _plain(String text) {
  if (text.isEmpty || text.startsWith("<") || text.length > 300) return null;
  return text.replaceAll(RegExp(r"\s+"), " ");
}
