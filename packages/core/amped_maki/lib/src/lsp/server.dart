import "package:amped_lsp/amped_lsp.dart";

import "../compiler.dart";
import "../formatter.dart";
import "../language_service.dart";
import "../source_provider.dart";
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
class MakiLanguageServer extends LspServer {
  MakiLanguageServer(MakiSourceProvider base, {List<String>? includeFolders})
    : _sources = MakiOverlaySources(base, fallbackDirectories: includeFolders);

  final MakiOverlaySources _sources;

  @override
  String get name => "makils";

  @override
  Map<String, Object?> get capabilities => const {
    "completionProvider": {
      "triggerCharacters": ["."],
    },
    "hoverProvider": true,
    "definitionProvider": true,
    "referencesProvider": true,
    "documentSymbolProvider": true,
    "documentFormattingProvider": true,
  };

  @override
  void opened(LspDocument document) =>
      _sources.open(document.path, document.text);

  @override
  void closed(LspDocument document) => _sources.close(document.path);

  /// Compiles every open script. A change to one file can break a script that
  /// includes it, so all are looked at.
  @override
  Map<String, List<Map<String, Object?>>> analyze() {
    final found = <String, List<Map<String, Object?>>>{};
    for (final document in documents.values) {
      found.putIfAbsent(document.uri, () => []);
      if (!document.path.toLowerCase().endsWith(".m")) continue;
      final compilation = analyzeMaki(_sources, document.path);
      for (final d in compilation.diagnostics) {
        final target = _uriOfPath(d.path) ?? document.uri;
        final text = (documents[target] ?? document).text;
        found
            .putIfAbsent(target, () => [])
            .add(_diagnostic(d, LineIndex(text)));
      }
    }
    return {
      for (final MapEntry(:key, :value) in found.entries) key: _dedupe(value),
    };
  }

  @override
  Object? request(String method, Map<String, Object?> params) =>
      switch (method) {
        "textDocument/completion" => _completion(params),
        "textDocument/hover" => _hover(params),
        "textDocument/definition" => _definition(params),
        "textDocument/references" => _references(params),
        "textDocument/documentSymbol" => _symbols(params),
        "textDocument/formatting" => _formatting(params),
        _ => LspServer.unknown,
      };

  /// The document of a request, its service and the offset of its position,
  /// or null when the document is not open.
  (LspDocument, MakiLanguageService, int)? _at(Map<String, Object?> params) {
    final at = positionOf(params);
    if (at == null) return null;
    final (document, offset) = at;
    return (document, MakiLanguageService(_sources, document.path), offset);
  }

  String? _uriOfPath(String? path) {
    if (path == null) return null;
    final key = _sources.key(path);
    for (final document in documents.values) {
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

  Map<String, Object?> _diagnostic(MakiDiagnostic d, LineIndex index) {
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
    final index = LineIndex(document.text);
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
    final index = LineIndex(document.text);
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
    final document = documents[uri];
    if (document == null) return null;
    final formatted = formatMaki(document.text);
    if (formatted == document.text) return const [];
    return [
      {
        "range": LineIndex(document.text).range(0, document.text.length),
        "newText": formatted,
      },
    ];
  }

  Map<String, Object?> _location(MakiLocation l) {
    final uri = _uriOfPath(l.path)!;
    final text = documents[uri]?.text ?? _sources.read(l.path) ?? "";
    return {"uri": uri, "range": LineIndex(text).range(l.offset, l.length)};
  }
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
