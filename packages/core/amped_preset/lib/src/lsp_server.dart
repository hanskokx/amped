import "package:amped_lsp/amped_lsp.dart";

import "preset_error.dart";
import "preset_error_help.dart";
import "preset_format.dart";
import "preset_language_service.dart";

/// `presetls`: a language server for visualizer presets, speaking the Language
/// Server Protocol over a pair of byte streams.
///
/// It offers why a preset doesn't load, completion, hover, signature help, go
/// to definition, references, the outline and formatting.
class PresetLanguageServer extends LspServer {
  @override
  String get name => "presetls";

  @override
  Map<String, Object?> get capabilities => const {
    "completionProvider": <String, Object?>{},
    "signatureHelpProvider": {
      "triggerCharacters": ["(", ","],
    },
    "hoverProvider": true,
    "definitionProvider": true,
    "referencesProvider": true,
    "documentSymbolProvider": true,
    "documentFormattingProvider": true,
  };

  @override
  Map<String, List<Map<String, Object?>>> analyze() => {
    for (final document in documents.values)
      document.uri: [
        if (PresetLanguageService(document.text).error case final error?)
          _diagnostic(error, document.text),
      ],
  };

  Map<String, Object?> _diagnostic(PresetError error, String text) {
    final index = LineIndex(text);
    final offset = index.offsetOf(error.line - 1, error.column - 1);
    final help = presetErrorHelp(error, text);
    return {
      "range": index.range(offset, offset < text.length ? 1 : 0),
      "severity": 1,
      "source": name,
      "message": help == null ? error.message : "${error.message}\n$help",
    };
  }

  @override
  Object? request(String method, Map<String, Object?> params) =>
      switch (method) {
        "textDocument/completion" => _completion(params),
        "textDocument/hover" => _hover(params),
        "textDocument/signatureHelp" => _signature(params),
        "textDocument/definition" => _definition(params),
        "textDocument/references" => _references(params),
        "textDocument/documentSymbol" => _symbols(params),
        "textDocument/formatting" => _formatting(params),
        _ => LspServer.unknown,
      };

  Object? _completion(Map<String, Object?> params) {
    final at = positionOf(params);
    if (at == null) return null;
    final (document, offset) = at;
    return {
      "isIncomplete": false,
      "items": [
        for (final c in PresetLanguageService(
          document.text,
        ).completionsAt(offset).items)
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
    final at = positionOf(params);
    if (at == null) return null;
    final (document, offset) = at;
    final hover = PresetLanguageService(document.text).hoverAt(offset);
    if (hover == null) return null;
    return {
      "contents": {
        "kind": "plaintext",
        "value": [
          hover.text,
          if (hover.comment.isNotEmpty) hover.comment,
        ].join("\n\n"),
      },
      "range": LineIndex(
        document.text,
      ).range(hover.place.offset, hover.place.length),
    };
  }

  Object? _signature(Map<String, Object?> params) {
    final at = positionOf(params);
    if (at == null) return null;
    final (document, offset) = at;
    final call = PresetLanguageService(document.text).callAt(offset);
    if (call == null) return null;
    return {
      "signatures": [
        {
          "label": call.label,
          "parameters": [
            for (final p in call.parameters) {"label": p},
          ],
        },
      ],
      "activeSignature": 0,
      "activeParameter": call.active,
    };
  }

  Map<String, Object?> _location(LspDocument document, PresetPlace place) => {
    "uri": document.uri,
    "range": LineIndex(document.text).range(place.offset, place.length),
  };

  Object? _definition(Map<String, Object?> params) {
    final at = positionOf(params);
    if (at == null) return null;
    final (document, offset) = at;
    final found = PresetLanguageService(document.text).definitionAt(offset);
    return found == null ? null : _location(document, found);
  }

  Object? _references(Map<String, Object?> params) {
    final at = positionOf(params);
    if (at == null) return null;
    final (document, offset) = at;
    final service = PresetLanguageService(document.text);
    final include =
        (params["context"] as Map?)?["includeDeclaration"] as bool? ?? true;
    final declaration = service.definitionAt(offset);
    return [
      for (final place in service.referencesAt(offset))
        if (include || place.offset != declaration?.offset)
          _location(document, place),
    ];
  }

  Object? _symbols(Map<String, Object?> params) {
    final document = documentOf(params);
    if (document == null) return null;
    final index = LineIndex(document.text);
    return [
      for (final s in PresetLanguageService(document.text).outline)
        {
          "name": s.name,
          "kind": s.kind == PresetSymbolKind.block ? 2 : 13,
          "range": index.range(s.offset, s.length),
          "selectionRange": index.range(s.offset, s.length),
        },
    ];
  }

  Object? _formatting(Map<String, Object?> params) {
    final document = documentOf(params);
    if (document == null) return null;
    final String formatted;
    try {
      formatted = formatPreset(document.text);
    } on PresetError {
      // Only a preset that loads can be formatted.
      return const [];
    }
    if (formatted == document.text) return const [];
    return [
      {
        "range": LineIndex(document.text).range(0, document.text.length),
        "newText": formatted,
      },
    ];
  }

  static int _completionKind(PresetSymbolKind kind) => switch (kind) {
    PresetSymbolKind.keyword => 14,
    PresetSymbolKind.property => 10,
    PresetSymbolKind.block => 9,
    PresetSymbolKind.function => 3,
    PresetSymbolKind.input => 21,
    PresetSymbolKind.output => 5,
    PresetSymbolKind.control => 12,
    PresetSymbolKind.variable => 6,
  };
}
