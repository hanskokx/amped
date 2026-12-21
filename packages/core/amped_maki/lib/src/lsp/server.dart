import "dart:async";

import "../compiler.dart";
import "../formatter.dart";
import "../language_service.dart";
import "../source_provider.dart";
import "json_rpc.dart";
import "overlay_sources.dart";

/// `makils`: a language server for MAKI scripts, speaking the Language Server
/// Protocol over a pair of byte streams.
///
/// It offers diagnostics (the compiler's own, for every problem it finds),
/// completion, hover, go to definition (an `#include` too), references, the
/// outline and formatting. Documents are synchronized in full. Includes are
/// read from [base] (the file system for the executable), searched in the
/// folders of `MAKI_INCLUDE` when [base] says so.
///
/// The class is free of `dart:io`: the executable hands it stdin and stdout.
class MakiLanguageServer {
  MakiLanguageServer(MakiSourceProvider base, {List<String>? includeFolders})
    : _sources = MakiOverlaySources(base, fallbackDirectories: includeFolders);

  final MakiOverlaySources _sources;
  final Map<String, _Document> _documents = {};

  /// The URIs a diagnostics list was last published for.
  final Set<String> _published = {};

  late void Function(Map<String, Object?> message) _send;
  bool _initialized = false;
  bool _shutdown = false;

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
        if (identical(result, _unknown)) {
          _error(id, -32601, "Method not found: $method");
        } else {
          _send({"jsonrpc": "2.0", "id": id, "result": result});
        }
      }
    } on Object catch (error) {
      if (isRequest) _error(id, -32603, "Internal error: $error");
    }
  }

  static final Object _unknown = Object();

  Object? _dispatch(String method, Map<String, Object?> params, bool request) {
    switch (method) {
      case "initialize":
        _initialized = true;
        return {
          "capabilities": {
            "textDocumentSync": {"openClose": true, "change": 1},
            "completionProvider": {
              "triggerCharacters": ["."],
            },
            "hoverProvider": true,
            "definitionProvider": true,
            "referencesProvider": true,
            "documentSymbolProvider": true,
            "documentFormattingProvider": true,
          },
          "serverInfo": {"name": "makils"},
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
        final document = _documents.remove(uri);
        if (document != null) _sources.close(document.path);
        _publish(uri, const []);
        _published.remove(uri);
        _analyzeAll();
        return null;
      case "textDocument/completion":
        return _completion(params);
      case "textDocument/hover":
        return _hover(params);
      case "textDocument/definition":
        return _definition(params);
      case "textDocument/references":
        return _references(params);
      case "textDocument/documentSymbol":
        return _symbols(params);
      case "textDocument/formatting":
        return _formatting(params);
      default:
        // A notification the server does not know is ignored, as is any
        // protocol housekeeping ($/cancelRequest, workspace changes).
        return request && !method.startsWith(r"$/") ? _unknown : null;
    }
  }

  // --- Documents ---------------------------------------------------------

  void _open(String uri, String text) {
    final path = Uri.parse(uri).toFilePath();
    _documents[uri] = _Document(uri, path, text);
    _sources.open(path, text);
    _analyzeAll();
  }

  /// Compiles every open script and publishes what it found. A change to one
  /// file can break a script that includes it, so all are looked at.
  void _analyzeAll() {
    final found = <String, List<Map<String, Object?>>>{};
    for (final document in _documents.values) {
      found.putIfAbsent(document.uri, () => []);
      if (!document.path.toLowerCase().endsWith(".m")) continue;
      final compilation = analyzeMaki(_sources, document.path);
      for (final d in compilation.diagnostics) {
        final target = _uriOfPath(d.path) ?? document.uri;
        final text = (_documents[target] ?? document).text;
        found
            .putIfAbsent(target, () => [])
            .add(_diagnostic(d, _LineIndex(text)));
      }
    }
    for (final uri in {..._published, ...found.keys}) {
      _publish(uri, _dedupe(found[uri] ?? const []));
    }
    _published
      ..clear()
      ..addAll(found.keys);
  }

  String? _uriOfPath(String? path) {
    if (path == null) return null;
    final key = _sources.key(path);
    for (final document in _documents.values) {
      if (_sources.key(document.path) == key) return document.uri;
    }
    return Uri.file(path).toString();
  }

  List<Map<String, Object?>> _dedupe(List<Map<String, Object?>> all) {
    final seen = <String>{};
    return [
      for (final d in all)
        if (seen.add(d.toString())) d,
    ];
  }

  Map<String, Object?> _diagnostic(MakiDiagnostic d, _LineIndex index) {
    final line = (d.line ?? 1) - 1;
    final column = (d.column ?? 1) - 1;
    return {
      "range": {
        "start": {"line": line, "character": column},
        "end": {"line": line, "character": column + (d.length ?? 1)},
      },
      "severity": d.severity == MakiSeverity.error ? 1 : 2,
      "source": "makils",
      "message": d.message,
    };
  }

  void _publish(String uri, List<Map<String, Object?>> diagnostics) => _send({
    "jsonrpc": "2.0",
    "method": "textDocument/publishDiagnostics",
    "params": {"uri": uri, "diagnostics": diagnostics},
  });

  // --- Requests ----------------------------------------------------------

  /// The service for the document of a request and the offset of its
  /// position, or null when the document is not open.
  (_Document, MakiLanguageService, int)? _at(Map<String, Object?> params) {
    final uri = (params["textDocument"]! as Map)["uri"]! as String;
    final document = _documents[uri];
    if (document == null) return null;
    final service = MakiLanguageService(_sources, document.path);
    final position = params["position"] as Map?;
    final offset = position == null
        ? 0
        : _LineIndex(document.text).offsetOf(
            position["line"]! as int,
            position["character"]! as int,
          );
    return (document, service, offset);
  }

  Object? _completion(Map<String, Object?> params) {
    final at = _at(params);
    if (at == null) return null;
    final (document, service, offset) = at;
    return {
      "isIncomplete": false,
      "items": [
        for (final c in service.completionsAt(document.path, offset))
          {
            "label": c.label,
            "kind": _completionKind(c.kind),
            if (c.detail.isNotEmpty) "detail": c.detail,
            if (c.insertText != c.label) "insertText": c.insertText,
          },
      ],
    };
  }

  Object? _hover(Map<String, Object?> params) {
    final at = _at(params);
    if (at == null) return null;
    final (document, service, offset) = at;
    final hover = service.hoverAt(document.path, offset);
    if (hover == null) return null;
    final index = _LineIndex(document.text);
    return {
      "contents": {"kind": "plaintext", "value": hover.text},
      "range": index.range(hover.offset, hover.length),
    };
  }

  Object? _definition(Map<String, Object?> params) {
    final at = _at(params);
    if (at == null) return null;
    final (document, service, offset) = at;
    final found = service.definitionAt(document.path, offset);
    return found == null ? null : _location(found);
  }

  Object? _references(Map<String, Object?> params) {
    final at = _at(params);
    if (at == null) return null;
    final (document, service, offset) = at;
    final include =
        (params["context"] as Map?)?["includeDeclaration"] as bool? ?? true;
    final declaration = service.definitionAt(document.path, offset);
    return [
      for (final l in service.referencesTo(document.path, offset))
        if (include ||
            declaration == null ||
            l.path != declaration.path ||
            l.offset != declaration.offset)
          _location(l),
    ];
  }

  Object? _symbols(Map<String, Object?> params) {
    final at = _at(params);
    if (at == null) return null;
    final (document, service, _) = at;
    final index = _LineIndex(document.text);
    return [
      for (final s in service.outline(document.path))
        {
          "name": s.name,
          "detail": s.detail,
          "kind": _symbolKind(s.kind),
          "range": index.range(s.offset, s.length),
          "selectionRange": index.range(s.offset, s.length),
        },
    ];
  }

  Object? _formatting(Map<String, Object?> params) {
    final uri = (params["textDocument"]! as Map)["uri"]! as String;
    final document = _documents[uri];
    if (document == null) return null;
    final formatted = formatMaki(document.text);
    if (formatted == document.text) return const [];
    return [
      {
        "range": _LineIndex(document.text).range(0, document.text.length),
        "newText": formatted,
      },
    ];
  }

  Map<String, Object?> _location(MakiLocation l) {
    final uri = _uriOfPath(l.path)!;
    final text = _documents[uri]?.text ?? _sources.read(l.path) ?? "";
    return {"uri": uri, "range": _LineIndex(text).range(l.offset, l.length)};
  }

  void _error(Object? id, int code, String message) => _send({
    "jsonrpc": "2.0",
    "id": id,
    "error": {"code": code, "message": message},
  });
}

