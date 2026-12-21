import "dart:convert";
import "dart:typed_data";

import "debug_info.dart";
import "header_table.dart";
import "maki_class_info.dart";
import "maki_classes.g.dart";
import "runtime_members.g.dart";
import "source_provider.dart";
import "wasabi_headers.g.dart";

/// A compiler for MAKI scripts (`.m` to `.maki`).
///
/// The language is the C-like one of Wasabi skin scripts:
///
///     Global Group frame;
///     Global Timer ticker;
///
///     System.onScriptLoaded() {
///       frame = getScriptGroup();
///       ticker = new Timer;
///       ticker.setDelay(1000);
///     }
///
///     ticker.onTimer() { frame.findObject("x").hide(); }
///
/// Supported: `#include`, `#define`, `#undef`, `#ifdef`, `#ifndef`, `#else`,
/// `#endif`, `##` between the parts of a name; `Global` variables with a
/// literal as initial value; functions (`Function Int f(Int a);` forward
/// declarations are accepted, definitions are `Int f(Int a) { ... }`); event
/// handlers (`object.onEvent(args) { }`); locals; `if`/`else`, `while`, `for`,
/// `break`, `continue`, `return`, `complete`, `delete`, `new`; the operators `+
/// - * / % & | ^ << >> ~ ! && || == != < <= > >=`, assignments (`= += -= *=
/// /=`) and `++`/`--`.
///
/// The class library (GUIDs, members, parameter counts) comes from the
/// `extern` lines of the `.mi` headers the script includes, so a newer header
/// needs no change here; [makiClasses], made from the Wasabi 5.66 headers, is
/// used when a script includes none. Functions called without an object are members of `System`.
/// Recursion is not supported (locals are static, as in every MAKI binary).
class MakiCompileError implements Exception {
  MakiCompileError(
    this.message, {
    this.path,
    this.line,
    this.column,
    this.length,
    String? text,
  }) : text = text ?? message;

  /// The error as the command line prints it: `file:line: text`.
  final String message;

  /// The error without the place in front of it.
  final String text;

  /// The file the error is in, when it is known.
  final String? path;

  /// The line (from 1) and column (from 1) of the error, and how many
  /// characters it spans, when they are known.
  final int? line;
  final int? column;
  final int? length;

  @override
  String toString() => message;
}

/// How serious a [MakiDiagnostic] is.
enum MakiSeverity { error, warning }

/// A problem found in a script: where it is and what it says.
class MakiDiagnostic {
  const MakiDiagnostic({
    required this.severity,
    required this.message,
    this.path,
    this.line,
    this.column,
    this.length,
  });

  factory MakiDiagnostic.fromError(MakiCompileError error) => MakiDiagnostic(
    severity: MakiSeverity.error,
    message: error.text,
    path: error.path,
    line: error.line,
    column: error.column,
    length: error.length,
  );

  final MakiSeverity severity;
  final String message;
  final String? path;
  final int? line;
  final int? column;
  final int? length;

  @override
  String toString() => "${path ?? ""}:${line ?? 0}:${column ?? 0}: $message";
}

/// What compiling a script gave: the binary when there is no error, and
/// every problem found, in the order of the source.
class MakiCompilation {
  const MakiCompilation(this.binary, this.diagnostics, [this.debugInfo]);

  /// The `.maki` bytes, or null when a script has an error.
  final Uint8List? binary;
  final List<MakiDiagnostic> diagnostics;

  /// The line table and names for a debugger, when [analyzeMaki] was asked
  /// for it with `debugInfo: true` and the script compiled. It is a
  /// separate output: the [binary] is the same with or without it.
  final MakiDebugInfo? debugInfo;

  /// Whether the script compiled.
  bool get ok => binary != null;

  Iterable<MakiDiagnostic> get errors =>
      diagnostics.where((d) => d.severity == MakiSeverity.error);
}

/// Compiles the script at [entry] in [sources], and reports every problem it
/// finds instead of stopping at the first: after an error in a statement or
/// declaration the compiler goes on with the next, so a script with several
/// mistakes shows them together. The binary is only made when there is none.
///
/// Includes are looked for as [compileMaki] describes, with [sources]
/// deciding what a path is. Nothing here touches the file system, so it runs
/// wherever Dart does, on the web as well.
MakiCompilation analyzeMaki(
  MakiSourceProvider sources,
  String entry, {
  List<String> includeDirectories = const [],
  bool debugInfo = false,
}) {
  final run = _run(sources, entry, includeDirectories, debugInfo);
  // The lexer finds its errors before the parser finds its own, so they
  // are put in the order of the source.
  final errors = [...run.errors]
    ..sort((a, b) {
      final file = (a.path ?? "").compareTo(b.path ?? "");
      if (file != 0) return file;
      final line = (a.line ?? 0).compareTo(b.line ?? 0);
      return line != 0 ? line : (a.column ?? 0).compareTo(b.column ?? 0);
    });
  return MakiCompilation(run.binary, [
    for (final error in errors) MakiDiagnostic.fromError(error),
    for (final warning in run.warnings)
      MakiDiagnostic(severity: MakiSeverity.warning, message: warning),
  ], run.debugInfo);
}

/// Compiles the script at [entry] in [sources] and returns the `.maki`
/// binary, or throws the first [MakiCompileError]. [onWarning] is told about
/// each member the runtime does not name, once.
Uint8List compileMakiSources(
  MakiSourceProvider sources,
  String entry, {
  List<String> includeDirectories = const [],
  void Function(String warning)? onWarning,
}) {
  final run = _run(sources, entry, includeDirectories, false);
  if (run.errors.isNotEmpty) throw run.errors.first;
  run.warnings.forEach(onWarning ?? (_) {});
  return run.binary!;
}

({
  Uint8List? binary,
  List<MakiCompileError> errors,
  List<String> warnings,
  MakiDebugInfo? debugInfo,
})
_run(
  MakiSourceProvider sources,
  String entry,
  List<String> includeDirectories,
  bool debugInfo,
) {
  final errors = <MakiCompileError>[];
  final text = sources.read(entry);
  if (text == null) {
    errors.add(
      MakiCompileError("$entry: cannot read the script", path: entry),
    );
    return (
      binary: null,
      errors: errors,
      warnings: const <String>[],
      debugInfo: null,
    );
  }
  final headers = HeaderTable();
  final lines = _preprocess(
    sources,
    entry,
    text,
    includeDirectories,
    _Defines(),
    {sources.key(entry)},
    headers,
    errors,
  );
  // A missing include or an #error leaves the rest to be read wrongly, so
  // only these are reported, and the script is looked at again once they
  // are fixed.
  if (errors.isNotEmpty) {
    return (
      binary: null,
      errors: errors,
      warnings: const <String>[],
      debugInfo: null,
    );
  }
  // The headers a script includes define the classes it can use; the table
  // built in serves a script that includes none.
  final classes = headers.isEmpty ? makiClasses : headers.build();
  final compiler = _Compiler(
    _lex(lines, errors),
    classes,
    errors,
    debug: debugInfo,
  );
  Uint8List? binary;
  try {
    binary = compiler.compile();
  } on Object {
    // A script with errors can leave the compiler in a state it did not
    // expect after it recovered; the errors found are what counts.
    if (errors.isEmpty) rethrow;
  }
  if (errors.isNotEmpty) binary = null;
  return (
    binary: binary,
    errors: errors,
    warnings: binary == null ? const <String>[] : compiler.unimplemented(),
    debugInfo: binary == null ? null : compiler.debugInfo(),
  );
}

// --- Preprocessor ------------------------------------------------------------------

class _Line {
  const _Line(this.file, this.number, this.text, this.defines);

  final String file;
  final int number;
  final String text;

  /// The defines in effect where the line is written.
  final Map<String, String> defines;
}

/// The defines as the preprocessor goes through the source.
class _Defines {
  final Map<String, String> _values = {};
  Map<String, String>? _snapshot;

  bool contains(String name) => _values.containsKey(name);

  void define(String name, String body) {
    _values[name] = body;
    _snapshot = null;
  }

  void undefine(String name) {
    _values.remove(name);
    _snapshot = null;
  }

  /// What the code on a line written now expands. It is shared by the lines
  /// up to the next change. `included` is only for `#ifdef` to see, so it is
  /// never expanded.
  Map<String, String> get snapshot =>
      _snapshot ??= {..._values}..remove("included");
}

