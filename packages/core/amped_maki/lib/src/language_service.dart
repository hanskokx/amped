import "maki_class_info.dart";
import "maki_classes.g.dart";
import "source_provider.dart";
import "tokenizer.dart";

/// What a name in a script stands for.
enum MakiSymbolKind {
  /// `Global Button Play;`
  global,

  /// `Function Int f(Int a);` or `Int f(Int a) { ... }`
  function,

  /// `Play.onLeftButtonUp(int x, int y) { ... }`
  handler,

  /// `Class Slider Seeker;`: a class the script defines.
  classAlias,

  /// `#define NAME value`
  define,

  /// A parameter of a function or handler, seen inside its body.
  parameter,

  /// A variable declared in a body, seen from its declaration to the end of
  /// the body.
  local,
}

/// A name a script declares and where.
class MakiSymbol {
  const MakiSymbol({
    required this.name,
    required this.kind,
    required this.path,
    required this.offset,
    required this.length,
    required this.line,
    required this.column,
    required this.detail,
    this.type,
    this.scopeStart,
    this.scopeEnd,
  });

  final String name;
  final MakiSymbolKind kind;

  /// Where it is declared: the file, the offset and length of the name, and
  /// the line and column (both from 1) of it.
  final String path;
  final int offset;
  final int length;
  final int line;
  final int column;

  /// The declaration as it reads, for a hover or an outline.
  final String detail;

  /// The lower-cased type of a variable or the return type of a function, or
  /// null when it has none.
  final String? type;

  /// For a parameter or a local: the text between these offsets is where the
  /// name can be used.
  final int? scopeStart;
  final int? scopeEnd;

  @override
  String toString() => "$kind $name ($path:$line:$column)";
}

/// What completes at a place.
enum MakiCompletionKind {
  keyword,
  type,
  className,
  variable,
  function,
  member,
  event,
  define,
}

/// One suggestion of the editor's completion list.
class MakiCompletion {
  const MakiCompletion(
    this.label,
    this.kind, {
    this.detail = "",
    String? insertText,
  }) : insertText = insertText ?? label;

  final String label;
  final MakiCompletionKind kind;

  /// A signature or a type, shown beside the label.
  final String detail;

  /// What replaces the typed prefix.
  final String insertText;

  @override
  String toString() => "$kind $label";
}

/// The words of a comment, or of several: without the marks around them and
/// the lines that only rule one off.
String plainComment(String comment) => comment
    .split("\n")
    .map(
      (line) => line
          .trim()
          .replaceFirst(RegExp(r"^(//+|/\*+|\*(?!/))"), "")
          .replaceFirst(RegExp(r"\*+/$"), "")
          .trim(),
    )
    .where((line) => !RegExp(r"^[-=*_#/~]*$").hasMatch(line))
    .join("\n");

/// What the language service knows about the name under the caret.
class MakiHover {
  const MakiHover(
    this.offset,
    this.length,
    this.code, {
    this.comment,
    this.where,
    this.className,
    this.member,
  });

  /// The name's place in the file.
  final int offset;
  final int length;

  /// What it is, written as code: a declaration or a signature.
  final String code;

  /// What the scripts' own comments say about it.
  final String? comment;

  /// The file it is declared in, when that is another one.
  final String? where;

  /// The lower-cased class it is, or is an object of; for a [member], the one
  /// that declares it.
  final String? className;
  final String? member;

  /// Everything, as plain text lines.
  String get text => [code, ?comment, ?where].join("\n");
}

/// What is being called where the caret is, and which parameter is being
/// written.
class MakiSignature {
  const MakiSignature({
    required this.label,
    required this.parameters,
    required this.active,
    this.className,
    this.member,
  });

  /// The whole declaration, as one line.
  final String label;

  /// Each parameter as it is written in [label]: its type, and for a function
  /// of the script its name too.
  final List<String> parameters;

  /// The parameter being written, from 0; it may be past the last one.
  final int active;

  /// For a member of a class of the language: the class that declares it and
  /// the member's name, to look up what it is for.
  final String? className;
  final String? member;
}

/// Where a name is declared.
class MakiLocation {
  const MakiLocation(
    this.path,
    this.offset,
    this.length,
    this.line,
    this.column,
  );

  final String path;
  final int offset;
  final int length;
  final int line;
  final int column;
}