int _completionKind(MakiCompletionKind kind) => switch (kind) {
  MakiCompletionKind.keyword => 14,
  MakiCompletionKind.type => 25,
  MakiCompletionKind.className => 7,
  MakiCompletionKind.variable => 6,
  MakiCompletionKind.function => 3,
  MakiCompletionKind.member => 2,
  MakiCompletionKind.event => 23,
  MakiCompletionKind.define => 21,
};

int _symbolKind(MakiSymbolKind kind) => switch (kind) {
  MakiSymbolKind.global => 13,
  MakiSymbolKind.function => 12,
  MakiSymbolKind.handler => 6,
  MakiSymbolKind.classAlias => 5,
  MakiSymbolKind.define => 14,
  MakiSymbolKind.parameter || MakiSymbolKind.local => 13,
};

class _Document {
  _Document(this.uri, this.path, this.text);

  final String uri;
  final String path;
  final String text;
}

/// Converts between offsets and LSP positions (line and UTF-16 column, both
/// from 0), which is what Dart string offsets are.
class _LineIndex {
  _LineIndex(this.text) {
    starts.add(0);
    for (var i = text.indexOf("\n"); i >= 0; i = text.indexOf("\n", i + 1)) {
      starts.add(i + 1);
    }
  }

  final String text;
  final List<int> starts = [];

  int offsetOf(int line, int character) {
    if (line >= starts.length) return text.length;
    final end = line + 1 < starts.length ? starts[line + 1] - 1 : text.length;
    final offset = starts[line] + character;
    return offset > end ? end : offset;
  }

  Map<String, Object?> position(int offset) {
    var low = 0;
    var high = starts.length - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (starts[middle] > offset) {
        high = middle - 1;
      } else {
        low = middle;
      }
    }
    return {"line": low, "character": offset - starts[low]};
  }

  Map<String, Object?> range(int offset, int length) => {
    "start": position(offset),
    "end": position(offset + length),
  };
}
