// Fails when the app draws a control with a design library instead of asking
// amped_platform_ui for it.
//
// Run from the repository root, after `flutter pub get` (it resolves the
// workspace with the analyzer package, so it needs the package config):
//
//     dart run tool/ci/check_platform_widgets.dart
//     dart run tool/ci/check_platform_widgets.dart --update
//
// Reported, in the app's `lib/` and each package's `lib/`:
//
// * every widget of a design library ([designLibraries]) that is built,
// * Flutter's `Icon` and `ImageIcon`, which `PlatformGlyph` draws,
// * every call to a design library's `show...` function.
//
// All of them, whether amped_platform_ui has a replacement or not: a control it
// does not offer is added to it. Styles, colors and lookups such as
// `Theme.of` are not widgets and are not reported.
//
// Not checked: the package itself, the shared widgets and the studios
// ([exemptPackages]), which have their own rule in docs/architecture.md, and
// generated files. A declaration with
// `// platform-widget: allowed (<reason>)` on the line above the control is let
// through; the reason is required.
//
// The uses there already are listed in [baselinePath], counted by file and
// control. A count may only fall: more uses than listed fail, and so do fewer,
// until `--update` lowers the list. `--update` never raises a count; when a
// file moves, rename its entries by hand. With no list at all, `--update`
// writes the first one.
import "dart:io";

import "package:analyzer/dart/analysis/analysis_context_collection.dart";
import "package:analyzer/dart/analysis/results.dart";
import "package:analyzer/dart/ast/ast.dart";
import "package:analyzer/dart/ast/visitor.dart";
import "package:analyzer/dart/element/element.dart";

import "check_localizations.dart" show includedPaths, productionFiles;

/// The list of uses that are there already.
const String baselinePath = "tool/ci/platform_widgets_baseline.txt";

/// The packages whose widgets have a platform's or Amped's own look to draw.
const Set<String> designLibraries = <String>{
  "cupertino_ui",
  "fluent_ui",
  "liquid_glass_widgets",
  "material_ui",
  "yaru",
};

/// Packages that draw with a design library themselves: the platform widgets,
/// the shared widgets, and the studios, which use the shared ones.
const Set<String> exemptPackages = <String>{
  "packages/core/amped_code_editor",
  "packages/core/amped_platform_ui",
  "packages/core/amped_shared_ui",
  "packages/feature/amped_skin_studio",
  "packages/feature/amped_vis_studio",
};

/// What amped_platform_ui offers in place of a control.
const Map<String, String> replacements = <String, String>{
  "AlertDialog": "PlatformDialog",
  "AnimatedIcon": "PlatformAnimatedIcon",
  "AppBar": "PlatformAppBar",
  "Card": "PlatformCard",
  "Checkbox": "PlatformCheckbox",
  "CheckboxListTile": "PlatformCheckboxListTile",
  "CheckboxMenuButton": "PlatformCheckboxMenuButton",
  "Chip": "PlatformChip",
  "CircleAvatar": "PlatformCircleAvatar",
  "CircularProgressIndicator": "PlatformProgressRing",
  "DefaultTabController": "PlatformTabController",
  "Divider": "PlatformDivider",
  "DropdownButton": "PlatformDropdownButton",
  "DropdownButtonFormField": "PlatformDropdownFormField",
  "DropdownMenuItem": "PlatformDropdownMenuItem",
  "ExpansionTile": "PlatformExpansionTile",
  "FilledButton": "PlatformFilledButton",
  "FilterChip": "PlatformFilterChip",
  "FloatingActionButton": "PlatformFloatingButton",
  "Icon": "PlatformGlyph",
  "IconButton": "PlatformIconButton",
  "InkResponse": "PlatformInkResponse",
  "InkWell": "PlatformInkWell",
  "InputDecorator": "PlatformInputDecorator",
  "LicensePage": "PlatformLicensePage",
  "LinearProgressIndicator": "PlatformProgressBar",
  "ListTile": "PlatformListTile",
  "Material": "PlatformMaterial",
  "MaterialApp": "PlatformApp",
  "MenuAnchor": "PlatformMenuAnchor",
  "MenuItemButton": "PlatformMenuItemButton",
  "OutlinedButton": "PlatformOutlinedButton",
  "PopupMenuButton": "PlatformPopupMenuButton",
  "PopupMenuDivider": "PlatformPopupMenuDivider",
  "PopupMenuItem": "PlatformPopupMenuItem",
  "Radio": "PlatformRadio",
  "RadioListTile": "PlatformRadioListTile",
  "RadioMenuButton": "PlatformRadioMenuButton",
  "RefreshIndicator": "PlatformRefreshIndicator",
  "Scaffold": "PlatformScaffold",
  "Scrollbar": "PlatformScrollbar",
  "SearchBar": "PlatformSearchBar",
  "SegmentedButton": "PlatformSegmented",
  "SelectableText": "PlatformSelectableText",
  "SelectionArea": "PlatformSelectionArea",
  "Slider": "PlatformSlider",
  "SliderTheme": "PlatformSliderTheme",
  "SnackBar": "platformSnackBar",
  "SnackBarAction": "PlatformSnackBarAction",
  "Switch": "PlatformSwitch",
  "SwitchListTile": "PlatformSwitchListTile",
  "Tab": "PlatformTab",
  "TabBar": "PlatformTabBar",
  "TabBarView": "PlatformTabView",
  "TextButton": "PlatformTextButton",
  "TextField": "PlatformTextField",
  "TextSelectionTheme": "PlatformTextSelectionTheme",
  "Theme": "PlatformTheme",
  "Tooltip": "PlatformTooltip",
  "VerticalDivider": "PlatformVerticalDivider",
  "showDialog": "showPlatformDialog",
  "showLicensePage": "showPlatformLicensePage",
  "showMenu": "showPlatformMenu",
  "showModalBottomSheet": "showPlatformSheet",
};