const Set<String> _statementKeywords = {
  "break",
  "complete",
  "continue",
  "delete",
  "else",
  "false",
  "for",
  "if",
  "new",
  "null",
  "return",
  "true",
  "while",
};

const List<String> _declarationKeywords = ["Class", "Function", "Global"];

const List<String> _builtInTypes = [
  "Int",
  "Float",
  "Double",
  "String",
  "Boolean",
  "Any",
  "Void",
];

/// The names a project's scripts declare, and what can be said about a place
/// in one of them: what completes there, what the name under the caret is
/// and where it is declared.
///
/// It reads the text it is given with the tokenizer and the class table; it
/// does not compile. It follows the `#include`s that name files of the
/// project, and knows the classes of the language from the class table, so
/// the built-in headers need not be read. A name it cannot place is simply
/// not offered or not found, never an error, so it works on a script that is
/// half typed. Build a new one when the text changes.
class MakiLanguageService {
  MakiLanguageService(this.sources, this.entry) {
    _read(entry);
  }

  final MakiSourceProvider sources;

  /// The script the project starts from.
  final String entry;

  final Map<String, _Doc> _docs = {};
  final List<MakiSymbol> _symbols = [];

  /// The script-defined classes: alias to the language's class (lower case).
  final Map<String, String> _aliases = {};

  /// Every symbol of the project, in the order of the files read and of the
  /// text.
  List<MakiSymbol> get symbols => List.unmodifiable(_symbols);

  /// The files read: the entry and the project files it includes.
  Iterable<String> get paths => _docs.keys;

  /// The symbols declared in [path] outside bodies' own variables: what an
  /// outline shows.
  List<MakiSymbol> outline(String path) => [
    for (final s in _symbols)
      if (s.path == path &&
          s.kind != MakiSymbolKind.parameter &&
          s.kind != MakiSymbolKind.local)
        s,
  ];

  // --- Reading -----------------------------------------------------------

  void _read(String path) {
    final text = sources.read(path);
    if (text == null || _docs.containsKey(path)) return;
    final doc = _Doc(path, text);
    _docs[path] = doc;
    for (final token in doc.all) {
      if (token.kind != MakiTokenKind.preprocessor) continue;
      final directive = token.text(text);
      final match = RegExp(
        r'^#\s*include\s*(?:"([^"]*)"|<([^>]*)>|(\S+))',
      ).firstMatch(directive);
      final name = match?.group(1) ?? match?.group(2) ?? match?.group(3);
      if (name == null) continue;
      final found = _resolve(path, name);
      if (found != null) _read(found);
    }
    // The classes a script defines are needed to tell a type from a name, so
    // they are read before anything else of the file is.
    _scanClasses(doc);
    _scan(doc);
  }

  String? _resolve(String from, String name) {
    for (final base in [
      sources.parent(from),
      ...sources.enclosingBases(from, name),
      ...sources.fallbackDirectories,
    ]) {
      final candidate = sources.join(base, name);
      if (sources.read(candidate) != null) return candidate;
    }
    return null;
  }

  void _scanClasses(_Doc doc) {
    final t = doc.code;
    for (var i = 0; i + 3 < t.length; i++) {
      if (doc.word(i) == "class" &&
          t[i + 1].kind != MakiTokenKind.operator &&
          t[i + 2].kind != MakiTokenKind.operator) {
        final parent = doc.text(t[i + 1]).toLowerCase();
        final name = doc.text(t[i + 2]).toLowerCase();
        final key = _aliases[parent] ?? parent;
        if (makiClasses.containsKey(key)) _aliases[name] = key;
      }
    }
  }

  /// Whether the token at [i] names a type: a built-in one, a class of the
  /// language or a class the script defines.
  bool _isType(_Doc doc, int i) {
    final t = doc.code[i];
    if (t.kind == MakiTokenKind.type || t.kind == MakiTokenKind.className) {
      return true;
    }
    return t.kind == MakiTokenKind.identifier &&
        _aliases.containsKey(doc.text(t).toLowerCase());
  }

  void _add(
    _Doc doc,
    MakiToken token,
    MakiSymbolKind kind,
    String detail, {
    String? type,
    int? scopeStart,
    int? scopeEnd,
  }) {
    final (line, column) = doc.lineColumn(token.start);
    _symbols.add(
      MakiSymbol(
        name: doc.text(token),
        kind: kind,
        path: doc.path,
        offset: token.start,
        length: token.length,
        line: line,
        column: column,
        detail: detail,
        type: type,
        scopeStart: scopeStart,
        scopeEnd: scopeEnd,
      ),
    );
  }