/// [line] with its block comments replaced by spaces, and whether one is
/// still open at its end. [inComment] says whether one was open at its start.
/// Strings and `//` comments are kept, and open no block comment.
(String, bool) _stripBlockComments(String line, bool inComment) {
  final out = StringBuffer();
  var inString = false;
  var open = inComment;
  var i = 0;
  while (i < line.length) {
    if (open) {
      // The comment is blanked out character by character, so what follows
      // it on the line keeps its column.
      if (line.startsWith("*/", i)) {
        open = false;
        out.write("  ");
        i += 2;
      } else {
        out.write(" ");
        i++;
      }
      continue;
    }
    final c = line[i];
    if (inString) {
      if (c == "\\" && i + 1 < line.length) {
        out.write(line.substring(i, i + 2));
        i += 2;
        continue;
      }
      if (c == '"') inString = false;
    } else if (c == '"') {
      inString = true;
    } else if (line.startsWith("//", i)) {
      out.write(line.substring(i));
      break;
    } else if (line.startsWith("/*", i)) {
      open = true;
      out.write("  ");
      i += 2;
      continue;
    }
    out.write(c);
    i++;
  }
  return (out.toString(), open);
}

/// The built-in headers by lower-cased name, as `(name, text)`: includes are
/// not case sensitive in the scripts' world (Windows).
final Map<String, (String, String)> _builtInHeaders = {
  for (final MapEntry(:key, :value) in wasabiHeaders.entries)
    key.toLowerCase(): (key, value),
};

/// The name a built-in header is known by in messages and in [_preprocess].
const String _builtIn = "<built-in>/";

List<_Line> _preprocess(
  MakiSourceProvider sources,
  String path,
  String text,
  List<String> includeDirectories,
  _Defines defines,
  Set<String> seen,
  HeaderTable table,
  List<MakiCompileError> errors,
) {
  // Records a problem with the line being read.
  void report(int line, String message, int length) => errors.add(
    MakiCompileError(
      "$path:$line: $message",
      path: path,
      line: line,
      column: 1,
      length: length,
      text: message,
    ),
  );
  final lines = <_Line>[];
  // (active, taken) per open conditional.
  final stack = <(bool, bool)>[];
  var number = 0;
  var inComment = false;
  var commentLine = 0;
  for (final raw in text.split("\n")) {
    number++;
    final (code, stillInComment) = _stripBlockComments(raw, inComment);
    if (stillInComment && !inComment) commentLine = number;
    inComment = stillInComment;
    final stripped = code.trim();
    final active = stack.every((c) => c.$1);
    if (stripped.startsWith("#")) {
      final directive = stripped.substring(1).trim();
      final split = directive.indexOf(RegExp(r"\s"));
      final word = split < 0 ? directive : directive.substring(0, split);
      final rest = split < 0 ? "" : directive.substring(split).trim();
      switch (word) {
        case "ifdef" || "ifndef":
          final name = rest.split(RegExp(r"\s+")).first;
          final cond = defines.contains(name) == (word == "ifdef");
          stack.add((cond, cond));
        case "else":
          stack[stack.length - 1] = (!stack.last.$2, true);
        case "endif":
          stack.removeLast();
        case _ when !active:
          break;
        case "define":
          final parts = rest.split(RegExp(r"\s+"));
          final body = rest.length > parts.first.length
              ? rest.substring(parts.first.length).trim()
              : "";
          // `#define Name //` makes every use of Name start a comment, so
          // the rest of its line is gone (how scripts switch calls off).
          defines.define(
            parts.first,
            body.startsWith("//") ? _restOfLine : _stripComment(body),
          );
        case "undef":
          defines.undefine(rest.split(RegExp(r"\s+")).first);
        case "include":
          // `"file"`, `<file>`, or (as some scripts write it) just `file`.
          final quoted = rest.startsWith('"') || rest.startsWith("<");
          final name = quoted
              ? rest.substring(1, rest.lastIndexOf(RegExp(r'[">]')))
              : _stripComment(rest);
          String? found;
          String? source;
          for (final base in [
            if (!path.startsWith(_builtIn)) sources.parent(path),
            if (!path.startsWith(_builtIn))
              ...sources.enclosingBases(path, name),
            ...includeDirectories,
            ...sources.fallbackDirectories,
          ]) {
            final candidate = sources.join(base, name);
            final contents = sources.read(candidate);
            if (contents != null) {
              found = candidate;
              source = contents;
              break;
            }
          }
          final unified = name.replaceAll("\\", "/").toLowerCase();
          // A built-in header by its path, else (headers only, `.mi`) by its
          // file name: the ClassicPro scripts reach `ClassicProFile.mi` as
          // `../lib/...`, `../../lib/...`, from wherever they sit.
          final builtIn =
              _builtInHeaders[unified] ??
              (unified.endsWith(".mi")
                  ? _builtInHeaders["lib/${unified.split("/").last}"]
                  : null);
          if (found == null && builtIn != null) {
            found = "$_builtIn${builtIn.$1}";
            source = builtIn.$2;
          }
          if (found == null || source == null) {
            report(number, "cannot find include $name", raw.length);
            continue;
          }
          final key = found.startsWith(_builtIn) ? found : sources.key(found);
          // A file is read once, except a template, whose `##` names differ
          // each time. It is only skipped while it is still being read.
          if (!seen.add(key)) continue;
          // As in the original compiler, `included` is defined while an
          // included file is read, so a file can insist on being included.
          final had = defines.contains("included");
          defines.define("included", "");
          lines.addAll(
            _preprocess(
              sources,
              found,
              source,
              includeDirectories,
              defines,
              seen,
              table,
              errors,
            ),
          );
          if (!had) defines.undefine("included");
          if (_templateName.hasMatch(source)) seen.remove(key);
        case "error":
          report(number, "#error $rest", raw.length);
      }
      continue;
    }
    if (active) {
      table.addLine(code);
      lines.add(_Line(path, number, code, defines.snapshot));
    }
  }
  if (inComment) {
    report(commentLine, "comment is never closed", 2);
  }
  return lines;
}

/// A name with a part to be filled in by a define.
final RegExp _templateName = RegExp(r"\w##|##\w");

/// The value of a define whose body is a comment.
const String _restOfLine = "\u0000//";

/// [text] without a `//` comment at its end (one inside a string stays).
String _stripComment(String text) {
  var inString = false;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (c == "\\" && inString) {
      i++;
    } else if (c == '"') {
      inString = !inString;
    } else if (!inString && c == "/" && text.startsWith("//", i)) {
      return text.substring(0, i).trim();
    }
  }
  return text.trim();
}

// --- Lexer -------------------------------------------------------------------------

enum _Kind { int, hex, float, string, id, op, eof }

class _Tok {
  const _Tok(
    this.kind,
    this.value, {
    this.file = "",
    this.line = 0,
    this.column = 0,
    this.length = 0,
  });

  final _Kind kind;
  final String value;

  /// Where the token is written: the file, the line and column (both from 1)
  /// and the number of characters. A token a define made is placed where the
  /// define's name is.
  final String file;
  final int line;
  final int column;
  final int length;

  /// The place as a message gives it: the file's name and the line.
  String get where =>
      kind == _Kind.eof ? "end of file" : "${file.split("/").last}:$line";

  @override
  String toString() => "$kind:$value";
}

final RegExp _token = RegExp(
  r"(?<ws>\s+|@\{[^}]*\}@)"
  r"|(?<lc>//[^\n]*)"
  r"|(?<bc>/\*[\s\S]*?\*/)"
  r"|(?<float>\d+\.\d*(?:[eE][+-]?\d+)?|\.\d+)"
  r"|(?<hex>0[xX][0-9a-fA-F]+)"
  r"|(?<int>\d+)"
  r'|(?<string>"(?:[^"\\]|\\.)*")'
  r"|(?<paste>[A-Za-z_0-9]*(?:##[A-Za-z_0-9]+)+)"
  r"|(?<id>[A-Za-z_][A-Za-z_0-9]*)"
  r"|(?<op><<|>>|<=|>=|==|!=|&&|\|\||\+\+|--|\+=|-=|\*=|/=|[-+*/%&|^~!<>=(){};,.:\[\]])",
);