/// A comment that lets a control through.
final RegExp _allowance = RegExp(
  r"//\s*platform-widget:\s*allowed\s*\(\S.*\)",
);

/// One control drawn with a design library.
class Finding {
  const Finding(this.path, this.line, this.control);

  final String path;
  final int line;

  /// The widget's class, or the function's name.
  final String control;
}

/// A file and a control it uses.
typedef Use = ({String path, String control});

/// Whether [path], relative to the root, is in an exempt package.
bool isExempt(String path) =>
    exemptPackages.any((package) => path.startsWith("$package/"));

String? _packageOf(Element element) {
  final uri = element.library?.uri;
  if (uri == null || uri.scheme != "package") return null;
  return uri.pathSegments.first;
}

bool _isWidget(InterfaceElement element) => element.allSupertypes.any(
  (type) =>
      type.element.name == "Widget" && _packageOf(type.element) == "flutter",
);

class _Visitor extends RecursiveAstVisitor<void> {
  _Visitor(this.path, this.unit);

  final String path;
  final ResolvedUnitResult unit;
  final List<Finding> found = <Finding>[];
  late final List<String> _lines = unit.content.split("\n");

  void _report(AstNode node, String control) {
    final line = unit.lineInfo.getLocation(node.offset).lineNumber;
    for (var i = line - 2; i >= 0; i--) {
      final text = _lines[i].trim();
      if (_allowance.hasMatch(text)) return;
      if (!text.startsWith("//")) break;
    }
    found.add(Finding(path, line, control));
  }