  /// The index of the token after the `)` that closes the `(` at [open], or
  /// the length of the list when it is not closed.
  int _closeParen(_Doc doc, int open) {
    var depth = 0;
    for (var i = open; i < doc.code.length; i++) {
      final t = doc.code[i];
      if (t.kind != MakiTokenKind.operator) continue;
      final v = doc.text(t);
      if (v == "(") depth++;
      if (v == ")" && --depth == 0) return i + 1;
    }
    return doc.code.length;
  }

  /// The index of the token after the `}` that closes the `{` at [open].
  int _closeBrace(_Doc doc, int open) {
    var depth = 0;
    for (var i = open; i < doc.code.length; i++) {
      final t = doc.code[i];
      if (t.kind != MakiTokenKind.operator) continue;
      final v = doc.text(t);
      if (v == "{") depth++;
      if (v == "}" && --depth == 0) return i + 1;
    }
    return doc.code.length;
  }

  String _typeOf(_Doc doc, int i) {
    final name = doc.text(doc.code[i]).toLowerCase();
    return name == "bool" ? "boolean" : (_aliases[name] ?? name);
  }

  /// `Type a, b = 3, c` from [i] (the type): adds each name and returns the
  /// index after the declaration.
  int _declarators(
    _Doc doc,
    int i,
    MakiSymbolKind kind, {
    int? scopeStart,
    int? scopeEnd,
  }) {
    final t = doc.code;
    final type = _typeOf(doc, i);
    final typeText = doc.text(t[i]);
    var j = i + 1;
    while (j < t.length && t[j].kind == MakiTokenKind.identifier) {
      _add(
        doc,
        t[j],
        kind,
        "${kind == MakiSymbolKind.global ? "Global " : ""}$typeText ${doc.text(t[j])}",
        type: type,
        scopeStart: scopeStart ?? t[j].end,
        scopeEnd: scopeEnd,
      );
      j++;
      // An initial value runs to the next `,` or `;` outside brackets.
      var depth = 0;
      while (j < t.length) {
        final v = t[j].kind == MakiTokenKind.operator ? doc.text(t[j]) : "";
        if (v == "(" || v == "[") depth++;
        if (v == ")" || v == "]") depth--;
        if (depth <= 0 && (v == "," || v == ";" || v == "}")) break;
        j++;
      }
      if (j < t.length && doc.text(t[j]) == ",") {
        j++;
        continue;
      }
      break;
    }
    return j;
  }

  /// The parameters of the list between the parens at [open]..[close]:
  /// `(Int a, Button b)`.
  List<(MakiToken, String, String)> _parameters(_Doc doc, int open, int close) {
    final t = doc.code;
    final out = <(MakiToken, String, String)>[];
    for (var i = open + 1; i + 1 < close; i++) {
      if (_isType(doc, i) && t[i + 1].kind == MakiTokenKind.identifier) {
        out.add((t[i + 1], _typeOf(doc, i), doc.text(t[i])));
      }
    }
    return out;
  }

  String _signature(_Doc doc, int from, int to) {
    // The declaration as written, on one line.
    if (from >= to) return "";
    final text = doc.source.substring(
      doc.code[from].start,
      doc.code[to - 1].end,
    );
    return text.replaceAll(RegExp(r"\s+"), " ");
  }

