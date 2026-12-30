import "preset.dart";
import "preset_error.dart";
import "preset_error_help.dart";
import "preset_expression.dart";
import "preset_source.dart";

/// What a name of a preset is.
enum PresetSymbolKind {
  keyword,
  property,
  block,
  function,
  input,
  output,
  control,
  variable,
}

/// One thing that can be written at the caret.
class PresetCompletion {
  const PresetCompletion(
    this.label,
    this.kind, {
    this.detail = "",
    String? insertText,
  }) : insertText = insertText ?? label;

  final String label;
  final PresetSymbolKind kind;
  final String detail;
  final String insertText;
}

/// A stretch of the text: a place a name is written.
typedef PresetPlace = ({int offset, int length});

/// A control or a block, for an outline.
typedef PresetOutline = ({
  String name,
  PresetSymbolKind kind,
  int offset,
  int length,
});

/// The call the caret is in.
typedef PresetCall = ({String label, List<String> parameters, int active});

/// What an editor asks about a preset's text: what is wrong, what can be
/// written where, and what a name is. It takes any text, whether or not it
/// loads.
class PresetLanguageService {
  PresetLanguageService(this.source);

  final String source;

  /// Why the preset doesn't load, or null when it does.
  PresetError? get error {
    try {
      Preset.parse(source);
      return null;
    } on PresetError catch (error) {
      return error;
    }
  }

  /// What completes at [offset], of the names that begin as the word there
  /// does, and where that word starts.
  ({int start, List<PresetCompletion> items}) completionsAt(int offset) {
    var start = offset;
    while (start > 0 && _wordChar.hasMatch(source[start - 1])) {
      start--;
    }
    final lineStart = start == 0 ? 0 : source.lastIndexOf("\n", start - 1) + 1;
    final before = source.substring(lineStart, start);
    final typed = source.substring(start, offset);
    ({int start, List<PresetCompletion> items}) give(
      List<PresetCompletion> items,
    ) => (
      start: start,
      items: [
        for (final item in items)
          if (item.label.startsWith(typed)) item,
      ],
    );

    if (lineStart == 0 ||
        presetCommentStart(before) >= 0 ||
        '"'.allMatches(before).length.isOdd) {
      return give(const []);
    }
    final block = _blockAt(lineStart);
    if (before.trimLeft().startsWith("[")) {
      return give([
        for (final name in const ["init", "frame", "warp", "palette", "shape"])
          PresetCompletion(name, PresetSymbolKind.block),
      ]);
    }
    if (block == null) {
      if (before.trim().isNotEmpty) return give(const []);
      return give([
        for (final key in const ["name", "author", "description", "title"])
          PresetCompletion(
            key,
            PresetSymbolKind.property,
            insertText: "$key: ",
          ),
        for (final kind in const ["slider", "toggle", "choice", "color"])
          PresetCompletion(kind, PresetSymbolKind.keyword),
      ]);
    }
    return give([
      if (before.trim().isEmpty)
        for (final key in _properties[block] ?? const <String>[])
          PresetCompletion(
            key,
            PresetSymbolKind.property,
            insertText: "$key: ",
          ),
      for (final name in _inputsOf(block))
        PresetCompletion(
          name,
          PresetSymbolKind.input,
          detail: _described[name] ?? "",
        ),
      for (final name in _outputsOf(block))
        PresetCompletion(
          name,
          PresetSymbolKind.output,
          detail: _described[name] ?? "",
        ),
      for (final control in _controls.entries)
        PresetCompletion(
          control.key,
          PresetSymbolKind.control,
          detail: _lineText(control.value),
        ),
      for (final variable in _variables.keys)
        PresetCompletion(variable, PresetSymbolKind.variable),
      for (final MapEntry(:key, :value) in presetSignatures.entries)
        if (PresetExpressionCompiler.functions.contains(key))
          PresetCompletion(
            key,
            PresetSymbolKind.function,
            detail: value,
            insertText: "$key(",
          ),
      for (final word in const ["and", "or", "not", "repeat", "end"])
        PresetCompletion(word, PresetSymbolKind.keyword),
    ]);
  }

