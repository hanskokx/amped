import "preset.dart";
import "preset_expression.dart";
import "preset_source.dart";

/// What a stretch of a preset's text is, for coloring it.
enum PresetSpanKind {
  plain,
  comment,

  /// The version line, a control's kind, `repeat`, `and` and the like.
  keyword,

  /// A block's header.
  header,

  /// The name of an information line or a block's property.
  property,

  /// The value of one.
  value,
  string,
  number,

  /// A color written as `#RRGGBB`.
  color,
  function,

  /// A name Amped gives a value to, or reads one from.
  builtin,

  /// One of the preset's own controls.
  control,

  /// A name the preset made up for itself.
  variable,
  operator,

  /// A bracket or a comma.
  punctuation,
}

/// A stretch of text from [start] to just before [end].
typedef PresetSpan = ({int start, int end, PresetSpanKind kind});

const Set<String> _words = {
  "and",
  "or",
  "not",
  "on",
  "off",
  "repeat",
  "as",
  "end",
};

final Set<String> _builtins = {
  ...PresetSlots.inputs,
  ...PresetSlots.shapeInputs,
  ...PresetSlots.warpInputs,
  ...PresetSlots.frameOutputs,
  ...PresetSlots.warpOutputs,
  ...PresetSlots.shapeOutputs,
};

final RegExp _declaration = RegExp(
  r"^\s*(?:slider|toggle|choice|color)\s+([a-z_][a-z0-9_]*)",
  multiLine: true,
);

final RegExp _token = RegExp(
  r'("[^"]*"?)|(#[0-9A-Fa-f]{6}\b)|(\d+(?:\.\d+)?|\.\d+)|'
  r"([A-Za-z_][A-Za-z0-9_]*)|(\+=|-=|\*=|/=|<=|>=|==|!=|\.\.|[-+*/%^<>=|])|"
  r"([(),])",
);

/// The spans of [source] that have a color, in order and apart. What they
/// leave out is plain. It takes any text, whether or not it loads.
List<PresetSpan> highlightPreset(String source) {
  final spans = <PresetSpan>[];
  final controls = {
    for (final match in _declaration.allMatches(source)) match[1]!,
  };
  var inBlock = false;
  var offset = 0;
  var first = true;
  for (final line in source.split("\n")) {
    void add(int start, int end, PresetSpanKind kind) {
      if (end > start) {
        spans.add((start: offset + start, end: offset + end, kind: kind));
      }
    }

    final trimmed = line.trim();
    final indent = line.length - line.trimLeft().length;
    if (trimmed.startsWith("//")) {
      add(indent, line.length, PresetSpanKind.comment);
    } else if (!inBlock && !first && presetInformationLine.hasMatch(trimmed)) {
      final colon = line.indexOf(":");
      add(indent, colon + 1, PresetSpanKind.property);
      add(colon + 1, line.length, PresetSpanKind.value);
    } else {
      final comment = presetCommentStart(line);
      final end = comment < 0 ? line.length : comment;
      final code = line.substring(0, end).trim();
      if (first) {
        add(indent, indent + code.length, PresetSpanKind.keyword);
      } else if (code.startsWith("[")) {
        inBlock = true;
        add(indent, indent + code.length, PresetSpanKind.header);
      } else if (inBlock && presetPropertyLine.hasMatch(code)) {
        final colon = line.indexOf(":");
        add(indent, colon + 1, PresetSpanKind.property);
        add(colon + 1, end, PresetSpanKind.value);
      } else {
        final text = line.substring(0, end);
        for (final match in _token.allMatches(text)) {
          final PresetSpanKind kind;
          if (match[1] != null) {
            kind = PresetSpanKind.string;
          } else if (match[2] != null) {
            kind = PresetSpanKind.color;
          } else if (match[3] != null) {
            kind = PresetSpanKind.number;
          } else if (match[4] case final name?) {
            final called = text.substring(match.end).trimLeft().startsWith("(");
            if (_words.contains(name) ||
                (!inBlock &&
                    match.start == indent &&
                    const {
                      "slider",
                      "toggle",
                      "choice",
                      "color",
                    }.contains(name))) {
              kind = PresetSpanKind.keyword;
            } else if (called &&
                PresetExpressionCompiler.functions.contains(name)) {
              kind = PresetSpanKind.function;
            } else if (_builtins.contains(name)) {
              kind = PresetSpanKind.builtin;
            } else if (controls.contains(name)) {
              kind = PresetSpanKind.control;
            } else {
              kind = called ? PresetSpanKind.function : PresetSpanKind.variable;
            }
          } else if (match[5] != null) {
            kind = PresetSpanKind.operator;
          } else {
            kind = PresetSpanKind.punctuation;
          }
          add(match.start, match.end, kind);
        }
      }
      if (comment >= 0) add(comment, line.length, PresetSpanKind.comment);
    }
    offset += line.length + 1;
    first = false;
  }
  return spans;
}