  void _construction(AstNode node, ConstructorElement? constructor) {
    final type = constructor?.enclosingElement;
    final name = type?.name;
    if (type == null || name == null || !_isWidget(type)) return;
    final icon =
        (name == "Icon" || name == "ImageIcon") &&
        _packageOf(type) == "flutter";
    if (icon || designLibraries.contains(_packageOf(type))) {
      _report(node, name);
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _construction(node, node.constructorName.element);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitDotShorthandConstructorInvocation(
    DotShorthandConstructorInvocation node,
  ) {
    _construction(node, node.element);
    super.visitDotShorthandConstructorInvocation(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final function = node.methodName.element;
    if (function is TopLevelFunctionElement &&
        node.methodName.name.startsWith("show") &&
        designLibraries.contains(_packageOf(function))) {
      _report(node, node.methodName.name);
    }
    super.visitMethodInvocation(node);
  }
}

/// The controls [unit], at [path], draws with a design library.
List<Finding> check(String path, ResolvedUnitResult unit) {
  final visitor = _Visitor(path, unit);
  unit.unit.accept(visitor);
  return visitor.found;
}

/// How many times each file uses each control.
Map<Use, int> counts(Iterable<Finding> findings) {
  final result = <Use, int>{};
  for (final finding in findings) {
    final use = (path: finding.path, control: finding.control);
    result[use] = (result[use] ?? 0) + 1;
  }
  return result;
}

/// The list in [text]: a `path control count` line each, and `#` comments.
Map<Use, int> parseBaseline(String text) => <Use, int>{
  for (final line in text.split("\n"))
    if (line.trim().isNotEmpty && !line.startsWith("#"))
      if (line.trim().split(" ") case [final path, final control, final count])
        (path: path, control: control): int.parse(count),
};

/// [baseline] as the text of its file.
String formatBaseline(Map<Use, int> baseline) {
  final lines = <String>[
    for (final MapEntry(:key, :value) in baseline.entries)
      "${key.path} ${key.control} $value",
  ]..sort();
  return "# Design-library controls still to move to amped_platform_ui, as\n"
      "# `file control count`. Counts only fall: see\n"
      "# tool/ci/check_platform_widgets.dart.\n"
      "${lines.map((line) => "$line\n").join()}";
}

/// What is wrong with [actual] against [baseline].
List<String> compare(Map<Use, int> actual, Map<Use, int> baseline) {
  final errors = <String>[];
  for (final use in <Use>{...actual.keys, ...baseline.keys}) {
    final now = actual[use] ?? 0;
    final listed = baseline[use] ?? 0;
    if (now > listed) {
      final replacement = replacements[use.control];
      errors.add(
        "${use.path}: $now ${use.control}, $listed listed. "
        "${replacement == null ? "amped_platform_ui has no control for it: "
                  "add one to amped_platform_ui and use that" : "Use $replacement"}.",
      );
    } else if (now < listed) {
      errors.add(
        "${use.path}: $now ${use.control}, $listed listed. Lower the list "
        "with --update.",
      );
    }
  }
  return errors..sort();
}

/// [baseline] lowered to [actual]: no count rises and nothing is added.
Map<Use, int> shrink(Map<Use, int> actual, Map<Use, int> baseline) =>
    <Use, int>{
      for (final MapEntry(:key, :value) in baseline.entries)
        if ((actual[key] ?? 0) > 0)
          key: actual[key]! < value ? actual[key]! : value,
    };

Future<void> main(List<String> args) async {
  final root = Directory.current;
  final prefix = "${root.path}${Platform.pathSeparator}";
  final findings = <Finding>[];
  final collection = AnalysisContextCollection(
    includedPaths: includedPaths(root),
  );
  var checked = 0;
  try {
    for (final file in productionFiles(root)) {
      final path = file.path.substring(prefix.length);
      if (isExempt(path)) continue;
      final result = await collection
          .contextFor(file.path)
          .currentSession
          .getResolvedUnit(file.path);
      if (result is! ResolvedUnitResult) {
        stderr.writeln("Could not analyze $path.");
        exit(2);
      }
      checked++;
      findings.addAll(check(path, result));
    }
  } finally {
    await collection.dispose();
  }

  final actual = counts(findings);
  final file = File(baselinePath);
  var baseline = file.existsSync()
      ? parseBaseline(file.readAsStringSync())
      : <Use, int>{};

  if (args.contains("--update")) {
    baseline = file.existsSync() ? shrink(actual, baseline) : actual;
    file.writeAsStringSync(formatBaseline(baseline));
  }

  final errors = compare(actual, baseline);
  if (errors.isNotEmpty) {
    stderr.writeln("${errors.length} platform widget problems:");
    for (final error in errors) {
      stderr.writeln("  - $error");
    }
    stderr
      ..writeln()
      ..writeln(
        "Ask amped_platform_ui for the control. Where a design library's own "
        "is really required, put `// platform-widget: allowed (<reason>)` on "
        "the line above it.",
      );
    exit(1);
  }

  final total = actual.values.fold(0, (sum, count) => sum + count);
  stdout.writeln(
    "No new design library controls ($checked files, $total still listed).",
  );
}