/// The name `a##b##c` stands for: its parts joined, each one that is a define
/// of another name replaced by that name first.
String _paste(String text, Map<String, String> defines) {
  final name = RegExp(r"^[A-Za-z_0-9]+$");
  return text.split("##").map((part) {
    final seen = <String>{};
    var value = part;
    while (seen.add(value) && name.hasMatch(defines[value] ?? "")) {
      value = defines[value]!;
    }
    return value;
  }).join();
}

List<_Tok> _lex(List<_Line> lines, List<MakiCompileError> errors) {
  final text = lines.map((l) => l.text).join("\n");
  final marks = <(int, int)>[];
  var offset = 0;
  for (final line in lines) {
    marks.add((offset, line.number));
    offset += line.text.length + 1;
  }
  // The index of the line holding [pos].
  int lineAt(int pos) {
    var low = 0;
    var high = marks.length - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (marks[middle].$1 > pos) {
        high = middle - 1;
      } else {
        low = middle;
      }
    }
    return low;
  }

  // A token of [length] characters starting at [pos].
  _Tok token(_Kind kind, String value, int pos, int length) {
    if (marks.isEmpty) return _Tok(kind, value);
    final at = lineAt(pos);
    return _Tok(
      kind,
      value,
      file: lines[at].file,
      line: lines[at].number,
      column: pos - marks[at].$1 + 1,
      length: length,
    );
  }

  final tokens = <_Tok>[];
  var pos = 0;
  while (pos < text.length) {
    final match = _token.matchAsPrefix(text, pos) as RegExpMatch?;
    if (match == null) {
      final bad = token(_Kind.id, text[pos], pos, 1);
      errors.add(
        MakiCompileError(
          "${bad.where}: unexpected character ${text[pos]}",
          path: bad.file,
          line: bad.line,
          column: bad.column,
          length: 1,
          text: "unexpected character ${text[pos]}",
        ),
      );
      pos++;
      continue;
    }
    var value = match[0]!;
    final kind = const {
      "ws": null,
      "lc": null,
      "bc": null,
      "float": _Kind.float,
      "hex": _Kind.hex,
      "int": _Kind.int,
      "string": _Kind.string,
      "paste": _Kind.id,
      "id": _Kind.id,
      "op": _Kind.op,
    }.entries.firstWhere((e) => match.namedGroup(e.key) != null).value;
    pos = match.end;
    if (kind == null) continue;
    final start = pos - value.length;
    final defines = lines[lineAt(start)].defines;
    if (match.namedGroup("paste") != null) value = _paste(value, defines);
    final replacement = kind == _Kind.id ? defines[value] : null;
    if (replacement == _restOfLine) {
      final end = text.indexOf("\n", pos);
      pos = end < 0 ? text.length : end;
    } else if (replacement != null) {
      if (replacement.isNotEmpty) {
        final body = _Line("<define>", 0, replacement, defines);
        for (final t in _lex([body], errors)) {
          if (t.kind != _Kind.eof) {
            tokens.add(token(t.kind, t.value, start, value.length));
          }
        }
      }
    } else {
      tokens.add(token(kind, value, start, match[0]!.length));
    }
  }
  tokens.add(
    marks.isEmpty
        ? const _Tok(_Kind.eof, "")
        : token(_Kind.eof, "", text.length, 0),
  );
  return tokens;
}

String _unescape(String literal) {
  final body = literal.substring(1, literal.length - 1);
  return body.replaceAllMapped(RegExp(r"\\(.)"), (m) {
    return switch (m[1]) {
      "n" => "\n",
      "t" => "\t",
      "r" => "\r",
      "\\" => "\\",
      '"' => '"',
      // Any other backslash stays (Windows paths: `"\..\Plugins"`), as
      // in the original compiler.
      final other => "\\$other",
    };
  });
}

// --- Code generation ---------------------------------------------------------------

abstract final class _Op {
  static const push = 0x01;
  static const popi = 0x02;
  static const pop = 0x03;
  static const eq = 0x08;
  static const ne = 0x09;
  static const gt = 0x0A;
  static const ge = 0x0B;
  static const lt = 0x0C;
  static const le = 0x0D;
  static const jiz = 0x10;
  static const jnz = 0x11;
  static const jmp = 0x12;
  static const callc = 0x19;
  static const ret = 0x20;
  static const cmplt = 0x28;
  static const incs = 0x38;
  static const decs = 0x39;
  static const add = 0x40;
  static const sub = 0x41;
  static const mul = 0x42;
  static const div = 0x43;
  static const mod = 0x44;
  static const and = 0x48;
  static const or = 0x49;
  static const not = 0x4A;
  static const bnot = 0x4B;
  static const neg = 0x4C;
  static const xor = 0x4D;
  static const shl = 0x58;
  static const shr = 0x59;
  static const new_ = 0x60;
  static const delete = 0x61;
  static const callm2 = 0x70;
  static const umv = 0x68;
  static const set = 0x30;
}

/// The static type of an expression: `int`, `float`, `double`, `boolean`,
/// `string`, `any`, `void` or `object` (with the class of the object).
class _Type {
  const _Type(this.type, [this.klass, this.alias, this.owner]);

  /// The variable the value is (lower-cased), when it is one.
  final String? owner;

  final String type;
  final String? klass;

  /// The script-defined class (`Class Group CProWidget;`) of an object, if
  /// it has one, lower-cased.
  final String? alias;

  static const int_ = _Type("int");
  static const void_ = _Type("void");
}

class _Var {
  _Var(this.index, this.type, this.klass);

  final int index;
  final String type;
  final String? klass;
  Object? initial;
  bool isGlobal = false;
  bool isStatic = false;

  /// For a variable of a script-defined class (`Class Slider Seeker;`), the
  /// index of the variable standing for the class, which gets the events.
  int? subclassOf;

  /// The name (lower-cased) of the script-defined class the variable was
  /// declared with, if any.
  String? alias;

  /// Whether the name is only visible because a function declaration gave
  /// it to a parameter; a real declaration takes it over.
  bool fromDeclaration = false;
}

class _Function {
  _Function(this.name, this.returns, this.params);

  final String name;
  _Type? returns;
  List<_Var> params;
  int? address;
  final List<int> calls = [];
}

class _Param {
  const _Param(this.type, this.klass, this.name, [this.alias]);

  /// The script-defined class the parameter is declared with, if any.
  final String? alias;

  final String type;
  final String? klass;
  final _Tok? name;
}

(MakiClassInfo?, MakiMemberInfo?) _findMember(
  Map<String, MakiClassInfo> classes,
  String? classKey,
  String name,
) {
  var key = classKey;
  while (key != null) {
    final info = classes[key];
    if (info == null) return (null, null);
    final member = info.members[name];
    if (member != null) return (info, member);
    key = info.parent;
  }
  return (null, null);
}

const Set<String> _basicTypes = {
  "int",
  "float",
  "double",
  "boolean",
  "string",
  "any",
  "bool",
};

/// Compiles a token stream into a `.maki` binary; see [compileMaki].
class _Compiler {
  _Compiler(this._tokens, this._classes, this._errors, {required this._debug}) {
    _system = _newVar("object", "system")
      ..isGlobal = true
      ..isStatic = true;
    _globals["system"] = _system;
    _nameVariable(_system, "system");
    // Set by the headers' version check, which the runtime does not need.
    _globals["__deprecated_runtime"] = _newVar("int")..isGlobal = true;
  }

  final List<_Tok> _tokens;
  final Map<String, MakiClassInfo> _classes;

  // What the debugger sidecar is made of; nothing is collected unless asked.
  final bool _debug;
  final List<String> _debugFiles = [];
  final List<MakiLineEntry> _debugLines = [];
  final List<MakiFunctionEntry> _debugFunctions = [];
  final Map<int, MakiVariableEntry> _debugVariables = {};
  String? _debugFunction;

  /// The errors found; the compiler goes on after one to find the next.
  final List<MakiCompileError> _errors;
  int _pos = 0;
  final List<_Var> _variables = [];
  final List<(String, String)> _imports = [];
  final Map<(String, String), int> _importIndex = {};
  final List<String> _classIds = [];
  final List<(int, int, int)> _events = [];
  final Map<String, _Var> _globals = {};
  final Map<String, _Function> _functions = {};

  /// Class names that stand for another class: `Class Slider Seeker;` in a
  /// script, `define Component WindowHolder` in the headers.
  final Map<String, String> _aliases = {};

