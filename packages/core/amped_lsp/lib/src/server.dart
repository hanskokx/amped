import "dart:async";

import "json_rpc.dart";
import "line_index.dart";

/// A language server over a pair of byte streams: the session of the
/// protocol, and documents synchronized in full. A language says what it can
/// do in [capabilities], answers in [request] and publishes what is wrong from
/// [analyze].
abstract class LspServer {
  /// The name told to the client.
  String get name;

  Map<String, Object?> get capabilities;

  /// The open documents, by URI.
  final Map<String, LspDocument> documents = {};

  /// The URIs a diagnostics list was last published for.
  final Set<String> _published = {};

  late void Function(Map<String, Object?> message) _send;
  bool _initialized = false;
  bool _shutdown = false;

  /// Answers a request for [method], or [unknown].
  Object? request(String method, Map<String, Object?> params);

  /// The diagnostics of the open documents, by URI. Every open document has
  /// an entry, empty when nothing is wrong.
  Map<String, List<Map<String, Object?>>> analyze();

  /// Told of a document that was opened or changed, before [analyze].
  void opened(LspDocument document) {}

  /// Told of a document that was closed, before [analyze].
  void closed(LspDocument document) {}

  /// The answer of [request] for a method the server has not got.
  static final Object unknown = Object();

  /// The open document a request is about, or null.
  LspDocument? documentOf(Map<String, Object?> params) =>
      documents[(params["textDocument"]! as Map)["uri"]! as String];

  /// The open document of a request and the offset of its position.
  (LspDocument, int)? positionOf(Map<String, Object?> params) {
    final document = documentOf(params);
    if (document == null) return null;
    final position = params["position"] as Map?;
    final offset = position == null
        ? 0
        : LineIndex(document.text).offsetOf(
            position["line"]! as int,
            position["character"]! as int,
          );
    return (document, offset);
  }

  /// Serves [input] until the client says `exit` or the stream ends, writing
  /// replies to [output]. Returns the exit code the executable ends with: 0
  /// after `shutdown` and `exit`, 1 otherwise.
  Future<int> serve(
    Stream<List<int>> input,
    void Function(List<int> bytes) output,
  ) async {
    _send = (message) => output(frameMessage(message));
    await for (final frame in readFrames(
      input,
      onMalformed: (problem) => _send({
        "jsonrpc": "2.0",
        "id": null,
        "error": {"code": -32700, "message": "Parse error: $problem"},
      }),
    )) {
      if (frame is! Map<String, Object?>) {
        _send({
          "jsonrpc": "2.0",
          "id": null,
          "error": {"code": -32600, "message": "Invalid request"},
        });
        continue;
      }
      if (frame["method"] == "exit") return _shutdown ? 0 : 1;
      handle(frame);
    }
    return 1;
  }

  /// Handles one decoded message. Replies and notifications go to the output
  /// [serve] was given; only usable inside it.
  void handle(Map<String, Object?> message) {
    final method = message["method"];
    final id = message["id"];
    if (method is! String) return; // A response to nothing we asked.
    final params = (message["params"] as Map?)?.cast<String, Object?>() ?? {};
    final isRequest = message.containsKey("id");
    try {
      if (!_initialized && method != "initialize") {
        if (isRequest) _error(id, -32002, "Server not initialized");
        return;
      }
      if (_shutdown && isRequest) {
        _error(id, -32600, "Server is shut down");
        return;
      }
      final result = _dispatch(method, params, isRequest);
      if (isRequest) {
        if (identical(result, unknown)) {
          _error(id, -32601, "Method not found: $method");
        } else {
          _send({"jsonrpc": "2.0", "id": id, "result": result});
        }
      }
    } on Object catch (error) {
      if (isRequest) _error(id, -32603, "Internal error: $error");
    }
  }

  Object? _dispatch(String method, Map<String, Object?> params, bool asked) {
    switch (method) {
      case "initialize":
        _initialized = true;
        return {
          "capabilities": {
            "textDocumentSync": {"openClose": true, "change": 1},
            ...capabilities,
          },
          "serverInfo": {"name": name},
        };
      case "initialized":
        return null;
      case "shutdown":
        _shutdown = true;
        return null;
      case "textDocument/didOpen":
        final doc = params["textDocument"]! as Map;
        _open(doc["uri"]! as String, doc["text"]! as String);
        return null;
      case "textDocument/didChange":
        final uri = (params["textDocument"]! as Map)["uri"]! as String;
        final changes = params["contentChanges"]! as List;
        if (changes.isNotEmpty) {
          _open(uri, (changes.last as Map)["text"]! as String);
        }
        return null;
      case "textDocument/didClose":
        final uri = (params["textDocument"]! as Map)["uri"]! as String;
        final document = documents.remove(uri);
        if (document != null) closed(document);
        _publish(uri, const []);
        _published.remove(uri);
        _publishAll();
        return null;
      default:
        // A notification the server does not know is ignored, as is any
        // protocol housekeeping ($/cancelRequest, workspace changes).
        if (!asked || method.startsWith(r"$/")) return null;
        return request(method, params);
    }
  }

  void _open(String uri, String text) {
    final document = LspDocument(uri, text);
    documents[uri] = document;
    opened(document);
    _publishAll();
  }

  void _publishAll() {
    final found = analyze();
    for (final uri in {..._published, ...found.keys}) {
      _publish(uri, found[uri] ?? const []);
    }
    _published
      ..clear()
      ..addAll(found.keys);
  }

  void _publish(String uri, List<Map<String, Object?>> diagnostics) => _send({
    "jsonrpc": "2.0",
    "method": "textDocument/publishDiagnostics",
    "params": {"uri": uri, "diagnostics": diagnostics},
  });

  void _error(Object? id, int code, String message) => _send({
    "jsonrpc": "2.0",
    "id": id,
    "error": {"code": code, "message": message},
  });
}

/// A document the client has open.
class LspDocument {
  LspDocument(this.uri, this.text);

  final String uri;
  final String text;

  /// The file the document is of.
  String get path => Uri.parse(uri).toFilePath();
}