  void _scan(_Doc doc) {
    final t = doc.code;
    var i = 0;
    while (i < t.length) {
      final token = t[i];
      if (token.kind == MakiTokenKind.preprocessor) {
        final match = RegExp(
          r"^#\s*define\s+([A-Za-z_][A-Za-z_0-9#]*)\s*(.*)$",
        ).firstMatch(doc.text(token));
        if (match != null) {
          final at = doc.text(token).indexOf(match.group(1)!);
          final (line, column) = doc.lineColumn(token.start + at);
          _symbols.add(
            MakiSymbol(
              name: match.group(1)!,
              kind: MakiSymbolKind.define,
              path: doc.path,
              offset: token.start + at,
              length: match.group(1)!.length,
              line: line,
              column: column,
              detail: "#define ${match.group(1)} ${match.group(2)}".trimRight(),
            ),
          );
        }
        i++;
        continue;
      }
      final word = doc.word(i);
      if (word == "global" && i + 1 < t.length && _isType(doc, i + 1)) {
        i = _declarators(doc, i + 1, MakiSymbolKind.global);
        continue;
      }
      if (word == "function") {
        var j = i + 1;
        String? type;
        if (j < t.length && _isType(doc, j)) {
          type = _typeOf(doc, j);
          j++;
        }
        if (j + 1 < t.length &&
            t[j].kind == MakiTokenKind.identifier &&
            doc.text(t[j + 1]) == "(") {
          final end = _closeParen(doc, j + 1);
          _add(
            doc,
            t[j],
            MakiSymbolKind.function,
            _signature(doc, i, end),
            type: type,
          );
          i = end;
          continue;
        }
      }
      if (word == "class" || word == "extern" || word == "member") {
        // Declarations that bind no name of their own to read here, up to
        // the `;`.
        if (word == "class" && i + 2 < t.length) {
          _add(
            doc,
            t[i + 2],
            MakiSymbolKind.classAlias,
            "Class ${doc.text(t[i + 1])} ${doc.text(t[i + 2])}",
            type: _aliases[doc.text(t[i + 2]).toLowerCase()],
          );
        }
        while (i < t.length && doc.text(t[i]) != ";") {
          i++;
        }
        i++;
        continue;
      }
      // `object.onEvent(...) { }`
      if (token.kind != MakiTokenKind.operator &&
          i + 3 < t.length &&
          doc.text(t[i + 1]) == "." &&
          t[i + 2].kind == MakiTokenKind.identifier &&
          doc.text(t[i + 3]) == "(") {
        final close = _closeParen(doc, i + 3);
        if (close < t.length && doc.text(t[close]) == "{") {
          final end = _closeBrace(doc, close);
          final bodyStart = t[close].end;
          final bodyEnd = end <= t.length && end > 0
              ? t[end - 1].start
              : doc.source.length;
          final name = "${doc.text(token)}.${doc.text(t[i + 2])}";
          final (line, column) = doc.lineColumn(t[i + 2].start);
          _symbols.add(
            MakiSymbol(
              name: name,
              kind: MakiSymbolKind.handler,
              path: doc.path,
              offset: t[i + 2].start,
              length: t[i + 2].length,
              line: line,
              column: column,
              detail: _signature(doc, i, close),
            ),
          );
          _body(doc, i + 3, close, close, end, bodyStart, bodyEnd);
          i = end;
          continue;
        }
      }
      // `[Type] name(...) { }` or `[Type] name(...);`
      var j = i;
      String? type;
      if (_isType(doc, j)) {
        type = _typeOf(doc, j);
        j++;
      }
      if (j + 1 < t.length &&
          t[j].kind == MakiTokenKind.identifier &&
          doc.text(t[j + 1]) == "(") {
        final close = _closeParen(doc, j + 1);
        if (close < t.length && doc.text(t[close]) == "{") {
          final end = _closeBrace(doc, close);
          final bodyStart = t[close].end;
          final bodyEnd = end <= t.length && end > 0
              ? t[end - 1].start
              : doc.source.length;
          _add(
            doc,
            t[j],
            MakiSymbolKind.function,
            _signature(doc, i, close),
            type: type,
          );
          _body(doc, j + 1, close, close, end, bodyStart, bodyEnd);
          i = end;
          continue;
        }
      }
      i++;
    }
  }

  /// The parameters of a function or handler (the parens at [open]..[close])
  /// and the variables declared in its body, tokens [bodyOpen]..[bodyEnd].
  void _body(
    _Doc doc,
    int open,
    int close,
    int bodyOpen,
    int bodyEnd,
    int bodyStart,
    int bodyEndOffset,
  ) {
    final t = doc.code;
    for (final (token, type, typeText) in _parameters(doc, open, close)) {
      _add(
        doc,
        token,
        MakiSymbolKind.parameter,
        "$typeText ${doc.text(token)}",
        type: type,
        scopeStart: bodyStart,
        scopeEnd: bodyEndOffset,
      );
    }
    for (var i = bodyOpen + 1; i + 1 < bodyEnd; i++) {
      if (_isType(doc, i) &&
          t[i + 1].kind == MakiTokenKind.identifier &&
          i + 2 < t.length &&
          const {";", "=", ","}.contains(doc.text(t[i + 2])) &&
          (i == bodyOpen + 1 ||
              const {";", "{", "}", "("}.contains(doc.text(t[i - 1])))) {
        i =
            _declarators(
              doc,
              i,
              MakiSymbolKind.local,
              scopeEnd: bodyEndOffset,
            ) -
            1;
      }
    }
  }

