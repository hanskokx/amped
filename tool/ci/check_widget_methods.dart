// Fails when a method, getter or function returns a widget.
//
// Run from the repository root:
//
//     dart tool/ci/check_widget_methods.dart
//
// It imports only `dart:io`, so it runs as a plain script, without resolving
// the workspace first (`dart run` would): well under a second, which is what
// lets it run before everything else, and on every commit.
//
// A helper like `Widget _header() => ...` rebuilds with its caller each time,
// where a widget class is skipped when its inputs have not changed, has its own
// element, and shows up by name in the inspector. So a widget comes from a
// widget class, never from a method.
//
// It reads the source of `lib/` and of every `packages/*/*/lib/`, finds each
// declaration whose return type is a widget (`Widget`, `Widget?`,
// `List<Widget>`, `PreferredSizeWidget`, or a class that extends a widget, in
// the repository or in the Flutter list below), and reports it.
//
// Not reported:
//
// * `build`, `of` and `maybeOf` (which find a widget above), and anything
//   marked `@override`: the framework asks for those.
// * A function that returns a builder (`Widget Function(...)`).
// * A declaration with `// widget-method: allowed (<reason>)` on the line
//   above it, for the rare place where a widget really has to come from a
//   method. The reason is required.
//
// Anonymous closures (`builder: (context) => Text(...)`) are not declarations
// and are not checked.
import "dart:io";

/// Widget classes of Flutter that are returned from helpers often enough to
/// name. Classes of the repository that extend a widget are found by reading
/// it.
const Set<String> flutterWidgets = <String>{
  "Widget",
  "StatelessWidget",
  "StatefulWidget",
  "PreferredSizeWidget",
  "InheritedWidget",
  "InheritedNotifier",
  "ProxyWidget",
  "ParentDataWidget",
  "RenderObjectWidget",
  "SingleChildRenderObjectWidget",
  "MultiChildRenderObjectWidget",
  "LeafRenderObjectWidget",
  "Text",
  "Icon",
  "Image",
  "Row",
  "Column",
  "Flex",
  "Stack",
  "Wrap",
  "Padding",
  "Align",
  "Center",
  "SizedBox",
  "Container",
  "ColoredBox",
  "DecoratedBox",
  "ConstrainedBox",
  "Expanded",
  "Flexible",
  "Positioned",
  "Opacity",
  "Semantics",
  "Tooltip",
  "Divider",
  "ListTile",
  "Card",
  "Material",
  "InkWell",
  "GestureDetector",
  "MouseRegion",
  "Listener",
  "Focus",
  "LayoutBuilder",
  "ListView",
  "GridView",
  "SingleChildScrollView",
  "CustomScrollView",
  "Scrollbar",
  "ClipRect",
  "ClipRRect",
  "Transform",
  "AnimatedBuilder",
  "AppBar",
  "Scaffold",
  "Dialog",
  "AlertDialog",
  "TextField",
  "IconButton",
  "TextButton",
  "FilledButton",
  "OutlinedButton",
  "ElevatedButton",
  "PopupMenuButton",
  "PopupMenuItem",
  "DropdownMenuItem",
  "SliverList",
  "SliverGrid",
  "SliverToBoxAdapter",
  "SliverPadding",
  "SvgPicture",
};

final RegExp _classDeclaration = RegExp(
  r"\bclass\s+(\w+)(?:<[^{]*?>)?(?:\s+extends\s+(\w+))?",
);

/// A comment that lets a declaration through.
final RegExp _allowance = RegExp(r"//\s*widget-method:\s*allowed\s*\(\S.*\)");

/// One declaration that returns a widget.
class Finding {
  const Finding(this.path, this.line, this.text);

  final String path;
  final int line;
  final String text;

  @override
  String toString() => "$path:$line: $text";
}

/// [source] with its comments and the insides of its strings blanked out, so
/// that what is left is code, at the same offsets and lines.
String blankedOut(String source) {
  final out = StringBuffer();
  final n = source.length;
  var i = 0;
  String blank(String c) => c == "\n" ? "\n" : " ";
  while (i < n) {
    final c = source[i];
    final next = i + 1 < n ? source[i + 1] : "";
    if (c == "/" && next == "/") {
      while (i < n && source[i] != "\n") {
        out.write(" ");
        i++;
      }
    } else if (c == "/" && next == "*") {
      var depth = 0;
      while (i < n) {
        if (source.startsWith("/*", i)) {
          depth++;
          out.write("  ");
          i += 2;
        } else if (source.startsWith("*/", i)) {
          depth--;
          out.write("  ");
          i += 2;
          if (depth == 0) break;
        } else {
          out.write(blank(source[i]));
          i++;
        }
      }
    } else if (c == "'" || c == '"') {
      final triple = source.startsWith(c * 3, i);
      final raw = i > 0 && source[i - 1] == "r";
      final quote = triple ? c * 3 : c;
      out.write(quote);
      i += quote.length;
      while (i < n && !source.startsWith(quote, i)) {
        if (source[i] == "\\" && !raw && i + 1 < n) {
          out.write("  ");
          i += 2;
          continue;
        }
        if (!triple && source[i] == "\n") break;
        out.write(blank(source[i]));
        i++;
      }
      if (i < n && source.startsWith(quote, i)) {
        out.write(quote);
        i += quote.length;
      }
    } else {
      out.write(c);
      i++;
    }
  }
  return out.toString();
}

