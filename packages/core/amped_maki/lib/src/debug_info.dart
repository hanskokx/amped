/// Where a compiled script came from, kept beside the `.maki` file instead of
/// in it: the binary other players read does not change, and a debugger that
/// has this table can show source lines, function names and variable names.
///
/// Build one by passing `debugInfo: true` to `analyzeMaki`; save it with
/// [MakiDebugInfo.toJson] (the studio writes it as `<script>.maki.map`).
library;

/// One place in the source: the code at [offset] (and up to the next
/// entry's offset) was compiled from [file] at [line] and [column], both
/// counted from 1.
class MakiLineEntry {
  const MakiLineEntry(this.offset, this.file, this.line, this.column);

  /// The byte offset into the binary's code.
  final int offset;

  /// An index into [MakiDebugInfo.files].
  final int file;
  final int line;
  final int column;

  @override
  bool operator ==(Object other) =>
      other is MakiLineEntry &&
      other.offset == offset &&
      other.file == file &&
      other.line == line &&
      other.column == column;

  @override
  int get hashCode => Object.hash(offset, file, line, column);

  @override
  String toString() => "$offset: $file:$line:$column";
}

/// A function or event handler: its name and the code it spans.
class MakiFunctionEntry {
  const MakiFunctionEntry(this.name, this.start, this.end);

  /// The name as a person reads it: `fade`, or `System.onScriptLoaded` for a
  /// handler.
  final String name;

  /// The code of the function is `[start, end)`, in bytes of the binary's code.
  final int start;
  final int end;

  bool contains(int offset) => offset >= start && offset < end;
}

/// A named variable of the script.
class MakiVariableEntry {
  const MakiVariableEntry(
    this.index,
    this.name,
    this.function,
    this.isParameter,
  );

  /// The index in the binary's variable table.
  final int index;
  final String name;

  /// The function that declares it, or null for a global.
  final String? function;

  /// Whether it is a parameter of [function].
  final bool isParameter;

  bool get isGlobal => function == null;
}

/// The sidecar of a compiled script; see the library comment.
class MakiDebugInfo {
  MakiDebugInfo({
    required this.files,
    required List<MakiLineEntry> lines,
    required this.functions,
    required this.variables,
  }) : lines = List.unmodifiable(lines);

  /// Reads what [toJson] wrote.
  factory MakiDebugInfo.fromJson(Map<String, Object?> json) => MakiDebugInfo(
    files: [for (final f in json["files"]! as List) f as String],
    lines: [
      for (final e in json["lines"]! as List)
        MakiLineEntry(
          (e as List)[0] as int,
          e[1] as int,
          e[2] as int,
          e[3] as int,
        ),
    ],
    functions: [
      for (final e in json["functions"]! as List)
        MakiFunctionEntry(
          (e as List)[0] as String,
          e[1] as int,
          e[2] as int,
        ),
    ],
    variables: [
      for (final e in json["variables"]! as List)
        MakiVariableEntry(
          (e as List)[0] as int,
          e[1] as String,
          e[2] as String?,
          e[3] as bool,
        ),
    ],
  );

  /// The source files (as the compiler's source provider names them): the
  /// script and what it includes.
  final List<String> files;

  /// Statement starts, sorted by offset.
  final List<MakiLineEntry> lines;
  final List<MakiFunctionEntry> functions;
  final List<MakiVariableEntry> variables;

  /// The entry that covers the code at [offset], or null before the first.
  MakiLineEntry? lineAt(int offset) {
    var low = 0;
    var high = lines.length - 1;
    MakiLineEntry? found;
    while (low <= high) {
      final middle = (low + high) ~/ 2;
      if (lines[middle].offset <= offset) {
        found = lines[middle];
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    return found;
  }

  /// The function whose code holds [offset], or null.
  MakiFunctionEntry? functionAt(int offset) {
    for (final function in functions) {
      if (function.contains(offset)) return function;
    }
    return null;
  }

  /// The offsets where a statement written at [line] of [file] starts: where
  /// a breakpoint on that line stops. When the line holds no statement the
  /// next line that does is used, so a breakpoint on a blank line or a
  /// comment still lands somewhere; an empty list when nothing follows.
  List<int> offsetsForLine(String file, int line) {
    final index = files.indexOf(file);
    if (index < 0) return const [];
    int? best;
    for (final entry in lines) {
      if (entry.file != index || entry.line < line) continue;
      if (best == null || entry.line < best) best = entry.line;
    }
    if (best == null) return const [];
    return [
      for (final entry in lines)
        if (entry.file == index && entry.line == best) entry.offset,
    ];
  }

  Map<String, Object?> toJson() => {
    "files": files,
    "lines": [
      for (final e in lines) [e.offset, e.file, e.line, e.column],
    ],
    "functions": [
      for (final f in functions) [f.name, f.start, f.end],
    ],
    "variables": [
      for (final v in variables) [v.index, v.name, v.function, v.isParameter],
    ],
  };
}