  // --- Asking ------------------------------------------------------------

  /// The declaration of the name at [offset] in [path], or null.
  MakiLocation? definitionAt(String path, int offset) {
    final doc = _docs[path];
    if (doc == null) return null;
    final at = doc.tokenAt(offset);
    if (at == null) return null;
    if (at.kind == MakiTokenKind.preprocessor) {
      final match = RegExp(
        r'^#\s*include\s*(?:"([^"]*)"|<([^>]*)>|(\S+))',
      ).firstMatch(doc.text(at));
      final name = match?.group(1) ?? match?.group(2) ?? match?.group(3);
      final found = name == null ? null : _resolve(path, name);
      return found == null ? null : MakiLocation(found, 0, 0, 1, 1);
    }
    if (at.kind != MakiTokenKind.identifier) return null;
    final symbol = _lookup(doc.text(at), path, at.start);
    if (symbol == null) return null;
    return MakiLocation(
      symbol.path,
      symbol.offset,
      symbol.length,
      symbol.line,
      symbol.column,
    );
  }

  /// Every place in the project where the name at [offset] is used or
  /// declared, by the same lookup the editor jumps with.
  List<MakiLocation> referencesTo(String path, int offset) {
    final doc = _docs[path];
    final at = doc?.tokenAt(offset);
    if (doc == null || at == null || at.kind != MakiTokenKind.identifier) {
      return const [];
    }
    final target = _lookup(doc.text(at), path, at.start);
    if (target == null) return const [];
    final out = <MakiLocation>[];
    for (final other in _docs.values) {
      for (final token in other.code) {
        if (token.kind != MakiTokenKind.identifier ||
            other.text(token).toLowerCase() != target.name.toLowerCase()) {
          continue;
        }
        if (_lookup(other.text(token), other.path, token.start) == target) {
          final (line, column) = other.lineColumn(token.start);
          out.add(
            MakiLocation(other.path, token.start, token.length, line, column),
          );
        }
      }
    }
    return out;
  }

  MakiSymbol? _lookup(String name, String path, int offset) {
    final lower = name.toLowerCase();
    MakiSymbol? best;
    for (final s in _symbols) {
      if (s.name.toLowerCase() != lower) continue;
      if (s.kind == MakiSymbolKind.handler) continue;
      final scoped = s.scopeEnd != null && s.kind != MakiSymbolKind.global;
      if (scoped) {
        if (s.path != path ||
            offset < (s.scopeStart ?? 0) ||
            offset > s.scopeEnd!) {
          continue;
        }
        // The nearest declaration before the place wins.
        if (best == null || s.offset > best.offset) best = s;
      } else {
        // A project-wide name; a local of the place still shadows it.
        if (best == null || best.scopeEnd == null) best ??= s;
      }
    }
    return best;
  }