  /// What is said about the name at [offset], or null. [comment] is what the
  /// preset writes above and beside where it declares the name.
  ({String text, String comment, PresetPlace place})? hoverAt(int offset) {
    final place = _wordAt(offset);
    if (place == null) return null;
    final name = source.substring(place.offset, place.offset + place.length);
    final called = source
        .substring(place.offset + place.length)
        .trimLeft()
        .startsWith("(");
    final text = switch (name) {
      _ when called && presetSignatures.containsKey(name) =>
        presetSignatures[name],
      _ when _controls.containsKey(name) => _lineText(_controls[name]!),
      _ when _described.containsKey(name) => "$name: ${_described[name]}",
      _ when _variables.containsKey(name) => _lineText(_variables[name]!),
      _ => null,
    };
    if (text == null) return null;
    // A call of a function or a name of Amped's own has no declaration here.
    final declared = called && presetSignatures.containsKey(name)
        ? null
        : _controls[name] ?? _variables[name];
    return (
      text: text,
      comment: declared == null ? "" : _commentAt(declared),
      place: place,
    );
  }

  // The comment lines right above the line at [offset], and the one beside it.
  String _commentAt(int offset) {
    final lines = source.split("\n");
    final at = "\n".allMatches(source.substring(0, offset)).length;
    var first = at;
    while (first > 0 && lines[first - 1].trimLeft().startsWith("//")) {
      first--;
    }
    final beside = presetCommentStart(lines[at]);
    return [
      for (final line in lines.sublist(first, at)) line.trim(),
      if (beside >= 0) lines[at].substring(beside).trim(),
    ].map((line) => line.replaceFirst(_slashes, "")).join("\n");
  }

  /// Where the control or variable at [offset] is declared, or null.
  PresetPlace? definitionAt(int offset) {
    final place = _wordAt(offset);
    if (place == null) return null;
    final name = source.substring(place.offset, place.offset + place.length);
    final at = _controls[name] ?? _variables[name];
    return at == null ? null : (offset: at, length: name.length);
  }

  /// Every place the name at [offset] is written in code.
  List<PresetPlace> referencesAt(int offset) {
    final place = _wordAt(offset);
    if (place == null) return const [];
    final name = source.substring(place.offset, place.offset + place.length);
    return [
      for (final word in _words)
        if (word.length == name.length && source.startsWith(name, word.offset))
          word,
    ];
  }

  /// The controls and blocks, in the order they are written.
  List<PresetOutline> get outline => [
    for (final MapEntry(:key, :value) in _controls.entries)
      (
        name: key,
        kind: PresetSymbolKind.control,
        offset: value,
        length: key.length,
      ),
    for (final match in _headers.allMatches(source))
      (
        name: match[1]!.trim(),
        kind: PresetSymbolKind.block,
        offset: match.start,
        length: match[0]!.length,
      ),
  ];

  /// The function call [offset] is inside, and which argument it is at.
  PresetCall? callAt(int offset) {
    final lineStart = offset == 0
        ? 0
        : source.lastIndexOf("\n", offset - 1) + 1;
    var depth = 0;
    var argument = 0;
    for (var i = offset - 1; i >= lineStart; i--) {
      final c = source[i];
      if (c == ")") depth++;
      if (c == "," && depth == 0) argument++;
      if (c != "(") continue;
      if (depth > 0) {
        depth--;
        continue;
      }
      final name = _callee.firstMatch(source.substring(lineStart, i))?[1];
      final label = presetSignatures[name];
      // A bracket that only groups: the call is further out.
      if (label == null) {
        argument = 0;
        continue;
      }
      // Some say more after the call, such as a range.
      final inside = label.substring(
        label.indexOf("(") + 1,
        label.indexOf(")"),
      );
      return (
        label: label,
        parameters: inside.isEmpty ? const [] : inside.split(", "),
        active: argument,
      );
    }
    return null;
  }

  static final RegExp _slashes = RegExp(r"^/{2,}\s?");
  static final RegExp _wordChar = RegExp("[A-Za-z_0-9]");
  static final RegExp _callee = RegExp(r"([a-z_][a-z0-9_]*)\s*$");
  static final RegExp _headers = RegExp(
    r"^\[\s*([a-z]+(?:\s+[^\]\s]+)?)\s*\]",
    multiLine: true,
  );
  static final RegExp _declaration = RegExp(
    r"^[ \t]*(?:slider|toggle|choice|color)[ \t]+([a-z_][a-z0-9_]*)",
    multiLine: true,
  );
  static final RegExp _assignment = RegExp(
    r"^[ \t]*([a-z_][a-z0-9_]*)[ \t]*[-+*/]?=(?!=)",
    multiLine: true,
  );