  /// The variable standing for each script-defined class (`Class` lines),
  /// by lower-cased name; the events of the class are bound to it.
  final Map<String, _Var> _classVars = {};

  /// The script-defined class each script-defined class extends.
  final Map<String, String> _classParents = {};

  /// The member variables declared with `Member Type Class.name;`, by
  /// lower-cased class and member name.
  final Map<String, Map<String, ({_Type type, String name})>> _members = {};

  /// The classes the headers declare with one ready-made instance, such as
  /// `WinampConfig` or `Application`, named in lower case.
  final Set<String> _predeclared = {};

  /// The object whose event handler is being compiled, if any: a call with
  /// no object inside it goes to that object when it has such a member.
  _Var? _handlerObject;
  Map<String, _Var> _scope = {};
  final Map<(String, Object), _Var> _constants = {};
  final List<(List<int>, List<int>)> _loops = [];
  _Function? _current;
  late final _Var _system;

  // The code, patched in place.
  final List<int> _bytes = [];

  /// The members the script uses that the runtime does not name, as
  /// messages. Members of classes the script defines itself are not asked
  /// about, and neither is `System`'s own script-loaded and unloading events.
  List<String> unimplemented() {
    final handled = {for (final (_, import, _) in _events) import};
    final messages = <String>[];
    for (final (i, (klass, name)) in _imports.indexed) {
      if (makiRuntimeNames.contains(name)) continue;
      final member = _classes[klass]?.members[name];
      final label = "${_classes[klass]?.name ?? klass}.${member?.name ?? name}";
      messages.add(
        handled.contains(i)
            ? "$label is not implemented by Amped's runtime; its handler never runs"
            : "$label is not implemented by Amped's runtime; calls to it do nothing",
      );
    }
    return messages;
  }

  /// The functions (lower-cased) defined with no return type whose body
  /// returns a value. Calls compiled before the definition need to know.
  late final Set<String> _untypedReturning = _findUntypedReturning();

  Set<String> _findUntypedReturning() {
    final found = <String>{};
    var depth = 0;
    String? function;
    for (var i = 0; i < _tokens.length; i++) {
      final tok = _tokens[i];
      if (tok.kind == _Kind.op && tok.value == "{") {
        depth++;
      } else if (tok.kind == _Kind.op && tok.value == "}") {
        depth--;
        if (depth == 0) function = null;
      } else if (depth == 0) {
        // `name(` right after the end of what precedes it: a definition with
        // no type (or a declaration, which has no body to return from).
        final starts =
            i == 0 || const {";", "}"}.contains(_tokens[i - 1].value);
        if (starts && tok.kind == _Kind.id && _tokens[i + 1].value == "(") {
          function = tok.value.toLowerCase();
        } else if (tok.value == ";") {
          function = null;
        }
      } else if (function != null &&
          tok.kind == _Kind.id &&
          tok.value.toLowerCase() == "return" &&
          _tokens[i + 1].value != ";") {
        found.add(function);
      }
    }
    return found;
  }

  Uint8List? compile() {
    while (_peek().kind != _Kind.eof) {
      try {
        _topLevel();
      } on MakiCompileError catch (error) {
        _errors.add(error);
        _loops.clear();
        _current = null;
        _handlerObject = null;
        _skipDeclaration();
      }
    }
    // What is declared and never defined follows from what the errors left
    // out, so it is only said of a script that has none.
    if (_errors.isNotEmpty) return null;
    for (final func in _functions.values) {
      if (func.address == null) {
        if (func.calls.isNotEmpty) {
          throw MakiCompileError(
            "function ${func.name} is declared but never defined",
          );
        }
        continue;
      }
      for (final at in func.calls) {
        _patch(at, func.address);
      }
    }
    return _image();
  }

  // -- tokens
  _Tok _peek([int ahead = 0]) =>
      _tokens[(_pos + ahead).clamp(0, _tokens.length - 1)];

  _Tok _next() => _tokens[_pos++];

  Never _error(String message, [_Tok? tok]) {
    final at = tok ?? _peek();
    throw MakiCompileError(
      "${at.where}: $message",
      path: at.file.isEmpty ? null : at.file,
      line: at.line == 0 ? null : at.line,
      column: at.column == 0 ? null : at.column,
      length: at.length,
      text: message,
    );
  }

  /// After an error in a declaration: skips to the end of it, a `;` or the
  /// `}` that closes its body, and always moves past at least one token.
  void _skipDeclaration() {
    var depth = 0;
    while (_peek().kind != _Kind.eof) {
      final tok = _next();
      if (tok.kind != _Kind.op) continue;
      if (tok.value == "{") {
        depth++;
      } else if (tok.value == "}") {
        depth--;
        if (depth <= 0) return;
      } else if (tok.value == ";" && depth == 0) {
        return;
      }
    }
  }

  /// After an error in a statement: skips to the end of it, past a `;`, or
  /// up to the `}` that closes the block it is in, and moves past at least
  /// one token unless that is the `}`.
  void _skipStatement() {
    var depth = 0;
    while (_peek().kind != _Kind.eof) {
      final tok = _peek();
      if (tok.kind == _Kind.op) {
        if (tok.value == "{") {
          depth++;
        } else if (tok.value == "}") {
          if (depth == 0) return;
          depth--;
        } else if (tok.value == ";" && depth == 0) {
          _next();
          return;
        }
      }
      _next();
    }
  }

  bool _accept(String value) {
    final tok = _peek();
    if (tok.value == value && (tok.kind == _Kind.op || tok.kind == _Kind.id)) {
      _pos++;
      return true;
    }
    return false;
  }

  bool _acceptWord(String word) {
    final tok = _peek();
    if (tok.kind == _Kind.id && tok.value.toLowerCase() == word) {
      _pos++;
      return true;
    }
    return false;
  }

  void _expect(String value) {
    final tok = _next();
    if (tok.value != value) {
      _error("expected '$value', found '${tok.value}'", tok);
    }
  }

  _Tok _ident() {
    final tok = _next();
    if (tok.kind != _Kind.id) {
      _error("expected a name, found '${tok.value}'", tok);
    }
    return tok;
  }

  // -- types and variables
  _Var _newVar(String type, [String? klass]) {
    final variable = _Var(_variables.length, type, klass);
    _variables.add(variable);
    // The class table is written before the variables, so every class a
    // variable has must be in it by now.
    if (klass != null) _classId(klass);
    return variable;
  }

  (String, String?)? _parseType([_Tok? tok]) {
    final t = tok ?? _peek();
    if (t.kind != _Kind.id) return null;
    final name = t.value.toLowerCase();
    if (const {
      "int",
      "boolean",
      "float",
      "double",
      "string",
      "any",
    }.contains(name)) {
      return (name, null);
    }
    if (name == "bool") return ("boolean", null);
    if (name == "void") return ("void", null);
    final key = _aliases[name] ?? name;
    if (_classes.containsKey(key)) return ("object", key);
    return null;
  }

  int _classId(String key) {
    if (!_classIds.contains(key)) _classIds.add(key);
    return 0x100 + _classIds.indexOf(key);
  }

  _Var _constant(String type, Object value) {
    return _constants.putIfAbsent((type, value), () {
      final variable = _newVar(type)..initial = value;
      return variable;
    });
  }

  int _importOf(String classKey, String name) {
    return _importIndex.putIfAbsent((classKey, name), () {
      _imports.add((classKey, name));
      _classId(classKey);
      return _imports.length - 1;
    });
  }

  // -- debugger sidecar
  /// Notes that the code emitted from here on comes from [tok].
  void _markLine(_Tok tok) {
    if (!_debug || tok.line == 0) return;
    var file = _debugFiles.indexOf(tok.file);
    if (file < 0) {
      file = _debugFiles.length;
      _debugFiles.add(tok.file);
    }
    final offset = _bytes.length;
    // Two marks at one offset: the later one is the statement that runs.
    if (_debugLines.isNotEmpty && _debugLines.last.offset == offset) {
      _debugLines.removeLast();
    }
    _debugLines.add(MakiLineEntry(offset, file, tok.line, tok.column));
  }

  void _nameVariable(_Var variable, String name, {bool isParameter = false}) {
    if (!_debug) return;
    _debugVariables[variable.index] = MakiVariableEntry(
      variable.index,
      name,
      isParameter || !variable.isGlobal ? _debugFunction : null,
      isParameter,
    );
  }