  /// What the name at [offset] is, or null: a declaration of the project, a
  /// class of the language, or a member of one.
  MakiHover? hoverAt(String path, int offset) {
    final doc = _docs[path];
    final at = doc?.tokenAt(offset);
    if (doc == null || at == null) return null;
    if (at.kind != MakiTokenKind.identifier &&
        at.kind != MakiTokenKind.className &&
        at.kind != MakiTokenKind.type &&
        at.kind != MakiTokenKind.keyword) {
      return null;
    }
    final name = doc.text(at);
    final index = doc.code.indexOf(at);
    // A member: `target.name`.
    if (index > 1 && doc.text(doc.code[index - 1]) == ".") {
      final klass = _targetClass(doc, index - 2, at.start);
      final member = klass == null ? null : _member(klass, name);
      if (member == null || klass == null) return null;
      var owner = klass;
      while (!owner.members.containsKey(name.toLowerCase())) {
        owner = makiClasses[owner.parent]!;
      }
      // The script's own handler of it may say what it does here.
      final handler = _symbols
          .where(
            (s) =>
                s.kind == MakiSymbolKind.handler &&
                s.path == path &&
                s.offset == at.start,
          )
          .firstOrNull;
      return MakiHover(
        at.start,
        at.length,
        _memberText(klass, member),
        comment: handler == null ? null : _commentOf(handler),
        className: owner.name.toLowerCase(),
        member: member.name,
      );
    }
    final symbol = at.kind == MakiTokenKind.identifier
        ? _lookup(name, path, at.start)
        : null;
    if (symbol != null) {
      final type = _aliases[symbol.type] ?? symbol.type;
      return MakiHover(
        at.start,
        at.length,
        symbol.detail,
        comment: _commentOf(symbol),
        where: symbol.path == path ? null : symbol.path,
        className: makiClasses.containsKey(type) ? type : null,
      );
    }
    // A function of `System` called without naming it.
    if (symbol == null &&
        at.kind == MakiTokenKind.identifier &&
        index + 1 < doc.code.length &&
        doc.text(doc.code[index + 1]) == "(") {
      final system = makiClasses["system"]!;
      if (_member(system, name) case final member?) {
        return MakiHover(
          at.start,
          at.length,
          _memberText(system, member),
          className: "system",
          member: member.name,
        );
      }
    }
    final klass =
        makiClasses[_aliases[name.toLowerCase()] ?? name.toLowerCase()];
    if (klass != null &&
        (at.kind == MakiTokenKind.className ||
            at.kind == MakiTokenKind.identifier)) {
      final parent = klass.parent == null
          ? ""
          : " extends ${makiClasses[klass.parent]?.name ?? klass.parent}";
      return MakiHover(
        at.start,
        at.length,
        "class ${klass.name}$parent",
        className: klass.name.toLowerCase(),
      );
    }
    if (at.kind == MakiTokenKind.type) {
      return MakiHover(at.start, at.length, "type ${name.toLowerCase()}");
    }
    return null;
  }

  // The comment on the lines right above the declaration of [symbol], or else
  // the one after it on its line.
  String? _commentOf(MakiSymbol symbol) {
    final doc = _docs[symbol.path];
    if (doc == null) return null;
    final comments = [
      for (final t in doc.all)
        if (t.kind == MakiTokenKind.comment) t,
    ];
    int lineOf(int offset) => doc.lineColumn(offset).$1;
    bool startsLine(MakiToken t) => doc.source
        .substring(doc.lineStarts[lineOf(t.start) - 1], t.start)
        .trim()
        .isEmpty;
    var below = symbol.line;
    final above = <String>[];
    for (final t in comments.reversed) {
      if (t.start >= symbol.offset) continue;
      if (lineOf(t.end) < below - 1) break;
      if (lineOf(t.end) != below - 1 || !startsLine(t)) continue;
      above.insert(0, doc.text(t));
      below = lineOf(t.start);
    }
    final found = above.isNotEmpty
        ? above
        : [
            for (final t in comments)
              if (t.start > symbol.offset && lineOf(t.start) == symbol.line)
                doc.text(t),
          ];
    final text = plainComment(found.join("\n"));
    return text.isEmpty ? null : text;
  }

  /// The call whose brackets [offset] is inside, or null: a member of a
  /// class, a function of the script, or a function of `System` called
  /// without naming it.
  MakiSignature? signatureAt(String path, int offset) {
    final doc = _docs[path];
    if (doc == null) return null;
    // The nearest bracket before the caret that is still open, counting the
    // commas after it.
    var depth = 0;
    var commas = 0;
    var open = -1;
    for (var i = doc.code.length - 1; i >= 0; i--) {
      final token = doc.code[i];
      if (token.start >= offset) continue;
      if (token.kind != MakiTokenKind.operator) continue;
      final v = doc.text(token);
      if (v == ")" || v == "]") {
        depth++;
      } else if (v == "[") {
        depth--;
      } else if (v == "(") {
        if (depth == 0) {
          open = i;
          break;
        }
        depth--;
      } else if (v == "," && depth == 0) {
        commas++;
      } else if ((v == "{" || v == "}" || v == ";") && depth == 0) {
        break;
      }
    }
    if (open < 1) return null;
    final name = doc.text(doc.code[open - 1]);
    MakiSignature? member(MakiClassInfo? klass) {
      MakiClassInfo? at = klass;
      while (at != null) {
        final found = at.members[name.toLowerCase()];
        if (found != null) {
          return MakiSignature(
            label: _memberText(at, found),
            parameters: found.paramTypes,
            active: commas,
            className: at.name,
            member: found.name,
          );
        }
        at = at.parent == null ? null : makiClasses[at.parent];
      }
      return null;
    }

    if (open > 2 && doc.text(doc.code[open - 2]) == ".") {
      return member(_targetClass(doc, open - 3, offset));
    }
    final symbol = _lookup(name, path, doc.code[open - 1].start);
    if (symbol != null && symbol.kind == MakiSymbolKind.function) {
      final detail = symbol.detail;
      final from = detail.indexOf("(");
      final to = detail.lastIndexOf(")");
      final inside = from < 0 || to < from
          ? ""
          : detail.substring(from + 1, to).trim();
      return MakiSignature(
        label: detail,
        parameters: inside.isEmpty
            ? const []
            : [for (final p in inside.split(",")) p.trim()],
        active: commas,
      );
    }
    return member(makiClasses["system"]);
  }

