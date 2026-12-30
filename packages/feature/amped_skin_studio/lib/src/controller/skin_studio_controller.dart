import "dart:async";
import "dart:convert";

import "package:amped_classic_skin/amped_classic_skin.dart"
    show PlEditConfig, parsePlEditConfig;
import "package:amped_maki/amped_maki_core.dart";
import "package:amped_shared_ui/design.dart" show GuideRequest;
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";
import "package:flutter/painting.dart" show Axis, AxisDirection;

import "../debug/skin_debug_session.dart";
import "../editor/code_editor.dart";
import "../editor/edits.dart";
import "../editor/skin_colors.dart";
import "../editor/xml_format.dart";
import "../graphics/bitmap_document.dart";
import "../graphics/cursor_document.dart";
import "../graphics/edited_file.dart";
import "../graphics/paint_state.dart";
import "../graphics/window_art.dart";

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

/// How serious a line of the console is.
enum ConsoleSeverity { info, warning, error }

/// One use of a name: where it is, and the text of its line.
class SkinReference {
  const SkinReference(this.path, this.line, this.column, this.text);

  final String path;
  final int line;
  final int column;
  final String text;
}

/// One line of the console: what happened, how serious it is, and when.
class ConsoleLine {
  const ConsoleLine(this.text, this.severity, this.time);

  final String text;
  final ConsoleSeverity severity;
  final DateTime time;
}

/// What the person answers when the studio asks about changes that are not
/// saved.
enum LeaveAnswer { save, discard, cancel }

/// What can have a tab that is not a file of the skin.
enum StudioPanel {
  /// The skin as it looks.
  preview,

  /// What the studio reports as it works.
  console,

  /// The guides and the classes of the language.
  reference,

  /// A classic skin's windows as one picture, to draw art across.
  windows;

  /// Whether it is drawn on, with the drawing editor's tools.
  bool get isDrawn => this == windows;

  /// The id of its tab; no file of a skin is named like this.
  String get tabId => "::$name";

  /// The panel whose tab is [id], or null for a file.
  static StudioPanel? of(String? id) =>
      values.where((panel) => panel.tabId == id).firstOrNull;
}