  void _endFunction(String name, int start) {
    if (!_debug) return;
    _debugFunctions.add(MakiFunctionEntry(name, start, _bytes.length));
    _debugFunction = null;
  }

  /// The sidecar, or null when it was not asked for.
  MakiDebugInfo? debugInfo() => !_debug
      ? null
      : MakiDebugInfo(
          files: _debugFiles,
          lines: _debugLines,
          functions: _debugFunctions,
          variables: [
            for (final key in _debugVariables.keys.toList()..sort())
              _debugVariables[key]!,
          ],
        );

  // -- emitting
  void _emit(int op, [int? operand]) {
    _bytes.add(op);
    if (operand != null) _bytes.addAll(_int32(operand));
  }

  static List<int> _int32(int value) =>
      (ByteData(4)..setInt32(0, value, Endian.little)).buffer.asUint8List();

  int _emitJump(int op) {
    _emit(op, 0);
    return _bytes.length - 4;
  }

  void _patch(int at, [int? target]) {
    final to = target ?? _bytes.length;
    final bytes = _int32(to - (at + 4));
    for (var i = 0; i < 4; i++) {
      _bytes[at + i] = bytes[i];
    }
  }

  void _jumpTo(int op, int target) {
    _emit(op, 0);
    _patch(_bytes.length - 4, target);
  }

  // -- program
  void _topLevel() {
    if (_acceptWord("global")) {
      _declare(isGlobal: true);
      return;
    }
    if (_acceptWord("function")) {
      _functionDeclaration();
      return;
    }
    if (_peek().value == "." && _peek(1).kind == _Kind.id) {
      // An assembler directive of the headers (`.CODE`, `.STACKPROT`).
      _pos += 2;
      return;
    }
    if (_acceptWord("extern")) {
      _externDeclaration();
      return;
    }
    if (_acceptWord("define")) {
      // `define Alias Class`, as the headers write it, with no semicolon.
      final alias = _ident();
      final target = _ident();
      _accept(";");
      _aliases[alias.value.toLowerCase()] =
          _aliases[target.value.toLowerCase()] ?? target.value.toLowerCase();
      return;
    }
    if (_acceptWord("member")) {
      final parsed = _parseType();
      if (parsed == null) _error("unknown type '${_peek().value}'");
      _next();
      final owner = _ident();
      _expect(".");
      final name = _ident();
      _expect(";");
      (_members[owner.value.toLowerCase()] ??= {})[name.value.toLowerCase()] = (
        type: _Type(parsed.$1, parsed.$2),
        name: name.value,
      );
      return;
    }
    if (_acceptWord("class")) {
      final parent = _ident();
      final name = _ident();
      _expect(";");
      final key =
          _aliases[parent.value.toLowerCase()] ?? parent.value.toLowerCase();
      if (!_classes.containsKey(key)) {
        _error("unknown class ${parent.value}", parent);
      }
      _aliases[name.value.toLowerCase()] = key;
      // A class of a script-defined class extends it: its objects run the
      // handlers of both.
      final parentAlias = parent.value.toLowerCase();
      _classVars[name.value.toLowerCase()] = _newVar("object", key)
        ..subclassOf = _classVars[parentAlias]?.index
        ..alias = name.value.toLowerCase();
      if (_classVars.containsKey(parentAlias)) {
        _classParents[name.value.toLowerCase()] = parentAlias;
      }
      return;
    }
    final tok = _peek();
    if (tok.kind == _Kind.id && _peek(1).value == ".") {
      _eventHandler();
      return;
    }
    if (_parseType(tok) != null &&
        _peek(1).kind == _Kind.id &&
        _peek(2).value == "(") {
      _functionDefinition();
      return;
    }
    if (tok.kind == _Kind.id && _peek(1).value == "(") {
      _functionDefinition();
      return;
    }
    _error("unexpected '${tok.value}'");
  }

  /// An `extern` line of a header. The class library is built in, so the
  /// line is skipped, except that it says which classes have an instance
  /// ready-made (`_predecl`).
  void _externDeclaration() {
    final predeclared = _peek().value.toLowerCase() == "class";
    var sawPredecl = false;
    _Tok? last;
    while (_peek().value != ";") {
      if (_peek().kind == _Kind.eof) _error("missing ';' after extern");
      last = _next();
      if (last.value == "_predecl") sawPredecl = true;
    }
    _next();
    if (predeclared && sawPredecl && last != null) {
      _predeclared.add(last.value.toLowerCase());
    }
  }

  _Var? table0(String name) => _globals[name.toLowerCase()];

  void _declare({required bool isGlobal}) {
    final parsed = _parseType();
    if (parsed == null) _error("unknown type '${_peek().value}'");
    final typeName = _next().value.toLowerCase();
    final (type, klass) = parsed;
    while (true) {
      final name = _ident();
      final existing = isGlobal ? table0(name.value) : null;
      if (existing != null &&
          !existing.fromDeclaration &&
          existing.type == type &&
          existing.klass == klass) {
        // The same global declared again (the original compiler allows it).
        if (_accept("=")) existing.initial = _literalValue();
        if (!_accept(",")) break;
        continue;
      }
      final variable = _newVar(type, klass)
        ..isGlobal = isGlobal
        ..subclassOf = _classVars[typeName]?.index
        ..alias = _classVars.containsKey(typeName) ? typeName : null;
      final table = isGlobal ? _globals : _scope;
      // A local may be declared again in another block of the function.
      if (isGlobal &&
          table.containsKey(name.value.toLowerCase()) &&
          !table[name.value.toLowerCase()]!.fromDeclaration) {
        _error("${name.value} is already declared", name);
      }
      table[name.value.toLowerCase()] = variable;
      _nameVariable(variable, name.value);
      if (_accept("=")) {
        if (isGlobal) {
          variable.initial = _literalValue();
        } else {
          _assignable();
          _emit(_Op.pop, variable.index);
        }
      }
      if (!_accept(",")) break;
    }
    _expect(";");
  }

  Object _literalValue() {
    final negative = _accept("-");
    final tok = _next();
    final Object value;
    switch (tok.kind) {
      case _Kind.int:
        value = int.parse(tok.value);
      case _Kind.hex:
        value = int.parse(tok.value.substring(2), radix: 16);
      case _Kind.float:
        value = double.parse(tok.value);
      case _Kind.string:
        return _unescape(tok.value);
      case _:
        _error("a literal is expected here", tok);
    }
    if (!negative) return value;
    return value is int ? -value : -(value as double);
  }

  void _functionDeclaration() {
    _Type? returns;
    final parsed = _parseType();
    if (parsed != null) {
      _next();
      returns = _Type(parsed.$1, parsed.$2);
    }
    final name = _ident();
    if (parsed == null &&
        _untypedReturning.contains(name.value.toLowerCase())) {
      returns = const _Type("any");
    }
    _expect("(");
    final params = _paramList();
    _expect(")");
    _expect(";");
    _functions.putIfAbsent(name.value.toLowerCase(), () {
      final vars = [for (final p in params) _newVar(p.type, p.klass)];
      // The original compiler makes the names a declaration gives its
      // parameters visible to the whole script, and scripts rely on it.
      for (var i = 0; i < params.length; i++) {
        final param = params[i].name;
        if (param == null) continue;
        vars[i].isGlobal = true;
        vars[i].fromDeclaration = true;
        _globals.putIfAbsent(param.value.toLowerCase(), () {
          _nameVariable(vars[i], param.value);
          return vars[i];
        });
      }
      return _Function(
        name.value,
        returns != null && returns.type != "void" ? returns : null,
        vars,
      );
    });
  }

  List<_Param> _paramList() {
    final params = <_Param>[];
    if (_peek().value == ")") return params;
    while (true) {
      final parsed = _parseType();
      if (parsed == null) _error("unknown type '${_peek().value}'");
      final typeName = _next().value.toLowerCase();
      final name = _peek().kind == _Kind.id ? _ident() : null;
      params.add(
        _Param(
          parsed.$1,
          parsed.$2,
          name,
          _classVars.containsKey(typeName) ? typeName : null,
        ),
      );
      if (!_accept(",")) break;
    }
    return params;
  }

