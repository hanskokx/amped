import "dart:async";

import "package:amped_maki/amped_maki_core.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:flutter/foundation.dart";

import "../editor/code_editor.dart";

/// How a compile of a script went, for the studio to word.
sealed class CompileOutcome {
  const CompileOutcome();
}

/// The script compiled and [file] was written beside it.
class Compiled extends CompileOutcome {
  const Compiled(this.file);

  final String file;
}

/// The script has [errors] errors; they are in the problems list.
class CompileFailed extends CompileOutcome {
  const CompileFailed(this.errors);

  final int errors;
}

/// The open file is not a script.
class NotAScript extends CompileOutcome {
  const NotAScript();
}

/// The state of a studio window: the project, the files open in tabs, the
/// problems found in the scripts, and what has changed since the last save.
///
/// Text is edited straight into the project's files. A change is analyzed a
/// moment after the last keystroke, so a person typing is not made to wait;
/// [analyzeNow] does it at once.
class SkinStudioController extends ChangeNotifier {
  SkinStudioController(
    this.project, {
    this.analyzeDelay = const Duration(milliseconds: 300),
  }) {
    for (final path in project.files.paths) {
      if (isText(path)) _saved[path] = project.files.readText(path) ?? "";
    }
    _subscription = project.files.changes.listen((_) => _languageStale = true);
  }

  final SkinProject project;

  /// How long after the last change a script is analyzed.
  final Duration analyzeDelay;

  final List<String> _open = [];
  String? _active;
  final Map<String, String> _saved = {};
  final Set<String> _dirty = {};
  Map<String, List<MakiDiagnostic>> _problems = {};
  Timer? _timer;
  StreamSubscription<SkinFileChange>? _subscription;
  MakiLanguageService? _language;
  bool _languageStale = true;

  /// The files open in tabs, in the order of the tabs.
  List<String> get openPaths => List.unmodifiable(_open);

  /// The file shown, or null when none is open.
  String? get activePath => _active;

  /// Whether [path] has changes that are not saved.
  bool isDirty(String path) => _dirty.contains(path);

  /// Whether anything has changes that are not saved.
  bool get hasUnsavedChanges => _dirty.isNotEmpty;

  /// The problems of the script last analyzed, by the file they are in.
  Map<String, List<MakiDiagnostic>> get problems => _problems;

  /// The problems in [path].
  List<MakiDiagnostic> problemsIn(String path) => [
    for (final d in _problems[path] ?? const <MakiDiagnostic>[]) d,
  ];

  /// Every problem, errors first, then in the order of the files.
  List<MakiDiagnostic> get allProblems {
    final all = [for (final list in _problems.values) ...list];
    all.sort((a, b) => a.severity.index.compareTo(b.severity.index));
    return all;
  }

  /// Whether [path] is text the studio edits.
  static bool isText(String path) {
    final lower = path.toLowerCase();
    return const [
      ".m",
      ".mi",
      ".xml",
      ".txt",
      ".md",
    ].any(lower.endsWith);
  }

  /// Whether [path] is a script source.
  static bool isScript(String path) {
    final lower = path.toLowerCase();
    return lower.endsWith(".m") || lower.endsWith(".mi");
  }

  /// Whether [path] is an image the studio shows.
  static bool isImage(String path) {
    final lower = path.toLowerCase();
    return const [".bmp", ".png", ".jpg", ".jpeg", ".gif"].any(lower.endsWith);
  }

  /// A request, made by the problems list, to put the caret at a place of an
  /// open file. The editor takes it when it shows that file.
  EditorReveal? get reveal => _reveal;
  EditorReveal? _reveal;

  /// Opens [path] and asks the editor to put the caret at [line] and [column]
  /// (both from 1).
  void revealAt(String path, int line, int column) {
    open(path);
    _reveal = EditorReveal(path, line, column);
    notifyListeners();
  }

  /// Opens [path] in a tab and shows it.
  void open(String path) {
    final kept = project.files.resolve(path);
    if (kept == null) return;
    if (!_open.contains(kept)) _open.add(kept);
    _active = kept;
    _scheduleAnalysis();
    notifyListeners();
  }

  /// Shows the open tab [path].
  void activate(String path) {
    if (!_open.contains(path) || _active == path) return;
    _active = path;
    _scheduleAnalysis();
    notifyListeners();
  }

  /// Closes the tab [path]; the one beside it is shown.
  void close(String path) {
    final at = _open.indexOf(path);
    if (at < 0) return;
    _open.removeAt(at);
    if (_active == path) {
      _active = _open.isEmpty ? null : _open[at.clamp(0, _open.length - 1)];
    }
    notifyListeners();
  }

  /// The text of [path], or an empty text for a file that is not there.
  String textOf(String path) => project.files.readText(path) ?? "";

  /// Replaces the text of [path] with [text].
  void setText(String path, String text) {
    if (text == textOf(path)) return;
    project.files.writeText(path, text);
    _languageStale = true;
    if (text == _saved[path]) {
      _dirty.remove(path);
    } else {
      _dirty.add(path);
    }
    _scheduleAnalysis();
    notifyListeners();
  }

  /// Sets out the script [path] the way `formatMaki` does.
  void format(String path) {
    if (!isScript(path)) return;
    setText(path, formatMaki(textOf(path)));
  }

  /// Compiles the open script and, when it has no error, writes the `.maki`
  /// beside it.
  CompileOutcome compileActive() {
    final path = _active;
    if (path == null || !path.toLowerCase().endsWith(".m")) {
      return const NotAScript();
    }
    final result = analyzeMaki(_sources(), path);
    _problems = _group(result.diagnostics);
    notifyListeners();
    final binary = result.binary;
    if (binary == null) return CompileFailed(result.errors.length);
    final target = "${path.substring(0, path.length - 2)}.maki";
    project.files.write(target, binary);
    notifyListeners();
    return Compiled(target);
  }

  /// The language service for the project as it is now, seen from the script
  /// [path]. It is kept until a file changes.
  MakiLanguageService? languageFor(String path) {
    if (!isScript(path)) return null;
    final kept = _language;
    if (!_languageStale && kept != null && kept.entry == path) return kept;
    _languageStale = false;
    return _language = MakiLanguageService(_sources(), path);
  }

  /// Records that the project is saved: nothing is unsaved after this.
  void markSaved() {
    _dirty.clear();
    for (final path in project.files.paths) {
      if (isText(path)) _saved[path] = textOf(path);
    }
    notifyListeners();
  }

  /// Looks for problems in the shown script now.
  void analyzeNow() {
    _timer?.cancel();
    final path = _active;
    if (path == null || !path.toLowerCase().endsWith(".m")) {
      if (_problems.isNotEmpty) {
        _problems = {};
        notifyListeners();
      }
      return;
    }
    _problems = _group(analyzeMaki(_sources(), path).diagnostics);
    notifyListeners();
  }

  void _scheduleAnalysis() {
    _timer?.cancel();
    _timer = Timer(analyzeDelay, analyzeNow);
  }

  MakiMemorySources _sources() => MakiMemorySources({
    for (final path in project.files.paths)
      if (isScript(path)) path: textOf(path),
  });

  Map<String, List<MakiDiagnostic>> _group(List<MakiDiagnostic> all) {
    final grouped = <String, List<MakiDiagnostic>>{};
    for (final d in all) {
      grouped.putIfAbsent(d.path ?? _active ?? "", () => []).add(d);
    }
    return grouped;
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