  static const Map<String, List<String>> _properties = {
    "warp": ["grid"],
    "shape": ["points", "draw", "blend", "trail", "keep"],
  };

  static List<String> _inputsOf(String block) => [
    ...PresetSlots.inputs,
    if (block == "shape") ...PresetSlots.shapeInputs,
    if (block == "warp") ...PresetSlots.warpInputs,
    if (block == "palette") "i",
  ];

  static List<String> _outputsOf(String block) => switch (block) {
    "frame" => PresetSlots.frameOutputs,
    "warp" => PresetSlots.warpOutputs,
    "shape" => PresetSlots.shapeOutputs,
    "palette" => const ["color"],
    _ => const [],
  };

  // The kind of block the line at [lineStart] is in, or null before the first.
  String? _blockAt(int lineStart) {
    String? block;
    for (final match in _headers.allMatches(source)) {
      if (match.start >= lineStart) break;
      block = match[1]!.split(RegExp(r"\s")).first;
    }
    return block;
  }

  // Where each control is declared.
  late final Map<String, int> _controls = {
    for (final match in _declaration.allMatches(source))
      match[1]!: match.start + match[0]!.length - match[1]!.length,
  };

  // Where each variable is first assigned. Outputs are Amped's own names.
  late final Map<String, int> _variables = () {
    final found = <String, int>{};
    for (final match in _assignment.allMatches(source)) {
      final name = match[1]!;
      if (_described.containsKey(name) || _controls.containsKey(name)) continue;
      found.putIfAbsent(
        name,
        () => match.start + match[0]!.indexOf(name),
      );
    }
    return found;
  }();

  // The names written in code: not in a comment, a string or the information.
  late final List<PresetPlace> _words = () {
    final found = <PresetPlace>[];
    var offset = 0;
    for (final line in source.split("\n")) {
      final information =
          presetInformationLine.hasMatch(line.trim()) &&
          _blockAt(offset) == null;
      if (!information) {
        final code = presetCode(line).replaceAllMapped(
          RegExp('"[^"]*"?|#[0-9A-Fa-f]{6}'),
          (m) => " " * m[0]!.length,
        );
        for (final m in RegExp("[A-Za-z_][A-Za-z0-9_]*").allMatches(code)) {
          found.add((offset: offset + m.start, length: m.end - m.start));
        }
      }
      offset += line.length + 1;
    }
    return found;
  }();

  PresetPlace? _wordAt(int offset) {
    for (final word in _words) {
      if (offset >= word.offset && offset <= word.offset + word.length) {
        return word;
      }
    }
    return null;
  }

  String _lineText(int offset) {
    final start = offset == 0 ? 0 : source.lastIndexOf("\n", offset - 1) + 1;
    final end = source.indexOf("\n", offset);
    return source.substring(start, end < 0 ? source.length : end).trim();
  }

  static const Map<String, String> _described = {
    "time": "seconds since the preset started",
    "dt": "seconds since the last frame",
    "frame": "frame count, from 0",
    "position": "playback position in seconds",
    "length": "track length in seconds",
    "xmax": "the right edge",
    "ymax": "the top edge",
    "pixel": "the size of one pixel",
    "bass": "bass level, 0 to 1",
    "mid": "middle level, 0 to 1",
    "treble": "treble level, 0 to 1",
    "bass_rel": "bass against its recent average, about 1",
    "mid_rel": "middle against its recent average, about 1",
    "treble_rel": "treble against its recent average, about 1",
    "beat": "1 on a frame where a bass beat starts",
    "pi": "pi",
    "tau": "2 pi",
    "n": "point number, from 0",
    "count": "the shape's number of points",
    "i": "from 0 to 1 along the shape or palette",
    "x": "the point's position across",
    "y": "the point's position up",
    "rad": "distance from the center",
    "ang": "angle of the grid point",
    "background": "the color behind everything",
    "fade": "how much of the previous picture is left",
    "dim": "how much brightness trails lose",
    "title_x": "where the song title is across",
    "title_y": "where the middle of the song title is",
    "title_align": "which part of the title is at title_x, -1 to 1",
    "title_size": "the size of the title's text",
    "title_color": "the color of the title",
    "title_alpha": "the title's opacity, 0 to 1",
    "sx": "where across the color comes from",
    "sy": "where up the color comes from",
    "color": "the color",
    "alpha": "opacity, 0 to 1",
    "size": "line width or dot diameter",
    "move": "if true, no line joins the point before",
    "visible": "if false, the point is not drawn",
  };
}