  List<_Var> _beginFunction(
    String name,
    List<_Param> params, [
    List<_Var>? declared,
  ]) {
    _scope = {};
    _debugFunction = name;
    final vars = <_Var>[];
    for (final (i, p) in params.indexed) {
      final variable = declared != null && declared.length == params.length
          ? declared[i]
          : _newVar(p.type, p.klass);
      variable.alias = p.alias;
      if (p.name != null) {
        _scope[p.name!.value.toLowerCase()] = variable;
        _nameVariable(variable, p.name!.value, isParameter: true);
      }
      vars.add(variable);
    }
    // The first argument is on top of the stack.
    for (final variable in vars) {
      _emit(_Op.pop, variable.index);
    }
    return vars;
  }

  void _functionDefinition() {
    _Type? returns;
    final parsed = _parseType();
    if (parsed != null && _peek(1).kind == _Kind.id) {
      _next();
      returns = _Type(parsed.$1, parsed.$2);
    }
    final name = _ident();
    _expect("(");
    final params = _paramList();
    _expect(")");
    final declared = _functions[name.value.toLowerCase()];
    if (parsed == null &&
        declared?.returns == null &&
        _untypedReturning.contains(name.value.toLowerCase())) {
      returns = const _Type("any");
    }
    final effective = returns != null && returns.type != "void"
        ? returns
        : null;
    final _Function func;
    if (declared != null && declared.address == null) {
      func = declared;
      func.returns = effective ?? declared.returns;
    } else {
      // A second definition replaces the first (a script overriding the
      // stub of a library); calls made so far go to the new one.
      func = _Function(name.value, effective ?? declared?.returns, []);
      if (declared != null) func.calls.addAll(declared.calls);
      _functions[name.value.toLowerCase()] = func;
    }
    func.address = _bytes.length;
    _markLine(name);
    func.params = _beginFunction(name.value, params, declared?.params);
    _current = func;
    _block();
    _markLine(_tokens[_pos - 1]);
    if (func.returns != null) {
      _emit(_Op.push, _constant("int", 0).index);
    }
    _emit(_Op.ret);
    _endFunction(name.value, func.address!);
    _current = null;
  }

  void _eventHandler() {
    final object = _next();
    _expect(".");
    final event = _ident();
    // `Seeker.onX()` with a class for the object handles the event for every
    // object of that class.
    final variable =
        _scope[object.value.toLowerCase()] == null &&
            _globals[object.value.toLowerCase()] == null
        ? (_classVars[object.value.toLowerCase()] ?? _lookup(object))
        : _lookup(object);
    if (variable.klass == null) {
      _error("${object.value} is not an object", object);
    }
    final (klass, member) = _findMember(
      _classes,
      variable.klass,
      event.value.toLowerCase(),
    );
    if (member == null || klass == null) {
      _error(
        "${_classes[variable.klass]?.name ?? variable.klass} has no event ${event.value}",
        event,
      );
    }
    _expect("(");
    final params = _paramList();
    _expect(")");
    final address = _bytes.length;
    final handlerName = "${object.value}.${event.value}";
    _markLine(object);
    _beginFunction(handlerName, params);
    _current = null;
    _handlerObject = variable;
    _block();
    _handlerObject = null;
    _markLine(_tokens[_pos - 1]);
    _emit(_Op.ret);
    _endFunction(handlerName, address);
    _events.add((
      variable.index,
      _importOf(variable.klass!, event.value.toLowerCase()),
      address,
    ));
  }

  // -- statements
  _Var _lookup(_Tok tok) {
    final name = tok.value.toLowerCase();
    // A script-defined class used as a value is the object whose handler is
    // running (`Seeker.getPosition()` inside `Seeker.onSetPosition`).
    final found = _scope[name] ?? _globals[name] ?? _classVars[name];
    if (found != null) return found;
    if (_predeclared.contains(name) && _classes.containsKey(name)) {
      return _globals[name] = _newVar("object", name)
        ..isGlobal = true
        ..isStatic = true;
    }
    _error("${tok.value} is not declared", tok);
  }

  void _block() {
    _expect("{");
    while (_peek().value != "}") {
      if (_peek().kind == _Kind.eof) _error("missing '}'");
      final loops = _loops.length;
      try {
        _statement();
      } on MakiCompileError catch (error) {
        _errors.add(error);
        _loops.length = loops;
        _skipStatement();
      }
    }
    _expect("}");
  }

  void _statement() {
    final tok = _peek();
    final word = tok.kind == _Kind.id ? tok.value.toLowerCase() : "";
    final isBlock =
        tok.kind == _Kind.op && (tok.value == "{" || tok.value == ";");
    if (!isBlock) _markLine(tok);
    if (tok.value == "{" && tok.kind == _Kind.op) {
      _block();
    } else if (tok.value == ";" && tok.kind == _Kind.op) {
      _next();
    } else if (word == "if") {
      _ifStatement();
    } else if (word == "while") {
      _whileStatement();
    } else if (word == "for") {
      _forStatement();
    } else if (word == "return") {
      _next();
      final current = _current;
      if (current != null && current.returns != null && _peek().value != ";") {
        _expression();
      } else if (current != null && current.returns != null) {
        _emit(_Op.push, _constant("int", 0).index);
      } else if (current == null && _peek().value != ";") {
        // An event handler answering the event (`return 1;`).
        _expression();
      } else if (_peek().value != ";") {
        _error("this function returns nothing");
      }
      _expect(";");
      _emit(_Op.ret);
    } else if (word == "break") {
      _next();
      _expect(";");
      if (_loops.isEmpty) _error("break outside a loop", tok);
      _loops.last.$1.add(_emitJump(_Op.jmp));
    } else if (word == "continue") {
      _next();
      _expect(";");
      if (_loops.isEmpty) _error("continue outside a loop", tok);
      _loops.last.$2.add(_emitJump(_Op.jmp));
    } else if (word == "complete") {
      _next();
      _expect(";");
      _emit(_Op.cmplt);
    } else if (word == "delete") {
      _next();
      _expression();
      _expect(";");
      _emit(_Op.delete);
      _emit(_Op.popi);
    } else if (_parseType(tok) != null && _peek(1).kind == _Kind.id) {
      _declare(isGlobal: false);
    } else {
      _simpleStatement();
      _expect(";");
    }
  }

  void _ifStatement() {
    _next();
    _expect("(");
    _assignable();
    _expect(")");
    final skip = _emitJump(_Op.jiz);
    _statement();
    if (_acceptWord("else")) {
      final end = _emitJump(_Op.jmp);
      _patch(skip);
      _statement();
      _patch(end);
    } else {
      _patch(skip);
    }
  }

  void _whileStatement() {
    _next();
    final start = _bytes.length;
    _expect("(");
    _assignable();
    _expect(")");
    final skip = _emitJump(_Op.jiz);
    _loops.add(([], []));
    _statement();
    final (breaks, continues) = _loops.removeLast();
    for (final at in continues) {
      _patch(at, start);
    }
    _jumpTo(_Op.jmp, start);
    _patch(skip);
    for (final at in breaks) {
      _patch(at);
    }
  }

  void _forStatement() {
    _next();
    _expect("(");
    final tok = _peek();
    if (_parseType(tok) != null && _peek(1).kind == _Kind.id) {
      _declare(isGlobal: false);
    } else {
      if (tok.value != ";") _simpleStatement();
      _expect(";");
    }
    final start = _bytes.length;
    int? skip;
    if (_peek().value != ";") {
      _expression();
      skip = _emitJump(_Op.jiz);
    }
    _expect(";");
    // The step is compiled after the body, so remember where it is.
    final stepStart = _pos;
    var depth = 0;
    while (!(_peek().value == ")" && depth == 0)) {
      if (_peek().kind == _Kind.eof) _error("missing ')'");
      if (_peek().value == "(") depth++;
      if (_peek().value == ")") depth--;
      _next();
    }
    final stepEnd = _pos;
    _expect(")");
    _loops.add(([], []));
    _statement();
    final (breaks, continues) = _loops.removeLast();
    for (final at in continues) {
      _patch(at);
    }
    final after = _pos;
    _pos = stepStart;
    if (_pos != stepEnd) _simpleStatement();
    _pos = after;
    _jumpTo(_Op.jmp, start);
    if (skip != null) _patch(skip);
    for (final at in breaks) {
      _patch(at);
    }
  }

