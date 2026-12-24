/// What can be wrong with the markup of a skin's XML file.
enum XmlFaultKind {
  /// `<?xml …?>` anywhere but at the start, as when a file is pasted twice.
  declarationNotFirst,

  /// A second outermost element in a file that may have only one.
  secondRoot,

  /// An element that is never closed.
  unclosed,

  /// A closing tag with no element open by its name.
  unopened,

  /// A tag, comment or section that runs to the end of the file.
  unterminated,
}

/// A fault in the markup, at [line] and [column] (from 1), [length] long.
class XmlFault {
  const XmlFault(
    this.kind,
    this.line,
    this.column,
    this.length, {
    this.name,
  });

  final XmlFaultKind kind;
  final int line;
  final int column;
  final int length;

  /// The element it is about.
  final String? name;
}

final RegExp _tag = RegExp(r"<(/?)([A-Za-z_][\w:.\-]*)");

/// The faults in the markup of [source].
///
/// The player reads skins forgivingly, so only what changes what a file means
/// counts: unquoted values, a bare `&` and the like are let be. [oneRoot]
/// holds for `skin.xml`; an included file may be several elements.
List<XmlFault> checkXml(String source, {bool oneRoot = false}) {
  final faults = <XmlFault>[];
  final open = <(String, int)>[];
  var roots = 0;

  void fault(XmlFaultKind kind, int at, int length, [String? name]) {
    final before = source.substring(0, at);
    final line = "\n".allMatches(before).length + 1;
    final column = at - before.lastIndexOf("\n");
    faults.add(XmlFault(kind, line, column, length, name: name));
  }

  // Where [end] closes what starts at [at]; the end of the file if nowhere.
  int past(int at, String end) {
    final found = source.indexOf(end, at);
    if (found >= 0) return found + end.length;
    fault(XmlFaultKind.unterminated, at, 1);
    return source.length;
  }

  final first = source.indexOf(RegExp(r"[^\s﻿]"));
  var at = 0;
  while ((at = source.indexOf("<", at)) >= 0) {
    if (source.startsWith("<!--", at)) {
      at = past(at, "-->");
    } else if (source.startsWith("<![CDATA[", at)) {
      at = past(at, "]]>");
    } else if (source.startsWith("<?", at)) {
      if (source.startsWith("<?xml ", at) && at != first) {
        fault(XmlFaultKind.declarationNotFirst, at, 5);
      }
      at = past(at, "?>");
    } else if (source.startsWith("<!", at)) {
      at = past(at, ">");
    } else {
      final tag = _tag.matchAsPrefix(source, at);
      if (tag == null) {
        at++;
        continue;
      }
      final name = tag[2]!;
      // The `>` that ends the tag, past any quoted values.
      var end = tag.end;
      String? quote;
      for (; end < source.length; end++) {
        final c = source[end];
        if (quote != null) {
          if (c == quote) quote = null;
        } else if (c == '"' || c == "'") {
          quote = c;
        } else if (c == ">" || c == "<") {
          break;
        }
      }
      if (end >= source.length || source[end] != ">") {
        fault(XmlFaultKind.unterminated, at, tag.end - at, name);
        at = tag.end;
        continue;
      }
      if (tag[1] == "/") {
        final match = open.lastIndexWhere(
          (e) => e.$1.toLowerCase() == name.toLowerCase(),
        );
        if (match < 0) {
          fault(XmlFaultKind.unopened, at, end + 1 - at, name);
        } else {
          for (final (inner, start) in open.skip(match + 1)) {
            fault(XmlFaultKind.unclosed, start, inner.length + 1, inner);
          }
          open.length = match;
        }
      } else {
        if (open.isEmpty && ++roots > 1 && oneRoot) {
          fault(XmlFaultKind.secondRoot, at, name.length + 1, name);
        }
        if (source[end - 1] != "/") open.add((name, at));
      }
      at = end + 1;
    }
  }
  for (final (name, start) in open) {
    fault(XmlFaultKind.unclosed, start, name.length + 1, name);
  }
  return faults;
}