  String _memberText(MakiClassInfo klass, MakiMemberInfo member) {
    final params = member.paramTypes.join(", ");
    final returns = member.returns == null ? "" : ": ${member.returns}";
    final event = member.name.toLowerCase().startsWith("on") ? "event " : "";
    return "$event${klass.name}.${member.name}($params)$returns";
  }

  /// The class the code token at [index] (the one before a `.`) is an
  /// object of, or null.
  MakiClassInfo? _targetClass(_Doc doc, int index, int offset) {
    if (index < 0) return null;
    final t = doc.code[index];
    if (t.kind == MakiTokenKind.className) {
      return makiClasses[doc.text(t).toLowerCase()];
    }
    if (t.kind != MakiTokenKind.identifier) return null;
    final name = doc.text(t).toLowerCase();
    if (name == "system") return makiClasses["system"];
    final symbol = _lookup(name, doc.path, offset);
    final type = symbol?.type;
    if (type == null) {
      final alias = _aliases[name];
      return alias == null ? null : makiClasses[alias];
    }
    return makiClasses[_aliases[type] ?? type];
  }

  /// A member of [klass] or of a class it extends.
  MakiMemberInfo? _member(MakiClassInfo klass, String name) {
    MakiClassInfo? at = klass;
    final lower = name.toLowerCase();
    while (at != null) {
      final found = at.members[lower];
      if (found != null) return found;
      at = at.parent == null ? null : makiClasses[at.parent];
    }
    return null;
  }