  /// An assignment, an increment or a call, its value dropped.
  void _simpleStatement() {
    final tok = _peek();
    if (_memberStatement()) return;
    if (tok.kind == _Kind.id &&
        const {"=", "+=", "-=", "*=", "/="}.contains(_peek(1).value)) {
      final variable = _lookup(_next());
      final op = _next().value;
      if (op != "=") _emit(_Op.push, variable.index);
      _assignable();
      if (op != "=") {
        _emit(
          const {
            "+=": _Op.add,
            "-=": _Op.sub,
            "*=": _Op.mul,
            "/=": _Op.div,
          }[op]!,
        );
      }
      _emit(_Op.pop, variable.index);
      return;
    }
    if (tok.kind == _Kind.id &&
        (_peek(1).value == "++" || _peek(1).value == "--")) {
      final variable = _lookup(_next());
      _emit(_Op.push, variable.index);
      _emit(_next().value == "++" ? _Op.incs : _Op.decs);
      _emit(_Op.popi);
      return;
    }
    _expression();
    _emit(_Op.popi);
  }

  /// `object.member = value`, `+=`, `++` and the like on a member variable
  /// of a script-defined class. Returns false when the statement is not one.
  bool _memberStatement() {
    final owner = _peek();
    if (owner.kind != _Kind.id ||
        _peek(1).value != "." ||
        _peek(2).kind != _Kind.id) {
      return false;
    }
    final op = _peek(3).value;
    const assignments = {"=", "+=", "-=", "*=", "/=", "++", "--"};
    if (_peek(3).kind != _Kind.op || !assignments.contains(op)) return false;
    final variable =
        _scope[owner.value.toLowerCase()] ??
        _globals[owner.value.toLowerCase()];
    final member = variable == null
        ? null
        : _memberOf(variable.alias, _peek(2).value, owner.value.toLowerCase());
    if (variable == null || member == null) return false;
    _pos += 4;
    void target() {
      _emit(_Op.push, variable.index);
      _emitMember(member);
    }

    target();
    if (op == "++" || op == "--") {
      _emit(op == "++" ? _Op.incs : _Op.decs);
      _emit(_Op.popi);
      return true;
    }
    if (op != "=") target();
    _assignable();
    if (op != "=") {
      _emit(
        const {
          "+=": _Op.add,
          "-=": _Op.sub,
          "*=": _Op.mul,
          "/=": _Op.div,
        }[op]!,
      );
    }
    _emit(_Op.set);
    _emit(_Op.popi);
    return true;
  }

  // -- expressions: each leaves one value on the stack and returns its type
  _Type _expression() => _orExpr();

  /// An expression that may itself be an assignment (`a = b = 1`), which
  /// leaves the assigned value.
  _Type _assignable() {
    final tok = _peek();
    if (tok.kind == _Kind.id &&
        _peek(1).value == "=" &&
        _peek(1).kind == _Kind.op) {
      final variable = _lookup(_next());
      _next();
      _assignable();
      _emit(_Op.pop, variable.index);
      _emit(_Op.push, variable.index);
      return _Type(variable.type, variable.klass);
    }
    return _expression();
  }

  _Type _orExpr() {
    var left = _andExpr();
    while (_peek().value == "||" && _peek().kind == _Kind.op) {
      _next();
      final trueAt = _emitJump(_Op.jnz);
      _andExpr();
      final end = _emitJump(_Op.jmp);
      _patch(trueAt);
      _emit(_Op.push, _constant("int", 1).index);
      _patch(end);
      left = _Type.int_;
    }
    return left;
  }

  _Type _andExpr() {
    var left = _binary(_bitOr, const {});
    while (_peek().value == "&&" && _peek().kind == _Kind.op) {
      _next();
      final falseAt = _emitJump(_Op.jiz);
      _bitOr();
      final end = _emitJump(_Op.jmp);
      _patch(falseAt);
      _emit(_Op.push, _constant("int", 0).index);
      _patch(end);
      left = _Type.int_;
    }
    return left;
  }

  _Type _binary(_Type Function() sub, Map<String, int> table) {
    var left = sub();
    while (_peek().kind == _Kind.op && table.containsKey(_peek().value)) {
      final op = _next().value;
      final right = sub();
      _emit(table[op]!);
      left = _arithType(left, right, op);
    }
    return left;
  }

  _Type _arithType(_Type a, _Type b, String op) {
    if (const {"==", "!=", "<", "<=", ">", ">="}.contains(op))
      return _Type.int_;
    if (a.type == "string" || b.type == "string") return const _Type("string");
    if (a.type == "double" || b.type == "double") return const _Type("double");
    if (a.type == "float" || b.type == "float") return const _Type("float");
    return a;
  }

  _Type _bitOr() => _binary(_bitXor, const {"|": _Op.or});
  _Type _bitXor() => _binary(_bitAnd, const {"^": _Op.xor});
  _Type _bitAnd() => _binary(_equality, const {"&": _Op.and});
  _Type _equality() => _binary(_relational, const {"==": _Op.eq, "!=": _Op.ne});
  _Type _relational() => _binary(
    _shift,
    const {"<": _Op.lt, "<=": _Op.le, ">": _Op.gt, ">=": _Op.ge},
  );
  _Type _shift() => _binary(_additive, const {"<<": _Op.shl, ">>": _Op.shr});
  _Type _additive() => _binary(_term, const {"+": _Op.add, "-": _Op.sub});
  _Type _term() =>
      _binary(_unary, const {"*": _Op.mul, "/": _Op.div, "%": _Op.mod});

  _Type _unary() {
    final tok = _peek();
    if (tok.kind == _Kind.op) {
      if (tok.value == "!") {
        _next();
        _unary();
        _emit(_Op.not);
        return _Type.int_;
      }
      if (tok.value == "~") {
        _next();
        final t = _unary();
        _emit(_Op.bnot);
        return t;
      }
      if (tok.value == "-") {
        _next();
        final nxt = _peek();
        if (nxt.kind == _Kind.int ||
            nxt.kind == _Kind.float ||
            nxt.kind == _Kind.hex) {
          _pos--;
          return _primary();
        }
        final t = _unary();
        _emit(_Op.neg);
        return t;
      }
    }
    return _postfix();
  }

  /// The declaration of member variable [name] of the script-defined class
  /// [alias] or one it extends, or null.
  ({_Type type, String name})? _memberOf(
    String? alias,
    String name, [
    String? owner,
  ]) {
    // `Member int image.height;` names a variable, not a class.
    final own = owner == null ? null : _members[owner]?[name.toLowerCase()];
    if (own != null) return own;
    var at = alias;
    while (at != null) {
      final found = _members[at]?[name.toLowerCase()];
      if (found != null) return found;
      at = _classParents[at];
    }
    return null;
  }

  /// The object on the stack and member variable [member] of it: leaves the
  /// variable (`UMV`), to be read or assigned.
  void _emitMember(({_Type type, String name}) member) {
    _emit(_Op.push, _constant("string", member.name).index);
    final type = member.type;
    _emit(
      _Op.umv,
      type.type == "object" && type.klass != null
          ? _classId(type.klass!)
          : const {
              "int": 2,
              "float": 3,
              "double": 4,
              "boolean": 5,
              "string": 6,
              "any": 8,
            }[type.type]!,
    );
  }

  _Type _postfix() {
    var t = _primary();
    while (_peek().value == "." && _peek().kind == _Kind.op) {
      _next();
      final name = _ident();
      final member = _peek().value == "("
          ? null
          : _memberOf(t.alias, name.value, t.owner);
      if (member != null) {
        _emitMember(member);
        t = member.type;
      } else {
        t = _callMember(t, name);
      }
    }
    return t;
  }

