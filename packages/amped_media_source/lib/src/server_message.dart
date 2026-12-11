import "dart:convert";
import "dart:io";

/// What a server said was wrong, in its own words, from the [body] of an
/// error response: the message of a JSON error (`message`, `error`, `detail`,
/// `title` or the first of `errors`), or a short plain-text or markup body as its words.
/// Null when it said nothing that reads as a message (nothing, or a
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

/// What to tell the user about a failed answer: the server's own [message]
/// when it gave one, else its status and reason, and what usually causes it.
///
/// [path] is the part of the address that was asked for (never its query,
/// which can hold a token); it says which request the server refused.
String failureText(
  int status,
  String? reason,
  String? message, {
  String? path,
}) {
  if (message != null) return message;
  final said = reason == null || reason.isEmpty ? "$status" : "$status $reason";
  final hint = switch (status) {
    400 =>
      " Check the address: its http or https, and its port. Behind a "
          "reverse proxy, the proxy may have refused the request.",
    404 => " Check the address; nothing is there.",
    >= 500 => " The server has a problem; try again later.",
    _ => "",
  };
  final to = path == null || path.isEmpty ? "" : " to $path";
  return "The server answered $said$to.$hint";
}

/// What went wrong in the failed [response]: what its server said in its own
/// words, or [failureText].
Future<String> failureOf(HttpClientResponse response, {String? path}) async =>
    failureText(
      response.statusCode,
      response.reasonPhrase,
      await readServerMessage(response),
      path: path,
    );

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
  if (text.startsWith("<")) return _markup(text);
  if (text.isEmpty || text.length > 300) return null;
  return text.replaceAll(RegExp(r"\s+"), " ");
}

/// The words of a short page of markup, such as a proxy's error page, which
/// is where the reason of a refusal ends up. Null for a long page.
String? _markup(String text) {
  if (text.length > 1500) return null;
  final words = text
      .replaceAll(
        RegExp(r"<(head|script|style)[^>]*>.*?</\1>", dotAll: true),
        " ",
      )
      .replaceAll(RegExp(r"<[^>]*>"), " ")
      .replaceAll("&amp;", "&")
      .replaceAll("&lt;", "<")
      .replaceAll("&gt;", ">")
      .replaceAll("&quot;", '"')
      .replaceAll("&#39;", "'")
      .replaceAll(RegExp(r"\s+"), " ")
      .trim();
  if (words.isEmpty || words.length > 300) return null;
  return words;
}