/// The classes among [sources] that are widgets, with Flutter's.
///
/// Classes are known by name only, so a name that one class of the repository
/// has as a widget and another has as something else is left out: a finding
/// has to be one.
Set<String> widgetClasses(Iterable<String> sources) {
  final declared = <(String, String?)>[];
  for (final source in sources) {
    for (final match in _classDeclaration.allMatches(source)) {
      declared.add((match.group(1)!, match.group(2)));
    }
  }
  final widgets = {...flutterWidgets};
  var grew = true;
  while (grew) {
    grew = false;
    for (final (name, parent) in declared) {
      if (parent != null && widgets.contains(parent) && widgets.add(name)) {
        grew = true;
      }
    }
  }
  final ambiguous = {
    for (final (name, parent) in declared)
      if (widgets.contains(name) &&
          !flutterWidgets.contains(name) &&
          (parent == null || !widgets.contains(parent)))
        name,
  };
  return widgets.difference(ambiguous);
}

/// The declarations in [source] (of the file at [path]) that return a widget
/// of [widgets].
List<Finding> check(String path, String source, Set<String> widgets) {
  final code = blankedOut(source);
  final lines = source.split("\n");
  // The type is read as any name, and judged against [widgets] below.
  final declaration = RegExp(
    r"^[ \t]*((?:(?:static|external)[ \t]+)*)"
    r"((?:List|Iterable|Future|Set)[ \t]*<[ \t]*\w+\??[ \t]*>\??|\w+\??)"
    r"[ \t]+(get[ \t]+)?([A-Za-z_]\w*)[ \t]*(?:<[^<>(){};]*>)?[ \t]*"
    r"(\(|=>|\{|;)",
    multiLine: true,
  );
  final found = <Finding>[];
  for (final match in declaration.allMatches(code)) {
    final returned = match.group(2)!;
    final inner = RegExp(r"\w+").allMatches(returned).map((m) => m.group(0)!);
    final isCollection = returned.contains("<");
    final base = isCollection ? inner.last : inner.first;
    if (!widgets.contains(base)) continue;
    final name = match.group(4)!;
    final getter = match.group(3) != null;
    // `Widget Function(...) x`, and a parameter such as `Widget child,`.
    if (name == "Function") continue;
    if (!getter && match.group(5) == ";") continue;
    if (name == "build" && !getter) continue;
    // `Theme.of(context)`: finds a widget above, builds nothing.
    if ((name == "of" || name == "maybeOf") && !getter) continue;
    final line = _lineOf(code, match.start + match.group(0)!.indexOf(returned));
    if (_overrides(lines, line - 1) || _allowed(lines, line - 1)) continue;
    found.add(Finding(path, line, lines[line - 1].trim()));
  }
  return found;
}

int _lineOf(String code, int offset) {
  var line = 1;
  for (var i = 0; i < offset; i++) {
    if (code.codeUnitAt(i) == 10) line++;
  }
  return line;
}

bool _overrides(List<String> lines, int index) {
  for (var i = index - 1; i >= 0; i--) {
    final text = lines[i].trim();
    if (text.startsWith("@")) {
      if (text.startsWith("@override")) return true;
      continue;
    }
    return false;
  }
  return false;
}

bool _allowed(List<String> lines, int index) {
  for (var i = index - 1; i >= 0; i--) {
    final text = lines[i].trim();
    if (_allowance.hasMatch(text)) return true;
    if (text.startsWith("@") || text.startsWith("///")) continue;
    return false;
  }
  return false;
}

/// The Dart files this check reads, under [root].
List<File> sourceFiles(Directory root) {
  final libs = <Directory>[
    Directory("${root.path}/lib"),
    // Packages live one level down, in their layer folder.
    for (final layer in Directory("${root.path}/packages").listSync())
      if (layer is Directory)
        for (final entity in layer.listSync())
          if (entity is Directory) Directory("${entity.path}/lib"),
  ];
  return [
    for (final lib in libs)
      if (lib.existsSync())
        for (final entity in lib.listSync(recursive: true))
          if (entity is File &&
              entity.path.endsWith(".dart") &&
              !entity.path.endsWith(".mapper.dart") &&
              !entity.path.endsWith(".g.dart") &&
              !entity.path.contains("/l10n/"))
            entity,
  ]..sort((a, b) => a.path.compareTo(b.path));
}

void main(List<String> args) {
  final root = Directory.current;
  final files = sourceFiles(root);
  final sources = {
    for (final file in files) file.path: file.readAsStringSync(),
  };
  final widgets = widgetClasses(sources.values.map(blankedOut));
  final findings = [
    for (final MapEntry(:key, :value) in sources.entries)
      ...check(key.substring(root.path.length + 1), value, widgets),
  ];
  if (findings.isEmpty) {
    stdout.writeln("No method returns a widget.");
    return;
  }
  stderr
    ..writeln("${findings.length} declarations return a widget:")
    ..writeln();
  for (final finding in findings) {
    stderr.writeln("  $finding");
  }
  stderr
    ..writeln()
    ..writeln(
      "A widget comes from a widget class, not a method: make each of these a "
      "StatelessWidget (or StatefulWidget) and construct that instead.",
    )
    ..writeln(
      "Where a method really is required, put "
      "`// widget-method: allowed (<reason>)` on the line above it.",
    );
  exit(1);
}