  _Type _primary() {
    final tok = _next();
    if (tok.kind == _Kind.op && tok.value == "(") {
      final t = _assignable();
      _expect(")");
      return t;
    }
    if (tok.kind == _Kind.op && tok.value == "-") {
      return _number(_next(), negative: true);
    }
    if (tok.kind == _Kind.int ||
        tok.kind == _Kind.float ||
        tok.kind == _Kind.hex) {
      return _number(tok, negative: false);
    }
    if (tok.kind == _Kind.string) {
      _emit(_Op.push, _constant("string", _unescape(tok.value)).index);
      return const _Type("string");
    }
    if (tok.kind != _Kind.id) _error("unexpected '${tok.value}'", tok);
    final word = tok.value.toLowerCase();
    if (word == "true" || word == "false") {
      _emit(_Op.push, _constant("int", word == "true" ? 1 : 0).index);
      return const _Type("boolean");
    }
    if (word == "null") {
      _emit(_Op.push, _constant("int", 0).index);
      return const _Type("object");
    }
    if (word == "new") {
      final name = _ident();
      final key =
          _aliases[name.value.toLowerCase()] ?? name.value.toLowerCase();
      if (!_classes.containsKey(key)) {
        _error("unknown class ${name.value}", name);
      }
      _emit(_Op.new_, _classId(key) - 0x100);
      return _Type("object", key);
    }
    if (_peek().value == "(") return _callFunction(tok);
    final variable = _lookup(tok);
    if (_peek().value == "=" && _peek().kind == _Kind.op) {
      // An assignment in the middle of a condition (`a && b = f()`), which
      // takes everything to its right.
      _next();
      _assignable();
      _emit(_Op.pop, variable.index);
    }
    _emit(_Op.push, variable.index);
    return _Type(
      variable.type,
      variable.klass,
      variable.alias,
      tok.value.toLowerCase(),
    );
  }

  _Type _number(_Tok tok, {required bool negative}) {
    final Object value;
    switch (tok.kind) {
      case _Kind.int:
        value = int.parse(tok.value);
      case _Kind.hex:
        value = int.parse(tok.value.substring(2), radix: 16);
      case _Kind.float:
        value = double.parse(tok.value);
      case _:
        _error("a number is expected", tok);
    }
    final signed = !negative
        ? value
        : (value is int ? -value : -(value as double));
    final type = tok.kind == _Kind.float ? "float" : "int";
    _emit(_Op.push, _constant(type, signed).index);
    return _Type(type);
  }

  /// Pushes the arguments last first, so the first is on top.
  int _arguments() {
    _expect("(");
    if (_peek().value == ")") {
      _next();
      return 0;
    }
    final spans = <(int, int)>[];
    var depth = 0;
    var begin = _pos;
    while (true) {
      final tok = _next();
      if (tok.kind == _Kind.eof) _error("unterminated call");
      // A call ends before a `;` or a brace: the `)` is missing, and the
      // statement or block it is in goes on from there.
      if (tok.kind == _Kind.op && const {";", "{", "}"}.contains(tok.value)) {
        _pos--;
        _error("missing ')'", tok);
      }
      if (tok.kind == _Kind.op && (tok.value == "(" || tok.value == "[")) {
        depth++;
      } else if (tok.kind == _Kind.op &&
          (tok.value == ")" || tok.value == "]")) {
        if (depth == 0) {
          spans.add((begin, _pos - 1));
          break;
        }
        depth--;
      } else if (tok.kind == _Kind.op && tok.value == "," && depth == 0) {
        spans.add((begin, _pos - 1));
        begin = _pos;
      }
    }
    final end = _pos;
    for (final (from, to) in spans.reversed) {
      _pos = from;
      _expression();
      if (_pos != to) _error("unexpected token in an argument");
    }
    _pos = end;
    return spans.length;
  }

  _Type _callFunction(_Tok tok) {
    final name = tok.value.toLowerCase();
    final func = _functions[name];
    if (func != null) {
      final count = _arguments();
      if (count != func.params.length) {
        _error("${tok.value} takes ${func.params.length} arguments", tok);
      }
      _emit(_Op.callc, 0);
      func.calls.add(_bytes.length - 4);
      if (func.returns != null) return func.returns!;
      // A void call leaves nothing; the statement's POPI needs one.
      _emit(_Op.push, _constant("int", 0).index);
      return _Type.void_;
    }
    final handler = _handlerObject;
    if (handler != null) {
      final (klass, member) = _findMember(_classes, handler.klass, name);
      if (member != null && klass != null) {
        _emit(_Op.push, handler.index);
        return _finishCall(handler.klass!, member, tok);
      }
    }
    final (klass, member) = _findMember(_classes, "system", name);
    if (member == null) _error("unknown function ${tok.value}", tok);
    _emit(_Op.push, _system.index);
    return _finishCall(klass?.name.toLowerCase() ?? "system", member, tok);
  }

  _Type _callMember(_Type target, _Tok name) {
    final key = name.value.toLowerCase();
    final classKey = target.klass;
    var (klass, member) = classKey == null
        ? (null, null)
        : _findMember(_classes, classKey, key);
    if (member == null) {
      // An untyped object: look for the member anywhere.
      for (final candidate in _classes.values) {
        final found = candidate.members[key];
        if (found != null) {
          klass = candidate;
          member = found;
          break;
        }
      }
    }
    if (member == null) _error("unknown member ${name.value}", name);
    return _finishCall(
      classKey ?? klass!.name.toLowerCase(),
      member,
      name,
    );
  }

  _Type _finishCall(String importClass, MakiMemberInfo member, _Tok tok) {
    if (_peek().value != "(") _error("${member.name} must be called", tok);
    final count = _arguments();
    if (count != member.paramTypes.length) {
      _error("${member.name} takes ${member.paramTypes.length} arguments", tok);
    }
    // CALLM2: the import, then the argument count in one byte.
    _emit(_Op.callm2, _importOf(importClass, member.name.toLowerCase()));
    _bytes.add(count);
    final returns = member.returns;
    if (returns != null && _basicTypes.contains(returns)) {
      return _Type(returns == "bool" ? "boolean" : returns);
    }
    if (returns != null) {
      return _Type("object", _classes.containsKey(returns) ? returns : null);
    }
    return _Type.void_;
  }

  // -- the binary
  Uint8List _image() {
    final out = BytesBuilder()
      ..add(const [0x46, 0x47, 3, 4, 0x17, 0, 0, 0])
      ..add(_int32(_classIds.length));
    for (final key in _classIds) {
      out.add(_guidBytes(_classes[key]!.guid));
    }
    out.add(_int32(_imports.length));
    for (final (klass, name) in _imports) {
      out
        ..add(_int32(_classId(klass)))
        ..add(_uint16(name.length))
        ..add(utf8.encode(name));
    }
    out.add(_int32(_variables.length));
    const codes = {
      "int": 2,
      "float": 3,
      "double": 4,
      "boolean": 5,
      "string": 6,
      "any": 8,
    };
    final strings = <(int, String)>[];
    for (final variable in _variables) {
      final subclassOf = variable.subclassOf;
      final kind = subclassOf != null
          ? 0x10000 + subclassOf
          : variable.type == "object"
          ? (variable.klass == null ? 0x100 : _classId(variable.klass!))
          : codes[variable.type]!;
      out.add(_int32(kind));
      final value = ByteData(8);
      final initial = variable.initial;
      if (variable.type == "int" && initial is int) {
        value.setInt32(0, initial, Endian.little);
      } else if ((variable.type == "float" || variable.type == "double") &&
          initial is num) {
        value.setFloat32(0, initial.toDouble(), Endian.little);
      } else if (variable.type == "boolean" && initial != null) {
        value.setInt32(
          0,
          initial == true || initial == 1 ? 1 : 0,
          Endian.little,
        );
      }
      out
        ..add(value.buffer.asUint8List())
        ..add([variable.isGlobal ? 1 : 0, variable.isStatic ? 1 : 0]);
      if (variable.type == "string" &&
          initial is String &&
          initial.isNotEmpty) {
        strings.add((variable.index, initial));
      }
    }
    out.add(_int32(strings.length));
    for (final (index, text) in strings) {
      final data = utf8.encode(text);
      out
        ..add(_int32(index))
        ..add(_uint16(data.length))
        ..add(data);
    }
    out.add(_int32(_events.length));
    for (final (variable, import, address) in _events) {
      out
        ..add(_int32(variable))
        ..add(_int32(import))
        ..add(_int32(address));
    }
    out
      ..add(_int32(_bytes.length))
      ..add(_bytes);
    return out.toBytes();
  }

  static List<int> _uint16(int value) =>
      (ByteData(2)..setUint16(0, value, Endian.little)).buffer.asUint8List();

  /// A GUID's 16 bytes: the first three groups little-endian.
  static List<int> _guidBytes(String guid) {
    final groups = guid.split("-");
    List<int> hex(String s) => [
      for (var i = 0; i < s.length; i += 2)
        int.parse(s.substring(i, i + 2), radix: 16),
    ];
    return [
      ...hex(groups[0]).reversed,
      ...hex(groups[1]).reversed,
      ...hex(groups[2]).reversed,
      ...hex(groups[3]),
      ...hex(groups[4]),
    ];
  }
}