  /// What completes at [offset] of [path]: after a `.`, the members of the
  /// object before it; elsewhere the names in sight. What is typed of the
  /// name before the caret filters, without regard to case.
  List<MakiCompletion> completionsAt(String path, int offset) {
    final doc = _docs[path];
    if (doc == null) return const [];
    final inside = doc.tokenAt(offset);
    if (inside != null &&
        (inside.kind == MakiTokenKind.comment ||
            inside.kind == MakiTokenKind.string ||
            inside.kind == MakiTokenKind.preprocessor) &&
        offset > inside.start &&
        offset < inside.end + (inside.kind == MakiTokenKind.comment ? 0 : 1)) {
      return const [];
    }
    // The name being typed: the word that ends at the caret.
    var start = offset;
    while (start > 0 &&
        RegExp(r"[A-Za-z_0-9]").hasMatch(doc.source[start - 1])) {
      start--;
    }
    final prefix = doc.source.substring(start, offset).toLowerCase();
    var before = start;
    while (before > 0 && RegExp(r"[ \t]").hasMatch(doc.source[before - 1])) {
      before--;
    }
    final out = <MakiCompletion>[];
    void add(MakiCompletion c) {
      if (c.label.toLowerCase().startsWith(prefix)) out.add(c);
    }

    if (before > 0 && doc.source[before - 1] == ".") {
      // `target.`: members.
      final dot = doc.code.lastIndexWhere(
        (t) => t.end <= before && t.length == 1 && doc.text(t) == ".",
      );
      if (dot < 1) return const [];
      final klass = _targetClass(doc, dot - 1, offset);
      if (klass == null) return const [];
      final seen = <String>{};
      MakiClassInfo? at = klass;
      while (at != null) {
        for (final member in at.members.values) {
          if (!seen.add(member.name.toLowerCase())) continue;
          final event = member.name.toLowerCase().startsWith("on");
          add(
            MakiCompletion(
              member.name,
              event ? MakiCompletionKind.event : MakiCompletionKind.member,
              detail: _memberText(at, member),
              insertText: member.name,
            ),
          );
        }
        at = at.parent == null ? null : makiClasses[at.parent];
      }
    } else {
      final inBody =
          _symbols.any(
            (s) =>
                s.path == path &&
                s.kind == MakiSymbolKind.parameter &&
                s.scopeStart != null &&
                offset >= s.scopeStart! &&
                offset <= s.scopeEnd!,
          ) ||
          _insideBody(doc, offset);
      for (final k in _statementKeywords) {
        if (inBody) add(MakiCompletion(k, MakiCompletionKind.keyword));
      }
      for (final k in _declarationKeywords) {
        if (!inBody) add(MakiCompletion(k, MakiCompletionKind.keyword));
      }
      for (final type in _builtInTypes) {
        add(MakiCompletion(type, MakiCompletionKind.type));
      }
      for (final klass in makiClasses.values) {
        add(MakiCompletion(klass.name, MakiCompletionKind.className));
      }
      for (final alias in _aliases.keys) {
        final name = _symbols
            .where(
              (s) =>
                  s.kind == MakiSymbolKind.classAlias &&
                  s.name.toLowerCase() == alias,
            )
            .map((s) => s.name)
            .firstOrNull;
        if (name != null)
          add(MakiCompletion(name, MakiCompletionKind.className));
      }
      final shown = <String>{};
      for (final s in _symbols) {
        if (s.kind == MakiSymbolKind.handler ||
            s.kind == MakiSymbolKind.classAlias) {
          continue;
        }
        if (s.scopeEnd != null &&
            s.kind != MakiSymbolKind.global &&
            (s.path != path ||
                offset < (s.scopeStart ?? 0) ||
                offset > s.scopeEnd!)) {
          continue;
        }
        if (!shown.add(s.name.toLowerCase())) continue;
        add(
          MakiCompletion(
            s.name,
            switch (s.kind) {
              MakiSymbolKind.function => MakiCompletionKind.function,
              MakiSymbolKind.define => MakiCompletionKind.define,
              _ => MakiCompletionKind.variable,
            },
            detail: s.detail,
          ),
        );
      }
      if (inBody) {
        // Functions called with no object are members of `System`.
        final system = makiClasses["system"];
        if (system != null) {
          for (final member in system.members.values) {
            if (member.name.toLowerCase().startsWith("on")) continue;
            if (!shown.add(member.name.toLowerCase())) continue;
            add(
              MakiCompletion(
                member.name,
                MakiCompletionKind.function,
                detail: _memberText(system, member),
              ),
            );
          }
        }
      }
    }
    out.sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    return out;
  }

  bool _insideBody(_Doc doc, int offset) {
    var depth = 0;
    for (final t in doc.code) {
      if (t.start >= offset) break;
      if (t.kind != MakiTokenKind.operator) continue;
      final v = doc.text(t);
      if (v == "{") depth++;
      if (v == "}") depth--;
    }
    return depth > 0;
  }
}

/// A script's text with its tokens.
class _Doc {
  _Doc(this.path, this.source) {
    all = tokenizeMaki(source);
    code = [
      for (final t in all)
        if (t.kind != MakiTokenKind.comment) t,
    ];
    var at = 0;
    lineStarts.add(0);
    while (true) {
      at = source.indexOf("\n", at);
      if (at < 0) break;
      at++;
      lineStarts.add(at);
    }
  }

  final String path;
  final String source;

  /// Every token, and the ones that are not comments.
  late final List<MakiToken> all;
  late final List<MakiToken> code;
  final List<int> lineStarts = [];

  String text(MakiToken t) => source.substring(t.start, t.end);

  /// The lower-cased word of the token at [i], or "" for a token that is not
  /// a name.
  String word(int i) {
    final t = code[i];
    return switch (t.kind) {
      MakiTokenKind.keyword ||
      MakiTokenKind.type ||
      MakiTokenKind.identifier ||
      MakiTokenKind.className => text(t).toLowerCase(),
      _ => "",
    };
  }

  /// The line and column, both from 1, of [offset].
  (int, int) lineColumn(int offset) {
    var low = 0;
    var high = lineStarts.length - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (lineStarts[middle] > offset) {
        high = middle - 1;
      } else {
        low = middle;
      }
    }
    return (low + 1, offset - lineStarts[low] + 1);
  }

  /// The token that [offset] is in, or else the one it is at the end of: a
  /// caret between two tokens is on the one after it.
  MakiToken? tokenAt(int offset) {
    MakiToken? before;
    for (final t in all) {
      if (t.start > offset) break;
      if (offset < t.end) return t;
      if (offset == t.end) before = t;
    }
    return before;
  }
}