/// How the last export stands to the skin as it is.
enum ExportState { never, changed, current }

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
    bool unsaved = false,
    SkinStudioFile? restore,
    String? exported,
  }) : _neverSaved = unsaved,
       _exported = restore?.exported ?? exported,
       saveExplained = restore?.saveExplained ?? false {
    _savedPaths = unsaved ? {} : project.files.paths.toSet();
    for (final path in project.files.paths) {
      _disk[path] = project.files.read(path)!;
    }
    for (final path in project.files.paths) {
      if (isText(path)) _saved[path] = project.files.readText(path) ?? "";
    }
    _subscription = project.files.changes.listen((_) {
      _languageStale = true;
      _fingerprint = null;
      // Once the problems are listed, the list follows the files.
      if (!_checked) return;
      _recheck?.cancel();
      _recheck = Timer(analyzeDelay, check);
    });
    if (restore != null) _restore(restore);
  }

  // Each file as it was last saved, or as it was opened in a project that has
  // no file yet, and that of a renamed one under its new name.
  final Map<String, Uint8List> _disk = {};
  final Map<String, Uint8List> _moved = {};

  /// Whether the project is in no file yet, so that only the whole of it can
  /// be saved.
  bool get neverSaved => _neverSaved;

  /// Whether files were deleted or renamed since the last save.
  bool get hasMovedFiles => _removed.isNotEmpty || _moved.isNotEmpty;

  /// The project file to write when only [path] is saved: it as it is now,
  /// with the binary of a script, and every other file as last saved. Files
  /// deleted or renamed since are written as such, whichever file is saved.
  SkinStudioFile snapshotSaving(String? path) {
    if (_neverSaved) return snapshot();
    final files = <String, List<int>>{
      for (final MapEntry(:key, :value) in _disk.entries)
        if (project.files.exists(key)) key: value,
      for (final MapEntry(:key, :value) in _moved.entries)
        if (project.files.exists(key)) key: value,
    };
    for (final each in _savedWith(path)) {
      files[each] = project.files.read(each)!;
    }
    return SkinStudioFile(
      SkinProject.fromFiles(files, fallbackName: project.name),
      layers: {
        ..._layersSaving(path),
      },
      marks: _marksSaving(path),
      windowArt: path == _windows ? _artLayers : _savedArtLayers,
      windowArtToggled: [
        ...path == _windows ? _artToggled : _savedArtToggled,
      ],
      openPaths: openPaths,
      activePath: _active,
      breakpoints: [for (final b in debug.breakpoints) (b.file, b.line)],
      exported: _exported,
      saveExplained: saveExplained,
    );
  }

  // The layers as last saved, but for those of [path] and of renamed files.
  Map<String, List<SkinLayer>> _layersSaving(String? path) =>
      _saving(path, _savedLayers, _layers);

  Map<String, SkinMarks> _marksSaving(String? path) =>
      _saving(path, _savedMarks, _marks);

  Map<String, T> _saving<T>(
    String? path,
    Map<String, T> saved,
    Map<String, T> now,
  ) {
    bool current(String key) =>
        (path != null && _isOf(key, path)) ||
        _moved.keys.any((moved) => _isOf(key, moved));
    bool there(String key) => project.files.exists(key.split("#").first);
    return {
      for (final MapEntry(:key, :value) in saved.entries)
        if (!current(key) && there(key)) key: value,
      for (final MapEntry(:key, :value) in now.entries)
        if (current(key)) key: value,
    };
  }

  List<String> _savedWith(String? path) => [
    if (path != null && project.files.exists(path)) path,
    if (path != null && isScript(path))
      ?project.files.resolve("${path.substring(0, path.length - 2)}.maki"),
  ];

  /// Records that [path] is saved, as [snapshotSaving] wrote it.
  void markFileSaved(String? path) {
    if (_neverSaved) return markSaved();
    _savedLayers = _layersSaving(path);
    _savedMarks = _marksSaving(path);
    if (path == _windows) _keepArtSaved();
    _disk
      ..addAll(_moved)
      ..removeWhere((key, _) => !project.files.exists(key));
    _moved.clear();
    _removed.clear();
    for (final each in _savedWith(path)) {
      _disk[each] = project.files.read(each)!;
    }
    _savedPaths = _disk.keys.toSet();
    if (path == null) return notifyListeners();
    if (_edited[path] case final document?) {
      _savedEdited[path] = (project.files.read(path)!, document.encode());
    }
    if (isText(path)) _saved[path] = textOf(path);
    _dirty.remove(path);
    notifyListeners();
  }

  /// Puts [path] back to how it was last saved; a file that never was is
  /// taken out of the project.
  void revert(String path) {
    final bytes = _disk[path] ?? _moved[path];
    if (bytes == null) return deleteFile(path);
    _edited.remove(path);
    _savedEdited.remove(path);
    _forgetLayers(path);
    _layers.addAll({
      for (final MapEntry(:key, :value) in _savedLayers.entries)
        if (_isOf(key, path)) key: value,
    });
    if (_savedMarks[path] case final marks?) {
      _marks[path] = marks;
    } else {
      _marks.remove(path);
    }
    project.files.write(path, bytes);
    _dirty.remove(path);
    _languageStale = true;
    _scheduleAnalysis();
    notifyListeners();
  }

  // Takes up where a saved project was left.
  void _restore(SkinStudioFile saved) {
    _layers.addAll(saved.layers);
    _savedLayers = Map.of(_layers);
    _marks.addAll(saved.marks);
    _savedMarks = Map.of(_marks);
    _artLayers = saved.windowArt;
    _artToggled = saved.windowArtToggled.toSet();
    _keepArtSaved();
    for (final path in saved.openPaths) {
      final kept = _tabFor(path);
      if (kept != null && !_open.contains(kept)) _open.add(kept);
    }
    final active = saved.activePath;
    _active = _open.contains(active) ? active : _open.firstOrNull;
    for (final (file, line) in saved.breakpoints) {
      debug.toggleBreakpoint(file, line);
    }
    if (_active != null) _scheduleAnalysis();
  }

  // The layers of pictures that have them, by path, as last written.
  final Map<String, List<SkinLayer>> _layers = {};
  // Those of the project file on disk.
  Map<String, List<SkinLayer>> _savedLayers = const {};

  // The guides and part map switch of pictures, by path, and those of the
  // project file on disk.
  final Map<String, SkinMarks> _marks = {};
  Map<String, SkinMarks> _savedMarks = const {};

  /// The guides of the picture [path], and whether its parts are shown.
  SkinMarks marksOf(String path) => _marks[path] ?? const SkinMarks();

  /// Changes them; the file is unsaved until they are saved, or set back.
  void setMarks(String path, SkinMarks marks) {
    if (marks == marksOf(path)) return;
    if (marks.isPlain) {
      _marks.remove(path);
    } else {
      _marks[path] = marks;
    }
    final disk = _disk[path];
    if (disk != null &&
        marks == (_savedMarks[path] ?? const SkinMarks()) &&
        listEquals(project.files.read(path), disk) &&
        _layersSaved(path)) {
      _dirty.remove(path);
    } else {
      _dirty.add(path);
    }
    notifyListeners();
  }

  String? _exported;
  String? _fingerprint;

  /// Whether the person was told that saving does not export.
  bool saveExplained;

  /// How the last export stands to the skin as it is.
  ExportState get exportState => _exported == null
      ? ExportState.never
      : _exported == (_fingerprint ??= project.fingerprint)
      ? ExportState.current
      : ExportState.changed;

  /// Records that the skin as it is now has been exported.
  void markExported([String? fingerprint]) {
    _exported = fingerprint ?? (_fingerprint ??= project.fingerprint);
    notifyListeners();
  }

  /// The project as a project file keeps it.
  SkinStudioFile snapshot() => SkinStudioFile(
    project,
    layers: Map.of(_layers),
    marks: Map.of(_marks),
    windowArt: _artLayers,
    windowArtToggled: [..._artToggled],
    openPaths: openPaths,
    activePath: _active,
    breakpoints: [for (final b in debug.breakpoints) (b.file, b.line)],
    exported: _exported,
    saveExplained: saveExplained,
  );

  final SkinProject project;

  /// The debugger of this project's scripts.
  final SkinDebugSession debug = SkinDebugSession();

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
  List<SkinIssue> _issues = const [];
  bool _checked = false;
  Timer? _recheck;

  /// The files open in tabs, in the order of the tabs.
  List<String> get openPaths => List.unmodifiable(_open);

  /// The file shown, or null when none is open.
  String? get activePath => _active;

  Axis? _splitAxis;
  // The two files shown together, in the order of the panes.
  (String, String)? _pair;
  // A tab picked to be split with the active one.
  String? _picked;
  // The half of the split that was moved off the tab bar into its pane.
  String? _docked;

  /// The two files shown at once, or null while one is shown: a split is of
  /// its two tabs, so another tab is shown on its own.
  (String, String)? get splitPair {
    final pair = _pair;
    if (pair == null || (_active != pair.$1 && _active != pair.$2)) {
      return null;
    }
    return pair;
  }

  /// How the two files of [splitPair] are placed: [Axis.horizontal] side by
  /// side, [Axis.vertical] one above the other.
  Axis? get splitAxis => splitPair == null ? null : _splitAxis;

  /// The tab that is in a pane of the split shown and so not on the tab bar.
  String? get dockedPath => splitPair == null ? null : _docked;

  /// Whether the tab [path] can be dropped into a half of the editors.
  bool canDock(String path) => _open.contains(path) && _open.length > 1;

  /// Shows the tab [path] in the half of the editors at [side], beside the
  /// file shown; when that is [path] itself, beside its neighbor.
  void dock(String path, AxisDirection side) {
    if (!canDock(path)) return;
    final pair = splitPair;
    final first = side == AxisDirection.left || side == AxisDirection.up;
    String? host;
    if (pair != null) {
      // The other half stays; with a third file, the one not under it.
      host = switch (path) {
        _ when path == pair.$1 => pair.$2,
        _ when path == pair.$2 => pair.$1,
        _ => first ? pair.$2 : pair.$1,
      };
    } else if (_active != path) {
      host = _active;
    } else {
      final at = _open.indexOf(path);
      host = _open[at > 0 ? at - 1 : at + 1];
    }
    if (host == null) return;
    keep(path);
    keep(host);
    _pair = first ? (path, host) : (host, path);
    _docked = path;
    _picked = null;
    _splitAxis = side == AxisDirection.left || side == AxisDirection.right
        ? Axis.horizontal
        : Axis.vertical;
    _active = host;
    notifyListeners();
  }

  /// Ends the split by taking [path] out of its pane: it is on the tab bar
  /// again, and the other file is shown.
  void undock(String path) {
    final pair = splitPair;
    if (pair == null) return;
    final other = path == pair.$1 ? pair.$2 : pair.$1;
    _pair = null;
    _active = other;
    notifyListeners();
  }

  /// The tabs marked beside the active one: the one picked, or else the other
  /// half of the split shown.
  Set<String> get markedPaths {
    final picked = _picked;
    if (picked != null) return {picked};
    final pair = splitPair;
    if (pair == null) return const {};
    return {pair.$1 == _active ? pair.$2 : pair.$1};
  }

  /// Whether there are two tabs to show at once.
  bool get canSplit => _picked != null || splitPair != null;

  /// Picks the open tab [path] to be split with the active one, or lets it go
  /// when it is picked already.
  void pick(String path) {
    if (!_open.contains(path) || path == _active) return;
    keep(path);
    _picked = _picked == path ? null : path;
    notifyListeners();
  }

  /// Shows the active file and the picked one along [axis], or turns the split
  /// shown that way. Does nothing without two tabs.
  void split(Axis axis) {
    final active = _active;
    final picked = _picked;
    if (active != null && picked != null) {
      keep(active);
      _pair = (active, picked);
      _docked = picked;
      _picked = null;
    } else if (splitPair == null) {
      return;
    }
    _splitAxis = axis;
    notifyListeners();
  }

  /// Goes back to showing one file.
  void unsplit() {
    if (_pair == null) return;
    _pair = null;
    notifyListeners();
  }

  Completer<LeaveAnswer>? _leaving;

  /// Whether the studio is asking what to do with changes that are not saved.
  bool get asking => _leaving != null;

  /// How many files have changes that are not saved.
  int get unsavedCount => _neverSaved
      ? project.files.paths.length
      : {..._dirty, ..._removed}.length;

  /// Asks what to do with the changes that are not saved; completes when the
  /// person answers. A second ask while one is open cancels the first.
  Future<LeaveAnswer> askToLeave() {
    _leaving?.complete(LeaveAnswer.cancel);
    final completer = _leaving = Completer<LeaveAnswer>();
    notifyListeners();
    return completer.future;
  }

  /// Answers the question [askToLeave] asked.
  void answerLeave(LeaveAnswer answer) {
    final completer = _leaving;
    if (completer == null) return;
    _leaving = null;
    completer.complete(answer);
    notifyListeners();
  }

  // The files the saved project has, and those of them deleted since.
  Set<String> _savedPaths = {};
  final Set<String> _removed = {};

  // A project that is in no file yet, a converted one say.
  bool _neverSaved;

  // The pictures and cursors being drawn on.
  final Map<String, EditedFile> _edited = {};
  // By path: the file's bytes as saved, and those bytes encoded again, which
  // is what an unchanged one encodes to.
  final Map<String, (Uint8List, Uint8List)> _savedEdited = {};

  /// Where [wrapLines] is kept.
  static const String wrapKey = "amped.skinStudio.wrapLines";
  KeyValueStore? _settings;
  bool _wrapLines = false;

  /// Whether the code goes on to the next row at the edge of its pane.
  bool get wrapLines => _wrapLines;

  set wrapLines(bool value) {
    if (value == _wrapLines) return;
    _wrapLines = value;
    unawaited(_settings?.setBool(wrapKey, value));
    notifyListeners();
  }

  /// Reads how the editor is set from [store], and writes it there from now
  /// on.
  void keepIn(KeyValueStore store) {
    paint.keepIn(store);
    _settings = store;
    _wrapLines = store.getBool(wrapKey) ?? _wrapLines;
  }

  /// The tool and color the pictures are drawn with.
  final PaintState paint = PaintState();

  /// The pixels or layers copied in a bitmap, to paste in this or another one.
  Copied? get clipboard => _clipboard;
  Copied? _clipboard;

  set clipboard(Copied? patch) {
    _clipboard = patch;
    notifyListeners();
  }

  /// The bitmap of [path] to draw on, kept with its undo steps while the
  /// studio is open; null for a file that is not a readable `.bmp` or `.png`.
  BitmapDocument? bitmapFor(String path) =>
      path == _windows ? _windowArt() : _fileBitmap(path);

  BitmapDocument? _fileBitmap(String path) => _editedFor(path, (bytes) {
    final document = BitmapDocument.decode(path, bytes);
    final layers = _layers[path];
    if (document != null && layers != null && !document.loadLayers(layers)) {
      // Pictures are opened while the screen is built, too soon to say so.
      scheduleMicrotask(
        () => _problem.value = (path: path, file: path, unread: true),
      );
    }
    return document;
  });

  /// The last thing that could not be read, to tell the person: the file it
  /// concerns, and [unread] for a picture that opened flat because its stored
  /// layers could not be read, rather than a picture that was not placed.
  ValueListenable<({String path, String file, bool unread})?> get problem =>
      _problem;

  final ValueNotifier<({String path, String file, bool unread})?> _problem =
      ValueNotifier(null);

  /// Says that [file] could not be placed in the picture at [path].
  void placeFailed(String path, String? file) =>
      _problem.value = (path: path, file: file ?? "", unread: false);

  /// Takes away what [problem] says, once it has been read.
  void dismissProblem() => _problem.value = null;

  /// Takes back what [placeFailed] said, once a picture has been placed.
  void placed() {
    if (!(_problem.value?.unread ?? true)) _problem.value = null;
  }

  /// The cursor of [path] to edit; null for a file that is not a readable
  /// `.cur` or `.ani`.
  CursorDocument? cursorFor(String path) => _editedFor(path, (bytes) {
    final document = CursorDocument.decode(path, bytes);
    document?.loadLayers(path, _layers);
    return document;
  });

  T? _editedFor<T extends EditedFile>(
    String path,
    T? Function(Uint8List bytes) decode,
  ) {
    final kept = _edited[path];
    if (kept != null) return kept is T ? kept : null;
    final bytes = project.files.read(path);
    if (bytes == null) return null;
    final document = decode(bytes);
    if (document == null) return null;
    _savedEdited[path] = (bytes, document.encode());
    _edited[path] = document;
    return document;
  }

  /// Writes the edited bitmap or cursor of [path] to the project. One changed
  /// back to how it was saved gets its own bytes again, and is not unsaved.
  void commit(String path) {
    if (path == _windows) return _commitArt();
    final document = _edited[path];
    final saved = _savedEdited[path];
    if (document == null) return;
    final encoded = document.encode();
    keep(path);
    _forgetLayers(path);
    if (document is BitmapDocument && document.layered) {
      _layers[path] = document.saveLayers();
    } else if (document is CursorDocument) {
      _layers.addAll(document.saveLayers(path));
    }
    if (saved != null &&
        listEquals(encoded, saved.$2) &&
        _layersSaved(path) &&
        marksOf(path) == (_savedMarks[path] ?? const SkinMarks())) {
      project.files.write(path, saved.$1);
      _dirty.remove(path);
    } else {
      project.files.write(path, encoded);
      _dirty.add(path);
    }
    notifyListeners();
  }

  static final String _windows = StudioPanel.windows.tabId;

  // The art drawn across a classic skin's windows: the picture while it is
  // drawn on, its layers as last drawn and as saved, and the parts switched
  // from how they start.
  BitmapDocument? _art;
  List<SkinLayer> _artLayers = const [];
  List<SkinLayer> _savedArtLayers = const [];
  Set<String> _artToggled = {};
  Set<String> _savedArtToggled = const {};

  BitmapDocument? _windowArt() {
    if (project.kind != SkinKind.classic) return null;
    final kept = _art;
    if (kept != null) return kept;
    final art = BitmapDocument.filled(
      classicArtWidth,
      classicArtHeight,
      0,
      isPng: true,
    );
    if (_artLayers.isNotEmpty && !art.loadLayers(_artLayers)) {
      scheduleMicrotask(
        () => _problem.value = (path: _windows, file: _windows, unread: true),
      );
    }
    return _art = art;
  }

  /// The ids of the parts of the windows that take the art.
  Set<String> get artShown => classicArtShown(_artToggled);

  /// Shows what a skin is opened to where no file of it is: a classic skin's
  /// windows as one picture.
  void openStartingView() {
    if (project.kind == SkinKind.classic && _open.isEmpty) {
      openPanel(StudioPanel.windows);
    }
  }

  /// The windows that take the art.
  Set<ClassicWindow> get artWindows => classicArtWindows(_artToggled);

  /// Gives [window] the art, or leaves all of it with its own pictures. What
  /// was chosen for its sprites is kept.
  void setArtWindow(ClassicWindow window, {required bool on}) {
    final id = classicArtWindowId(window);
    final toggled = {..._artToggled};
    on ? toggled.remove(id) : toggled.add(id);
    if (setEquals(toggled, _artToggled)) return;
    _artToggled = toggled;
    _commitArt();
  }

  /// The parts switched on, in windows that are on or off.
  Set<String> get artChosen => classicArtShown({
    for (final id in _artToggled)
      if (!ClassicWindow.values.any((w) => classicArtWindowId(w) == id)) id,
  });

  /// Gives the parts [ids] the art, or back their own pictures.
  void setArtParts(Set<String> ids, {required bool on}) {
    final toggled = {..._artToggled};
    for (final part in classicArtParts) {
      if (!ids.contains(part.id) || part.fixed) continue;
      // Kept as what differs from how the part starts.
      on == part.shared ? toggled.add(part.id) : toggled.remove(part.id);
    }
    if (setEquals(toggled, _artToggled)) return;
    _artToggled = toggled;
    _commitArt();
  }

  /// What the windows show at each pixel of the art: the art over the
  /// bitmaps as they are without it, and under the parts that are off. [title]
  /// is the song shown as loaded.
  int Function(int x, int y) Function() seenWindows({required String title}) {
    WindowsAround? around;
    ArtResponse? response;
    var revision = -1;
    return () {
      final art = _windowArt()!;
      final beneath = around ??= windowsAround(
        (sheet) {
          final path = sheetPath(sheet);
          return path == null ? null : _fileBitmap(path);
        },
        shown: artShown,
        listColor: listColors.normalBg.toARGB32(),
        title: title,
      );
      if (revision != art.revision) {
        revision = art.revision;
        response = ArtResponse(art);
      }
      final over = response!;
      return (x, y) {
        final at = y * classicArtWidth + x;
        final cover = beneath.cover[at];
        return cover >>> 24 != 0 ? cover : over.over(at, beneath.backdrop[at]);
      };
    };
  }

  // Keeps the art and cuts it into the bitmaps.
  void _commitArt() {
    final art = _windowArt();
    if (art == null) return;
    final blank = !art.layered && art.toRgba().every((byte) => byte == 0);
    _artLayers = blank ? const [] : art.saveLayers();
    _sliceArt(art);
    if (_sameLayers(_orNull(_artLayers), _orNull(_savedArtLayers)) &&
        setEquals(_artToggled, _savedArtToggled)) {
      _dirty.remove(_windows);
    } else {
      _dirty.add(_windows);
    }
    notifyListeners();
  }

  static List<SkinLayer>? _orNull(List<SkinLayer> layers) =>
      layers.isEmpty ? null : layers;

  void _sliceArt(BitmapDocument art) {
    final response = ArtResponse(art);
    final shown = artShown;
    final sheets = <String, List<ClassicArtPlacement>>{};
    for (final part in classicArtParts) {
      for (final placement in part.placements) {
        final list = sheets.putIfAbsent(placement.sheet, () => []);
        if (shown.contains(part.id)) list.add(placement);
      }
    }
    for (final MapEntry(key: sheet, value: placements) in sheets.entries) {
      final path = sheetPath(sheet);
      final document = path == null ? null : _fileBitmap(path);
      if (path == null || document == null) continue;
      final layer = sliceWindowArt(
        response,
        placements,
        original: document.beneathWindowArt,
        width: document.width,
        height: document.height,
      );
      final had = document.layers.where((l) => l.windowArt).firstOrNull;
      if (listEquals(layer, had?.pixels)) continue;
      document.setWindowArt(layer);
      commit(path);
    }
  }

  void _keepArtSaved() {
    _savedArtLayers = _artLayers;
    _savedArtToggled = _artToggled;
    _dirty.remove(_windows);
  }

  // A picture's layers are under its path, a cursor frame's under its path
  // and `#` with the frame.
  static bool _isOf(String key, String path) =>
      key == path || key.startsWith("$path#");

  void _forgetLayers(String path) =>
      _layers.removeWhere((key, _) => _isOf(key, path));

  // Whether the layers of [path] are as they were saved.
  bool _layersSaved(String path) =>
      {
            ..._layers.keys,
            ..._savedLayers.keys,
          }
          .where((key) => _isOf(key, path))
          .every(
            (key) => _sameLayers(_layers[key], _savedLayers[key]),
          );

  static bool _sameLayers(List<SkinLayer>? a, List<SkinLayer>? b) {
    if (a == null || b == null) return a == b;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].name != b[i].name ||
          a[i].visible != b[i].visible ||
          a[i].locked != b[i].locked ||
          a[i].opacity != b[i].opacity ||
          !listEquals(a[i].png, b[i].png) ||
          a[i].mask != b[i].mask ||
          a[i].clipped != b[i].clipped ||
          a[i].vector != b[i].vector ||
          jsonEncode(a[i].workPath) != jsonEncode(b[i].workPath) ||
          a[i].group != b[i].group ||
          a[i].blend != b[i].blend ||
          jsonEncode(a[i].style) != jsonEncode(b[i].style) ||
          jsonEncode(a[i].art) != jsonEncode(b[i].art)) {
        return false;
      }
    }
    return true;
  }

  /// Makes a file at [path] and opens it: a script or XML starts with what
  /// makes it one, anything else empty. Null when [path] is not a name a file
  /// can have or is taken.
  String? createFile(String path, {(int, int) size = (64, 64)}) {
    final clean = SkinFiles.normalize(path.trim());
    if (clean == null || project.files.exists(clean)) return null;
    final lower = clean.toLowerCase();
    final base = lower.split("/").last;
    final start = base == readmeName
        ? newReadme(project.name)
        : base == licenseName
        ? newLicense(project.name, DateTime.now().year)
        : lower.endsWith(".m")
        ? newScript
        : lower.endsWith(".xml")
        ? newXml
        : "";
    final png = lower.endsWith(".png");
    if (png || lower.endsWith(".bmp")) {
      // A blank picture, to be drawn on: clear, or black without transparency.
      final blank = BitmapDocument.filled(
        size.$1,
        size.$2,
        png ? 0 : 0xFF000000,
        isPng: png,
      );
      addFile(clean, blank.encode());
    } else {
      addFile(clean, utf8.encode(start));
    }
    return clean;
  }

  /// The names of the readme and license the studio makes. An export always
  /// keeps them.
  static const String readmeName = "readme.txt";
  static const String licenseName = "license.txt";

  /// What a new readme of the skin [name] holds, to build on.
  static String newReadme(String name) =>
      """
$name
${"=" * name.length}

By: [your name]
Version: 1.0

About
-----
[A sentence or two about the skin and what it was inspired by.]

Installing
----------
Open the skin file with Amped, or pick it in the skin browser.

Credits
-------
[Fonts, pictures and code made by others, with their authors and licenses.]

Changes
-------
1.0: First release.
""";

  /// What a new license of the skin [name] holds, to build on.
  static String newLicense(String name, int year) =>
      """
$name
Copyright (c) $year [your name]

You may use this skin and share unchanged copies of it, free of charge, as
long as this notice and the readme go with it.

You may change it for your own use. Ask before sharing a changed version, or
using its pictures in another skin.

You may not sell it.

Fonts and other work by others keep their own licenses; see the readme.

This skin comes as it is, with no warranty of any kind.
""";

  /// What a new script holds; it compiles as it is.
  static const String newScript = """
#include <lib/std.mi>

System.onScriptLoaded() {
}
""";

  /// What a new XML file holds.
  static const String newXml = """
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<WasabiXML version="1.0">
</WasabiXML>
""";

  // [path], or else it with "copy" and then a number after its name.
  String _free(String path) {
    if (!project.files.exists(path)) return path;
    final slash = path.lastIndexOf("/");
    final dot = path.lastIndexOf(".");
    final cut = dot > slash + 1 ? dot : path.length;
    final (name, suffix) = (path.substring(0, cut), path.substring(cut));
    var free = "$name copy$suffix";
    for (var i = 2; project.files.exists(free); i++) {
      free = "$name copy $i$suffix";
    }
    return free;
  }

  /// Puts a copy of [path] beside it and opens the copy.
  void duplicateFile(String path) {
    final bytes = project.files.read(path);
    if (bytes == null) return;
    final copy = _free(path);
    _copyLayers(path, copy, Map.of(_layers));
    _keepMarks(copy, _marks[path]);
    addFile(copy, bytes, keepLayers: true);
  }

  // The file copied to be pasted: its name, bytes and layers.
  (String, Uint8List, Map<String, List<SkinLayer>>, SkinMarks?)? _copied;

  /// Whether a file has been copied.
  bool get canPasteFile => _copied != null;

  void copyFile(String path) {
    final bytes = project.files.read(path);
    if (bytes == null) return;
    _copied = (
      path,
      bytes,
      {
        for (final MapEntry(:key, :value) in _layers.entries)
          if (_isOf(key, path)) key: value,
      },
      _marks[path],
    );
    notifyListeners();
  }

  /// Puts the copied file in [folder] (`""` for the root) and opens it.
  void pasteFile(String folder) {
    final copied = _copied;
    if (copied == null) return;
    final (from, bytes, layers, marks) = copied;
    final name = from.split("/").last;
    final path = _free(folder.isEmpty ? name : "$folder/$name");
    _copyLayers(from, path, layers);
    _keepMarks(path, marks);
    addFile(path, bytes, keepLayers: true);
  }

  void _keepMarks(String path, SkinMarks? marks) {
    if (marks != null) _marks[path] = marks;
  }

  void _copyLayers(
    String from,
    String to,
    Map<String, List<SkinLayer>> layers,
  ) {
    for (final MapEntry(:key, :value) in layers.entries) {
      if (_isOf(key, from)) _layers[to + key.substring(from.length)] = value;
    }
  }

  /// Gives the file [from] the path [to]; its tab, layers and breakpoints go
  /// with it. False when [to] is not a name it can have or is taken.
  bool renameFile(String from, String to) {
    final clean = SkinFiles.normalize(to.trim());
    if (clean == null || !project.files.rename(from, clean)) return false;
    if (clean == from) return true;
    final open = _open.indexOf(from);
    if (open >= 0) _open[open] = clean;
    if (_active == from) _active = clean;
    if (_previewTab == from) _previewTab = clean;
    _forget(from);
    if (_disk[from] ?? _moved[from] case final bytes?) _moved[clean] = bytes;
    final edited = _edited.remove(from);
    if (edited != null) _edited[clean] = edited;
    _savedEdited.remove(from);
    _copyLayers(from, clean, Map.of(_layers));
    _forgetLayers(from);
    _keepMarks(clean, _marks.remove(from));
    for (final b in debug.breakpoints.where((b) => b.file == from).toList()) {
      debug
        ..toggleBreakpoint(from, b.line)
        ..toggleBreakpoint(clean, b.line);
    }
    _gone(from);
    _saved.remove(clean);
    if (isText(clean)) _languageStale = true;
    _dirty.add(clean);
    _scheduleAnalysis();
    notifyListeners();
    return true;
  }

  /// Takes the file [path] out of the project and closes its tab.
  void deleteFile(String path) {
    close(path);
    _edited.remove(path);
    _savedEdited.remove(path);
    _forgetLayers(path);
    _marks.remove(path);
    for (final b in debug.breakpoints.where((b) => b.file == path).toList()) {
      debug.toggleBreakpoint(path, b.line);
    }
    if (!project.files.remove(path)) return;
    _gone(path);
    _languageStale = true;
    _scheduleAnalysis();
    notifyListeners();
  }

  // [path] is no longer in the project.
  void _gone(String path) {
    _dirty.remove(path);
    _saved.remove(path);
    if (_savedPaths.contains(path)) _removed.add(path);
  }

  /// Puts a new file of [bytes] in the project, unsaved, and opens it.
  void addFile(
    String path,
    Uint8List bytes, {
    bool keepLayers = false,
    bool show = true,
  }) {
    final kept = project.files.resolve(path) ?? path;
    _edited.remove(kept);
    _savedEdited.remove(kept);
    if (!keepLayers) _forgetLayers(kept);
    _removed.remove(kept);
    project.files.write(kept, bytes);
    _dirty.add(kept);
    if (show) {
      open(kept);
    } else {
      notifyListeners();
    }
  }

  /// Brings the font [files] (their names or paths outside the skin, and their
  /// bytes) into [folder], declares each in `skin.xml` and shows it. Gives the
  /// paths they have in the skin, and the names of those that are no font.
  /// A classic skin can have none.
  ({List<String> added, List<String> rejected}) addFonts(
    List<(String, Uint8List)> files, {
    String folder = "",
  }) {
    final added = <String>[];
    final rejected = <String>[];
    if (project.kind != SkinKind.modern)
      return (added: added, rejected: rejected);
    for (final (source, bytes) in files) {
      // A name that can stand in an XML attribute.
      final name = source
          .split(RegExp(r"[/\\]"))
          .last
          .replaceAll(RegExp("[<>\"'&]"), "_");
      if (!skinFontSuffixes.any(name.toLowerCase().endsWith) ||
          !isSkinFontData(bytes)) {
        rejected.add(name);
        continue;
      }
      final path = _free("${folder.isEmpty ? "fonts" : folder}/$name");
      addFile(path, bytes, show: false);
      added.add(path);
      final xml = skinXmlWithFont(project.files, path);
      if (xml != null) setText(project.files.resolve("skin.xml")!, xml);
    }
    final skinXml = project.files.resolve("skin.xml");
    if (added.isNotEmpty && skinXml != null) open(skinXml);
    return (added: added, rejected: rejected);
  }

  /// Draws a new cursor at [path], 32 pixels each way and see-through, or
  /// opens the one that is there. In a modern skin it is named in `skin.xml`.
  void createCursor(String path) {
    if (project.files.resolve(path) != null) {
      open(path);
      return;
    }
    addFile(path, CursorDocument.blankBytes(path));
    _name(path);
  }

  /// Makes an animated cursor beside the still one at [path], starting from
  /// its picture. The classic player uses the animated one; a modern skin's
  /// XML is changed to name it.
  void animateCursor(String path) {
    final still = cursorFor(path);
    if (still == null || still.animated) return;
    final target = "${path.substring(0, path.length - 4)}.ani";
    if (project.files.resolve(target) != null) {
      open(target);
      return;
    }
    addFile(target, still.encodeAnimated());
    if (project.kind != SkinKind.modern) return;
    for (final xml in project.files.paths.toList()) {
      if (!xml.toLowerCase().endsWith(".xml")) continue;
      setText(xml, repointedCursorFile(textOf(xml), path, target));
    }
  }

  /// Brings a cursor file from outside the skin to the slot or name [stem]
  /// (a path without its suffix); [source] is the picked file's name. False
  /// when it is not a cursor that can be read.
  bool importCursor(String stem, String source, Uint8List bytes) {
    final suffix = source.toLowerCase().endsWith(".ani") ? ".ani" : ".cur";
    if (CursorDocument.decode("$stem$suffix", bytes) == null) return false;
    // The player takes the animated file first, so it must not stay beside a
    // still one that was just chosen.
    final animated = project.files.resolve("$stem.ani");
    if (suffix == ".cur" &&
        animated != null &&
        project.kind == SkinKind.classic) {
      close(animated);
      _edited.remove(animated);
      _savedEdited.remove(animated);
      _forgetLayers(animated);
      _dirty.remove(animated);
      project.files.remove(animated);
    }
    addFile("$stem$suffix", bytes);
    _name("$stem$suffix");
    return true;
  }

  /// Gives the cursor file [path] to [target], or takes it off when [use] is
  /// false. The cursor is named in `skin.xml` first when nothing names it.
  void assignCursor(String path, SkinCursorTarget target, {required bool use}) {
    var id = skinCursorId(project.files, path);
    if (id == null) {
      _name(path);
      id = skinCursorId(project.files, path);
    }
    if (id == null) return;
    setText(
      target.file,
      withSkinCursor(textOf(target.file), target.index, use ? id : null),
    );
  }

  // A modern skin names its cursors in its XML.
  void _name(String path) {
    if (project.kind != SkinKind.modern) return;
    final text = skinXmlWithCursor(project.files, path);
    if (text != null) setText(project.files.resolve("skin.xml")!, text);
  }

  /// Whether [path] is a cursor file.
  static bool isCursor(String path) {
    final lower = path.toLowerCase();
    return lower.endsWith(".cur") || lower.endsWith(".ani");
  }

  /// Goes from the bitmap shown to the code, or from the code to the bitmap:
  /// the last such file that is open, else the first of the project.
  void toggleGraphics() {
    final active = _active;
    bool picture(String p) => isImage(p) || isCursor(p);
    final wantPicture = active == null || !picture(active);
    // Between an element of the XML and its picture.
    final linked = _linked;
    if (linked != null) {
      final (image, id) = linked;
      if (wantPicture) {
        open(image);
        return;
      }
      if (active == image && showSource(image, id)) return;
    }
    bool wanted(String p) => wantPicture ? picture(p) : isText(p);
    final path =
        _open.reversed.where(wanted).firstOrNull ??
        project.files.paths.where(wanted).firstOrNull;
    if (path != null) open(path);
  }

  // The picture and the part of it last picked, on either side.
  (String, String)? _linked;

  /// The part of the picture [path] picked last, here or from the XML.
  String? linkedRegion(String path) => _linked?.$1 == path ? _linked!.$2 : null;

  /// Picks the part [id] of the picture [path].
  void pickRegion(String path, String id) {
    if (_linked == (path, id)) return;
    _linked = (path, id);
    notifyListeners();
  }

  /// Picks what the XML of [path] is about at [offset], for the picture
  /// beside it to show.
  void followCaret(String path, int offset) {
    final found = skinBitmapAt(project.files, path, textOf(path), offset);
    if (found != null) pickRegion(found.file, found.id);
  }

  /// The parts of the picture [path] that a modern skin's XML cuts from it.
  List<ClassicSprite> regionsOf(String path) {
    if (project.kind != SkinKind.modern) return const [];
    final document = bitmapFor(path);
    if (document == null) return const [];
    final byId = <String, ClassicSprite>{
      for (final b in skinBitmaps(project.files))
        if (b.file == path &&
            b.x >= 0 &&
            b.y >= 0 &&
            b.x < document.width &&
            b.y < document.height)
          b.id: ClassicSprite(
            b.id,
            path,
            b.x,
            b.y,
            (b.w ?? document.width).clamp(0, document.width - b.x),
            (b.h ?? document.height).clamp(0, document.height - b.y),
          ),
    };
    return byId.values.toList();
  }

  /// Goes to the XML element that cuts [id] from the picture [path]; false
  /// when none does.
  bool showSource(String path, String id) {
    final found = skinBitmaps(
      project.files,
    ).where((b) => b.file == path && b.id == id).lastOrNull;
    if (found == null) return false;
    _linked = (path, id);
    revealAt(found.xmlPath, found.line, found.column);
    return true;
  }

  bool _windowShown = false;

  /// Whether a classic bitmap is shown beside the window it builds.
  bool get windowShown => _windowShown;

  void toggleWindow() {
    _windowShown = !_windowShown;
    notifyListeners();
  }

  /// The bitmap of a classic skin called [sheet] (`cbuttons`), or null.
  String? sheetPath(String sheet) {
    for (final suffix in classicImageSuffixes) {
      final path = project.files.resolve("$sheet$suffix");
      if (path != null) return path;
    }
    return null;
  }

  /// The colors the skin's `pledit.txt` gives the playlist's list.
  PlEditConfig get listColors => parsePlEditConfig(
    project.files.readText(project.files.resolve("pledit.txt") ?? "") ?? "",
  );

  /// Whether [path] has changes that are not saved.
  bool isDirty(String path) => _dirty.contains(path);

  /// Whether anything has changes that are not saved.
  bool get hasUnsavedChanges =>
      _neverSaved || _dirty.isNotEmpty || _removed.isNotEmpty;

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

  /// What [check] found wrong with the project, errors first; empty before it
  /// has been asked.
  List<SkinIssue> get issues => _issues;

  /// Looks over the whole project for what would keep the exported skin from
  /// working, and lists it. Returns how many errors there are: a skin with
  /// any is not to be exported.
  int check() {
    _recheck?.cancel();
    _checked = true;
    _issues = project.validate();
    notifyListeners();
    return _issues.where((i) => i.severity == SkinIssueSeverity.error).length;
  }

  /// Whether [path] is text the studio edits.
  static bool isText(String path) {
    final lower = path.toLowerCase();
    return const [".m", ".mi", ".xml", ".txt", ".md"].any(lower.endsWith);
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
  /// The class the reference was last asked to show.
  GuideRequest? get referenceRequest => _referenceRequest;
  GuideRequest? _referenceRequest;

  /// Shows the class [className] of the language in the reference.
  void showReference(String className) {
    final klass = makiClasses[className.toLowerCase()];
    if (klass == null) return;
    // The classes are the reference's second section, after the guides.
    _referenceRequest = GuideRequest(klass.name, section: 1);
    openPanel(StudioPanel.reference);
  }

  EditorReveal? get reveal => _reveal;
  EditorReveal? _reveal;

  /// Opens [path] and asks the editor to put the caret at [line] and [column]
  /// (both from 1).
  void revealAt(String path, int line, int column) {
    open(path);
    _reveal = EditorReveal(path, line, column);
    notifyListeners();
  }

  /// Opens what [link] leads to: the file, or the line that declares an id.
  void follow(SkinXmlLink link) {
    final offset = link.offset;
    if (offset == null) return open(link.path);
    final at = _referenceAt(link.path, offset);
    revealAt(link.path, at.line, at.column);
  }

  // The tab that the next file looked at replaces.
  String? _previewTab;

  /// Whether the tab [path] is replaced by the next file [browse] shows.
  bool isPreviewTab(String path) => _previewTab == path;

  // The id of the tab of [path]: a panel's, or the file's own name.
  String? _tabFor(String path) =>
      StudioPanel.of(path) != null ? path : project.files.resolve(path);

  /// Opens [path] in a tab that stays, and shows it.
  void open(String path) {
    final kept = _tabFor(path);
    if (kept == null) return;
    if (!_open.contains(kept)) _open.add(kept);
    keep(kept);
    _show(kept);
    final text = textOf(kept);
    final ended = withSkinLineEnds(kept, text);
    if (ended != text) setText(kept, ended);
  }

  /// Opens [panel] in a tab and shows it.
  void openPanel(StudioPanel panel) => open(panel.tabId);

  /// Closes [panel]'s tab when it is on screen, and shows it otherwise.
  void togglePanel(StudioPanel panel) {
    final id = panel.tabId;
    final pair = splitPair;
    if (_active == id || pair?.$1 == id || pair?.$2 == id) return close(id);
    openPanel(panel);
  }

  /// Shows [path] to be looked at: in the tab already open for it, or else in
  /// the preview tab, which the next file looked at takes over. Asked for
  /// again while it is shown, the tab stays.
  void browse(String path) {
    final kept = _tabFor(path);
    if (kept == null) return;
    if (_open.contains(kept)) {
      if (_active == kept) keep(kept);
    } else {
      final last = _previewTab;
      final at = last == null ? -1 : _open.indexOf(last);
      if (at < 0) {
        _open.add(kept);
      } else {
        _open[at] = kept;
        _forget(last!);
      }
      _previewTab = kept;
    }
    _show(kept);
  }

  /// Keeps the tab [path], when it is the preview tab.
  void keep(String path) {
    if (_previewTab != path) return;
    _previewTab = null;
    notifyListeners();
  }

  void _show(String path) {
    _active = path;
    _picked = null;
    _scheduleAnalysis();
    notifyListeners();
  }

  /// Shows the open tab [path]; one already shown stays open for good.
  void activate(String path) {
    if (!_open.contains(path)) return;
    if (_active == path && _picked == null) return keep(path);
    _show(path);
  }

  /// Puts the tab [path] where the tab [onto] is.
  void move(String path, String onto) {
    // A tab dragged out of its pane back among the others.
    if (path == dockedPath) undock(path);
    final from = _open.indexOf(path);
    final to = _open.indexOf(onto);
    if (from < 0 || to < 0 || from == to) return;
    _open
      ..removeAt(from)
      ..insert(to, path);
    notifyListeners();
  }

  // Lets go of what hangs on the tab [path], which is gone.
  void _forget(String path) {
    _errorsByScript.remove(path);
    if (_picked == path) _picked = null;
    if (_pair?.$1 == path || _pair?.$2 == path) _pair = null;
  }

  /// Closes the tab [path]; the one beside it is shown.
  void close(String path) {
    final at = _open.indexOf(path);
    if (at < 0) return;
    _open.removeAt(at);
    if (_active == path) {
      _active = _open.isEmpty ? null : _open[at.clamp(0, _open.length - 1)];
    }
    if (_previewTab == path) _previewTab = null;
    _forget(path);
    if (_picked == _active) _picked = null;
    notifyListeners();
  }

  // The files with errors, as each analyzed script last found them.
  final Map<String, Set<String>> _errorsByScript = {};

  /// Whether [path] is known to have an error: from the compiler when its
  /// script was last analyzed, from the files its XML names, or from the last
  /// check of the project.
  bool hasError(String path) =>
      _errorsByScript.values.any((files) => files.contains(path)) ||
      missingFiles(path).any((m) => isRequiredFile(m.tag)) ||
      _issues.any(
        (i) => i.path == path && i.severity == SkinIssueSeverity.error,
      );

  /// Whether the skin cannot load without the file an element named [tag]
  /// names.
  static bool isRequiredFile(String tag) =>
      const {"include", "bitmap", "script", "cursor"}.contains(tag);

  /// The text of [path], or an empty text for a file that is not there.
  String textOf(String path) => project.files.readText(path) ?? "";

  /// Replaces the text of [path] with [text].
  void setText(String path, String text) {
    if (text == textOf(path)) return;
    project.files.writeText(path, text);
    keep(path);
    _languageStale = true;
    if (text == _saved[path]) {
      _dirty.remove(path);
    } else {
      _dirty.add(path);
    }
    _scheduleAnalysis();
    notifyListeners();
  }

  /// Whether [format] sets out the file at [path].
  static bool canFormat(String path) =>
      isScript(path) || path.toLowerCase().endsWith(".xml");

  /// Sets out the script or XML file [path] the way `formatMaki` or
  /// `formatXml` does.
  void format(String path) {
    if (!canFormat(path)) return;
    final text = textOf(path);
    setText(path, isScript(path) ? formatMaki(text) : formatXml(text));
  }

  /// How many lines the console keeps; the oldest go first.
  static const int consoleCapacity = 500;

  final List<ConsoleLine> _console = [];

  /// The console's lines, oldest first.
  List<ConsoleLine> get consoleLines => List.unmodifiable(_console);

  /// Adds a line to the console: compile results, the preview starting and
  /// stopping, and later what the debugger says. The console keeps at most
  /// [consoleCapacity] lines.
  void log(String text, [ConsoleSeverity severity = ConsoleSeverity.info]) {
    _console.add(ConsoleLine(text, severity, DateTime.now()));
    if (_console.length > consoleCapacity) {
      _console.removeRange(0, _console.length - consoleCapacity);
    }
    notifyListeners();
  }

  /// Empties the console.
  void clearConsole() {
    if (_console.isEmpty) return;
    _console.clear();
    notifyListeners();
  }

  bool _running = false;

  /// Whether scripts are running by themselves, without the skin put on.
  bool get running => _running;

  set running(bool value) {
    if (value == _running) return;
    _running = value;
    notifyListeners();
  }

  bool _previewing = false;

  /// Whether the skin is on in the player to be looked at.
  bool get previewing => _previewing;

  set previewing(bool value) {
    if (value == _previewing) return;
    _previewing = value;
    notifyListeners();
  }

  /// Compiles every script of the project and writes each `.maki` beside its
  /// source; the problems found are listed. Returns how many errors there
  /// are: 0 when the skin is ready to be put on.
  int compileAll() {
    final sources = _sources();
    final diagnostics = <MakiDiagnostic>[];
    var errors = 0;
    for (final path in project.scripts) {
      final result = analyzeMaki(sources, path, debugInfo: true);
      _keepLines(path, result);
      diagnostics.addAll(result.diagnostics);
      final binary = result.binary;
      if (binary == null) {
        errors += result.errors.length;
      } else {
        project.files.write(
          "${path.substring(0, path.length - 2)}.maki",
          binary,
        );
      }
    }
    _problems = _group(diagnostics);
    notifyListeners();
    return errors;
  }

  /// Compiles the open script and, when it has no error, writes the `.maki`
  /// beside it.
  CompileOutcome compileActive() {
    final path = _active;
    if (path == null || !path.toLowerCase().endsWith(".m")) {
      return const NotAScript();
    }
    final result = analyzeMaki(_sources(), path, debugInfo: true);
    _keepLines(path, result);
    _problems = _group(result.diagnostics);
    notifyListeners();
    final binary = result.binary;
    if (binary == null) return CompileFailed(result.errors.length);
    final target = "${path.substring(0, path.length - 2)}.maki";
    project.files.write(target, binary);
    notifyListeners();
    return Compiled(target);
  }

  void _keepLines(String source, MakiCompilation result) {
    final info = result.debugInfo;
    if (info != null) {
      debug.setInfo("${source.substring(0, source.length - 2)}.maki", info);
    }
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

  /// Whether [path] is XML of a modern skin, which is completed and checked.
  bool isSkinXml(String path) =>
      project.kind == SkinKind.modern && path.toLowerCase().endsWith(".xml");

  /// What completes at [offset] of [text], the XML of [path].
  SkinXmlSuggestions completeXml(String path, String text, int offset) =>
      completeSkinXml(project.files, path, text, offset);

  /// The `file` attributes of the XML [path] that name no file of the skin.
  List<SkinXmlMissingFile> missingFiles(String path) => isSkinXml(path)
      ? skinXmlMissingFiles(project.files, path, textOf(path))
      : const [];

  /// What the script [path] declares, in the order of its text.
  List<MakiSymbol> outlineOf(String path) =>
      languageFor(path)?.outline(path) ?? const [];

  /// What every script of the project declares.
  List<MakiSymbol> projectSymbols() {
    final sources = _sources();
    return [
      for (final path in project.files.paths)
        if (isScript(path)) ...MakiLanguageService(sources, path).outline(path),
    ];
  }

  List<SkinReference> _references = const [];
  bool _listingReferences = false;

  /// The uses found by [findReferences]; null while none were asked for.
  List<SkinReference>? get references =>
      _listingReferences ? _references : null;

  /// Lists every use of the name at [offset] of [path], in any script of the
  /// project that sees its declaration.
  void findReferences(String path, int offset) {
    final found = languageFor(path)?.definitionAt(path, offset);
    final out = <SkinReference>[];
    if (found != null) {
      final sources = _sources();
      final seen = <(String, int)>{};
      for (final script in project.files.paths.where(isScript)) {
        final service = MakiLanguageService(sources, script);
        if (!service.paths.contains(found.path)) continue;
        for (final use in service.referencesTo(found.path, found.offset)) {
          if (!seen.add((use.path, use.offset))) continue;
          out.add(
            SkinReference(
              use.path,
              use.line,
              use.column,
              textOf(use.path).split("\n")[use.line - 1].trim(),
            ),
          );
        }
      }
    }
    out.sort((a, b) {
      final by = a.path.compareTo(b.path);
      return by != 0 ? by : a.line.compareTo(b.line);
    });
    _references = out;
    _listingReferences = true;
    notifyListeners();
  }

  /// Puts the list of references away.
  void closeReferences() {
    if (!_listingReferences) return;
    _listingReferences = false;
    notifyListeners();
  }

  /// The text of [path] as it was saved; null for a file never saved.
  String? savedText(String path) => _saved[path];

  /// What the search across files looks for, and puts in its place.
  String searchQuery = "";
  String searchReplacement = "";
  bool searchMatchCase = false;

  /// Whether the search's words are a regular expression.
  bool searchRegex = false;

  /// Every place a text file of the skin says [query].
  List<SkinReference> search(
    String query, {
    bool matchCase = false,
    bool regex = false,
  }) => [
    if (query.isNotEmpty)
      for (final path in project.files.paths.where(isText))
        for (final match in findAll(
          textOf(path),
          query,
          matchCase: matchCase,
          regex: regex,
        ))
          _referenceAt(path, match.start),
  ];

  SkinReference _referenceAt(String path, int offset) {
    final text = textOf(path);
    final before = text.substring(0, offset).split("\n");
    final line = before.length;
    return SkinReference(
      path,
      line,
      before.last.length + 1,
      text.split("\n")[line - 1].trim(),
    );
  }

  /// Puts [by] wherever a text file of the skin says [query].
  void replaceInFiles(
    String query,
    String by,
    bool matchCase, {
    bool regex = false,
  }) {
    for (final path in project.files.paths.where(isText).toList()) {
      setText(
        path,
        replaceFound(
          textOf(path),
          query,
          by,
          matchCase: matchCase,
          regex: regex,
        ),
      );
    }
  }

  static final RegExp _idName = RegExp(r"""^[^\s"'<>&\\]+$""");

  static final RegExp _identifier = RegExp(r"^[A-Za-z_][A-Za-z_0-9]*$");

  // Every place that uses or declares the name at [offset], in any script.
  Set<MakiLocation> _usesOf(String path, int offset) {
    final found = languageFor(path)?.definitionAt(path, offset);
    if (found == null) return const {};
    final sources = _sources();
    final seen = <(String, int)>{};
    return {
      for (final script in project.files.paths.where(isScript))
        if (MakiLanguageService(sources, script) case final service
            when service.paths.contains(found.path))
          for (final use in service.referencesTo(found.path, found.offset))
            if (seen.add((use.path, use.offset))) use,
    };
  }

  /// The name at [offset] of [path] that can be renamed; null where there is
  /// none declared in the skin.
  String? renameable(String path, int offset) {
    for (final use in _usesOf(path, offset)) {
      if (use.path == path &&
          offset >= use.offset &&
          offset <= use.offset + use.length) {
        return textOf(path).substring(use.offset, use.offset + use.length);
      }
    }
    return skinIdAt(project.files, path, offset)?.name;
  }

  /// Calls what is named at [offset] of [path] [to] wherever it is used; false
  /// when that is no name.
  bool rename(String path, int offset, String to) {
    // A name a script declares, or else an id of the skin.
    final named = _usesOf(path, offset);
    final id = named.isEmpty ? skinIdAt(project.files, path, offset) : null;
    if (!(id == null ? _identifier : _idName).hasMatch(to)) return false;
    final byPath = <String, List<({int offset, int length})>>{};
    for (final use in named) {
      (byPath[use.path] ??= []).add((offset: use.offset, length: use.length));
    }
    for (final use
        in id == null
            ? const <SkinIdUse>[]
            : skinIdUses(
                project.files,
                id,
              )) {
      (byPath[use.path] ??= []).add((offset: use.offset, length: use.length));
    }
    for (final MapEntry(key: file, value: uses) in byPath.entries) {
      var text = textOf(file);
      for (final use in uses..sort((a, b) => b.offset.compareTo(a.offset))) {
        text = text.replaceRange(use.offset, use.offset + use.length, to);
      }
      setText(file, text);
    }
    return byPath.isNotEmpty;
  }

  /// Records that the project is saved: nothing is unsaved after this.
  void markSaved() {
    _neverSaved = false;
    _dirty.clear();
    _removed.clear();
    _savedPaths = project.files.paths.toSet();
    _savedLayers = Map.of(_layers);
    _savedMarks = Map.of(_marks);
    _keepArtSaved();
    _moved.clear();
    _disk
      ..clear()
      ..addAll({
        for (final path in project.files.paths) path: project.files.read(path)!,
      });
    for (final MapEntry(:key, :value) in _edited.entries) {
      _savedEdited[key] = (project.files.read(key)!, value.encode());
    }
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
    _errorsByScript[path] = {
      for (final MapEntry(:key, :value) in _problems.entries)
        if (value.any((d) => d.severity == MakiSeverity.error)) key,
    };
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
    _leaving?.complete(LeaveAnswer.cancel);
    _timer?.cancel();
    _recheck?.cancel();
    debug.dispose();
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
