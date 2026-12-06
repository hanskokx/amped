/// The studio page: a preset's code beside the preset running.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';

import 'package:amped_preset/amped_preset.dart';
import 'package:universal_web/web.dart' as web;

import '../classes.dart';
import '../components/studio_icon.dart';
import 'audio.dart';
import 'dom.dart';
import 'dropdown_menu.dart';
import 'editor.dart';
import 'preview.dart';
import 'storage.dart';
import 'toasts.dart';

/// A preset that comes with Amped, as the page holds it.
typedef _Bundled = ({String file, String name, String source});

/// How long after the last key to look at the code.
const Duration _checkAfter = Duration(milliseconds: 300);

/// How long typing must rest before a new error is shown: longer on the line
/// being typed, which is likely half done.
const Duration _errorAfter = Duration(milliseconds: 900);
const Duration _errorAfterHere = Duration(milliseconds: 1800);

void runStudio() {
  // Jaspr's dev server re-creates the page's head when it hot restarts, which
  // loads this script a second time over a page the first run already
  // brought to life.
  final root = web.document.documentElement!;
  if (root.hasAttribute(_startedAttribute)) return;
  root.setAttribute(_startedAttribute, '');
  _Studio().start();
}

const String _startedAttribute = 'data-studio-started';

const String _wrapKey = 'amped-studio-wrap';

/// Whether the user last chose to wrap long lines.
bool get _wrapStored {
  try {
    return web.window.localStorage.getItem(_wrapKey) == 'true';
  } on Object {
    return false;
  }
}

class _Studio {
  late final List<_Bundled> _bundled = [
    for (final preset in jsonDecode(byId('studio-presets').textContent!) as List<Object?>)
      if (preset case {'file': final String file, 'name': final String name, 'source': final String source})
        (file: file, name: name, source: source),
  ];

  late final StudioEditor _editor = StudioEditor(
    box: byId('studio-code-box'),
    input: byId('studio-code'),
    colored: byId('studio-colored'),
    numbers: byId('studio-numbers'),
  );

  late final StudioPreview _preview = StudioPreview(byId('studio-canvas'));
  late final Toasts _toasts = Toasts(byId('studio-toasts'));
  final StudioAudio _audio = StudioAudio();

  late Draft _draft;

  /// The latest preset that loaded, and its text.
  Preset? _preset;
  String? _running;

  /// Why the text in the editor doesn't load, once that is shown.
  PresetError? _error;

  /// Why the preview stopped, other than the code's errors.
  String? _stopped;

  Timer? _checkTimer, _errorTimer, _loadTimer;

  /// The preview's own time, in seconds, and when the title's song began.
  double _time = 0;
  double _songStart = 0;
  bool _paused = false;

  /// Whether to draw one frame though paused.
  bool _once = false;
  double? _lastTick;
  double _sinceFrame = 1;
  int _frames = 0;
  double _framesSince = 0;
  int _rate = 0;

  /// Whether the draft in the browser is another tab's, which this one must
  /// not write over.
  bool _elsewhere = false;
  bool _stored = true;

  void start() {
    final restored = readDraft();
    final first = _bundled.first;
    _draft = restored ?? Draft(source: first.source, saved: first.source, label: first.name, bundled: first.file);
    _cached = _draft.encode();
    _editor.text = _draft.source;
    byId<web.HTMLInputElement>('studio-sample').value = _draft.sampleTitle;
    _wireDocument();
    _wireName();
    _wireEditor();
    _wirePreview();
    _wireSound();
    _wireReference();
    _showDocument();
    _showSaveState();
    if (restored != null && restored.unsaved) {
      _toast(ToastKind.info, 'Draft restored', 'Your work from last time is back.');
    }
    // Those who ask for less motion start it themselves.
    if (web.window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
      _setPaused(true);
      _once = true;
    }
    _check(showNow: true);
    _tickSoon();
  }

  // The document: loading and saving.

  void _wireDocument() {
    _wirePresets();
    final chooser = byId<web.HTMLInputElement>('studio-file');
    listen(byId('studio-open'), 'click', (_) => chooser.click());
    listen(chooser, 'change', (_) {
      final file = chooser.files?.item(0);
      // So that choosing the same file again counts.
      chooser.value = '';
      if (file != null) unawaited(_openFile(file));
    });
    listen(byId('studio-download'), 'click', (_) => _download());
    listen(web.window, 'keydown', (event) {
      final key = event as web.KeyboardEvent;
      if ((key.ctrlKey || key.metaKey) && !key.altKey && key.code == 'KeyS') {
        key.preventDefault();
        _saveInBrowser();
      } else if (key.shiftKey && key.altKey && key.code == 'KeyF') {
        key.preventDefault();
        _format();
      }
    });

    // Dragging in and out of the page's parts sends an enter and a leave for
    // each, so what is entered is counted: the target stays until the file has
    // left them all.
    var entered = 0;
    void showTarget(bool on) {
      if (!on) entered = 0;
      web.document.body!.classList.toggle(StudioClasses.dropping, on);
    }

    listen(web.window, 'dragenter', (event) {
      if (!_hasFiles(event as web.DragEvent)) return;
      entered++;
      showTarget(true);
    });
    listen(web.window, 'dragover', (event) {
      final drag = event as web.DragEvent;
      if (!_hasFiles(drag)) return;
      drag.preventDefault();
      drag.dataTransfer!.dropEffect = 'copy';
    });
    listen(web.window, 'dragleave', (event) {
      if (!_hasFiles(event as web.DragEvent)) return;
      if (--entered <= 0) showTarget(false);
    });
    listen(web.window, 'drop', (event) {
      final drag = event as web.DragEvent;
      if (!_hasFiles(drag)) return;
      drag.preventDefault();
      showTarget(false);
      final file = drag.dataTransfer!.files.item(0);
      if (file == null) return;
      if (Preset.extensionOf(file.name) != null) {
        unawaited(_openFile(file));
      } else if (file.type.startsWith('audio/') || _audioName.hasMatch(file.name.toLowerCase())) {
        unawaited(_openAudio(file));
      } else {
        _toast(
          ToastKind.error,
          'Can’t open that file',
          '${file.name} is neither a preset (.ampvis, .avz, .aviz) nor an audio file.',
        );
      }
    });

    listen(byId('studio-save'), 'click', (_) => _saveInBrowser());
    listen(web.window, 'beforeunload', (event) {
      // Only when leaving would lose something.
      if (_dirty || (_draft.unsaved && (!_stored || _elsewhere))) event.preventDefault();
    });
    listen(web.window, 'storage', (event) {
      final change = event as web.StorageEvent;
      if (change.key != draftKey || change.newValue == _draft.encode()) return;
      _elsewhere = true;
      byId<web.HTMLElement>('studio-elsewhere').hidden = false.toJS;
    });
    listen(byId('studio-keep-mine'), 'click', (_) {
      _elsewhere = false;
      byId<web.HTMLElement>('studio-elsewhere').hidden = true.toJS;
      _commit();
    });
    listen(byId('studio-take-theirs'), 'click', (_) => web.window.location.reload());
  }

  static final RegExp _audioName = RegExp(r'\.(mp3|flac|ogg|oga|opus|wav|m4a|aac|webm)$');

  static bool _hasFiles(web.DragEvent event) =>
      event.dataTransfer?.types.toDart.any((type) => type.toDart == 'Files') ?? false;

  Future<void> _openFile(web.File file) async {
    if (Preset.extensionOf(file.name) == null) {
      _toast(
        ToastKind.error,
        'Can’t open that file',
        '${file.name} isn’t a preset file. They end in .ampvis, .avz or .aviz.',
      );
      return;
    }
    if (file.size > Preset.maxBytes) {
      _toast(ToastKind.error, 'That file is too big', '${file.name} is over 64 KiB, the most a preset can be.');
      return;
    }
    final String source;
    try {
      final bytes = (await file.arrayBuffer().toDart).toDart.asUint8List();
      // The editor's own line ends.
      source = utf8.decode(bytes).replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    } on Object {
      _toast(ToastKind.error, 'Can’t read that file', '${file.name} couldn’t be read as UTF-8 text.');
      return;
    }
    // A preset with mistakes opens too: here they can be put right.
    await _replace(Draft(source: source, saved: source, label: file.name, file: file.name));
  }

  /// Puts [next] in the editor, asking first when that would drop work that
  /// isn't saved anywhere but here.
  Future<void> _replace(Draft next) async {
    if (_draft.unsaved) {
      final dialog = byId<web.HTMLDialogElement>('studio-replace');
      // One question at a time: a file dropped meanwhile is left alone.
      if (dialog.open) return;
      byId('studio-replace-name').textContent = _draft.label;
      byId('studio-replace-next').textContent = next.label;
      final answer = Completer<String>();
      dialog.returnValue = '';
      dialog.addEventListener(
        'close',
        ((web.Event _) => answer.complete(dialog.returnValue)).toJS,
        web.AddEventListenerOptions(once: true),
      );
      dialog.showModal();
      switch (await answer.future) {
        case 'download':
          _download();
        case 'discard':
          break;
        default:
          return;
      }
    }
    next.sampleTitle = _draft.sampleTitle;
    _draft = next;
    _editor.text = next.source;
    _checkTimer?.cancel();
    _errorTimer?.cancel();
    // A new preset is a new song: its title shows.
    _running = null;
    _preview.forgetSpeed();
    _restart();
    _showDocument();
    _check(showNow: true);
    _clearHistory();
    // What is opened takes the place of what the browser had kept.
    _commit();
  }

  /// What the file is called, without its extension: the name it was given,
  /// or else the preset's own.
  String get _stem {
    var name = _draft.file;
    if (name == null) {
      final preset = RegExp(r'^name\s*:(.*)$', multiLine: true).firstMatch(_editor.text)?[1]?.trim();
      final slug = (preset ?? 'preset')
          .toLowerCase()
          .replaceAll(RegExp('[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      name = slug.isEmpty ? 'preset' : slug;
    }
    final extension = Preset.extensionOf(name);
    return extension == null ? name : name.substring(0, name.length - extension.length - 1);
  }

  void _download() {
    final source = _editor.text;
    final name = _stem;
    final blob = web.Blob([source.toJS].toJS, web.BlobPropertyBag(type: 'text/plain;charset=utf-8'));
    final url = web.URL.createObjectURL(blob);
    final link = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = url
      ..download = '$name.${Preset.extension}';
    link.click();
    Timer(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
    _draft.saved = source;
    _showDocument();
    _commit();
  }

  /// The menu of built-in presets under its button.
  void _wirePresets() {
    final opener = byId<web.HTMLButtonElement>('studio-library');
    final menu = byId<web.HTMLElement>('studio-presets-menu');
    late final DropdownMenu dropdown;
    dropdown = DropdownMenu(
      opener,
      menu,
      onOpen: () {
        // Its right end is the button's, which stands at the right of the bar.
        final bar = menu.parentElement!.getBoundingClientRect();
        final cell = opener.parentElement!.getBoundingClientRect();
        menu.style.right = '${bar.right - cell.right}px';
        // The menu is as wide as the button, which opens as it grows: first as
        // wide as it will be, then as it is.
        void join(num width) {
          menu.style.minWidth = '${width}px';
          menu.style.setProperty('--studio-attach', '${width - 2}px');
        }

        final label = opener.querySelector('span');
        join(18 + 18 + 2 + 8 + (label?.scrollWidth ?? 0));
        // Then as it grows, until it has grown.
        var ticks = 0;
        Timer.periodic(const Duration(milliseconds: 16), (timer) {
          join(opener.getBoundingClientRect().width);
          if (++ticks > 40 || !dropdown.isOpen) timer.cancel();
        });
      },
    );
    for (final item in dropdown.items) {
      listen(item, 'click', (_) async {
        final file = item.getAttribute('data-file');
        dropdown.close(refocus: true);
        final preset = _bundled.where((p) => p.file == file).firstOrNull;
        if (preset != null) {
          await _replace(
            Draft(source: preset.source, saved: preset.source, label: preset.name, bundled: preset.file),
          );
        }
      });
    }
  }

  /// Renaming the file: the name turns into a field on a tap.
  void _wireName() {
    final rename = byId<web.HTMLButtonElement>('studio-rename');
    final field = byId<web.HTMLInputElement>('studio-name-input');
    var editing = false;
    void fit() => field.style.width = '${max(4, field.value.length + 1)}ch';
    void finish(bool keep) {
      if (!editing) return;
      editing = false;
      field.hidden = true.toJS;
      rename.hidden = false.toJS;
      if (keep) _rename(field.value);
      rename.focus();
    }

    listen(rename, 'click', (_) {
      editing = true;
      field.value = _stem;
      fit();
      rename.hidden = true.toJS;
      field.hidden = false.toJS;
      field.focus();
      field.select();
    });
    listen(field, 'input', (_) => fit());
    listen(field, 'blur', (_) {
      if (!editing) return;
      editing = false;
      field.hidden = true.toJS;
      rename.hidden = false.toJS;
      _rename(field.value);
    });
    listen(field, 'keydown', (event) {
      final key = (event as web.KeyboardEvent).key;
      if (key == 'Enter') {
        event.preventDefault();
        finish(true);
      } else if (key == 'Escape') {
        event.preventDefault();
        finish(false);
      }
    });
  }

  /// Names the file [typed], without an extension of the kind it already has.
  void _rename(String typed) {
    var name = typed.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '').trim();
    final extension = Preset.extensionOf(name);
    if (extension != null) name = name.substring(0, name.length - extension.length - 1).trim();
    if (name.isEmpty || name == _stem) return;
    _draft.file = name;
    _draft.label = '$name.${Preset.extension}';
    _showDocument();
    _commit();
  }

  /// Marks, in the menu of built-in presets, the one this began as: checked
  /// while it is as it came, and dashed once it has been changed.
  void _showBundled() {
    final menu = byId<web.HTMLElement>('studio-presets-menu');
    final all = menu.querySelectorAll('button');
    for (var i = 0; i < all.length; i++) {
      final item = all.item(i)! as web.HTMLElement;
      final file = item.getAttribute('data-file');
      final bundled = file == _draft.bundled ? _bundled.where((p) => p.file == file).firstOrNull : null;
      item.setAttribute(
        'aria-checked',
        bundled == null ? 'false' : (bundled.source == _draft.source ? 'true' : 'mixed'),
      );
    }
  }

  void _showDocument() {
    _showBundled();
    byId('studio-name').textContent = _stem;
    byId('studio-suffix').textContent = '.${Preset.extension}';
    byId<web.HTMLElement>('studio-unsaved').hidden = (!_draft.unsaved).toJS;
  }

  /// What the browser holds, as it was written, to tell whether there is
  /// anything new to save.
  late String _cached;

  bool get _dirty => _draft.encode() != _cached;

  /// Whether the Save button has anything to save.
  void _showSaveState() {
    final button = byId<web.HTMLButtonElement>('studio-save');
    final dirty = _dirty;
    button.disabled = !dirty;
    button.setAttribute('aria-pressed', '$dirty');
  }

  void _saveInBrowser() {
    if (!_dirty) return;
    _commit();
    if (_stored) {
      _toast(ToastKind.success, 'Saved', 'Saved in this browser.');
    } else {
      _toast(ToastKind.error, 'Not saved', 'This browser wouldn’t keep it.');
    }
  }

  /// Writes the work to the browser.
  void _commit() {
    if (_elsewhere) return;
    final stored = writeDraft(_draft);
    if (stored) _cached = _draft.encode();
    _showSaveState();
    if (stored == _stored) return;
    _stored = stored;
    byId<web.HTMLElement>('studio-no-storage').hidden = stored.toJS;
  }

  /// Says something that happened, where screen readers hear it too.
  void _toast(ToastKind kind, String title, String message) => _toasts.show(kind, title, message);

  // The editor: checking the code as it is typed.

  void _wireEditor() {
    _wireHistory();
    final wrap = byId<web.HTMLInputElement>('studio-wrap');
    wrap.checked = _wrapStored;
    _editor.wrap = wrap.checked;
    listen(wrap, 'change', (_) {
      _editor.wrap = wrap.checked;
      try {
        web.window.localStorage.setItem(_wrapKey, '${wrap.checked}');
      } on Object {
        // A browser that keeps nothing forgets this too.
      }
    });
    _editor.onInput = () {
      _draft.source = _editor.text;
      _showDocument();
      _showSaveState();
      _errorTimer?.cancel();
      _checkTimer?.cancel();
      _checkTimer = Timer(_checkAfter, _check);
    };
    listen(byId('studio-format'), 'click', (_) => _format());
    listen(byId('studio-code'), 'blur', (_) {
      // Done typing for now: whatever is wrong can be said.
      if (_errorTimer?.isActive == true) _check(showNow: true);
    });
    listen(byId('studio-go'), 'click', (_) {
      if (_error case final error?) _editor.goTo(error.line, error.column);
    });
  }

  void _format() {
    final String formatted;
    try {
      formatted = formatPreset(_editor.text);
    } on PresetError catch (error) {
      _showError(error);
      _toast(ToastKind.warning, 'Can’t format yet', 'Only code without errors can be formatted.');
      return;
    }
    if (formatted == _editor.text) {
      _toast(ToastKind.info, 'Already formatted', 'Nothing to change.');
      return;
    }
    _editor.replaceAll(formatted);
    _toast(ToastKind.success, 'Formatted', 'Undo brings back how it was.');
  }

  /// Undo and redo for the text, which the browser keeps as it is typed,
  /// pasted, formatted and so on. It can only say what it has while the text
  /// box is where the keys go, so the buttons are updated as it changes and
  /// are left be when focus moves to them.
  void _wireHistory() {
    final undo = byId<web.HTMLButtonElement>('studio-undo');
    final redo = byId<web.HTMLButtonElement>('studio-redo');
    // Not among the typed interfaces, so asked for by name.
    bool can(String command) =>
        (web.document as JSObject).callMethod<JSBoolean>('queryCommandEnabled'.toJS, command.toJS).toDart;
    void show() {
      undo.disabled = !can('undo');
      redo.disabled = !can('redo');
    }

    _clearHistory = () {
      undo.disabled = true;
      redo.disabled = true;
    };
    void run(String command) {
      _editor.input.focus();
      web.document.execCommand(command);
      show();
    }

    listen(undo, 'click', (_) => run('undo'));
    listen(redo, 'click', (_) => run('redo'));
    for (final type in const ['input', 'focus', 'keyup']) {
      listen(_editor.input, type, (_) => Timer.run(show));
    }
  }

  /// Forgets what undo and redo may do: a new document has no history.
  void Function() _clearHistory = () {};

  void _check({bool showNow = false}) {
    _checkTimer?.cancel();
    _errorTimer?.cancel();
    final source = _editor.text;
    final Preset preset;
    try {
      preset = Preset.parse(source);
    } on PresetError catch (error) {
      if (showNow) {
        _showError(error);
        return;
      }
      final wait = error.line == _editor.caretLine ? _errorAfterHere : _errorAfter;
      _status(_error == null ? '' : null);
      _errorTimer = Timer(wait - _checkAfter, () => _showError(error));
      return;
    }
    _clearError();
    final before = _running;
    // Comments and spacing leave the running preset be.
    final changed = before == null || presetSignature(before) != presetSignature(source);
    _preset = preset;
    _running = source;
    // Said only when the preset nears the most a frame may do.
    if (preset.operations > Preset.maxOperations * 0.8) {
      _status(
        'This preset is close to the limit: ${_grouped(preset.operations)} of '
        '${_grouped(Preset.maxOperations)} operations a frame.',
        warning: true,
      );
    } else {
      _status('');
    }
    if (changed || _stopped != null) {
      _showSettings();
      _load();
    }
  }

  static String _grouped(int number) => '$number'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

  void _status(String? words, {bool warning = false, bool bad = false}) {
    if (words == null) return;
    final status = byId('studio-status');
    status.textContent = words;
    status.classList
      ..toggle(StudioClasses.warning, warning)
      ..toggle(StudioClasses.failed, bad);
  }

  void _showError(PresetError error) {
    final source = _editor.text;
    final before = _error;
    _error = error;
    _stopped = null;
    _editor.showError((error.line, error.column));
    _status('Line ${error.line}: this preset doesn’t load.', bad: true);
    // Announced once, not again for the same one.
    if (before?.toString() == error.toString()) return;
    final lines = source.split('\n');
    final index = (error.line - 1).clamp(0, lines.length - 1);
    var column = error.column - 1;
    if (column <= 0) {
      column = lines[index].length - lines[index].trimLeft().length;
    }
    final width = '${min(lines.length, index + 2)}'.length;
    final excerpt = StringBuffer();
    for (var i = max(0, index - 1); i <= min(lines.length - 1, index + 1); i++) {
      excerpt.writeln('${'${i + 1}'.padLeft(width)} | ${lines[i]}');
      if (i == index) {
        excerpt.writeln('${' ' * width} | ${' ' * min(column, lines[i].length)}^');
      }
    }
    _showPanel(
      heading: 'This preset doesn’t load',
      where: 'Line ${error.line}, column ${error.column}',
      message: error.message,
      excerpt: excerpt.toString().trimRight(),
      help: presetErrorHelp(error, source),
      after: _preset == null ? null : 'The preview comes back when the code loads again.',
    );
    byId<web.HTMLElement>('studio-go').hidden = false.toJS;
    byId<web.HTMLElement>('studio-retry').hidden = true.toJS;
  }

  void _showPanel({
    required String heading,
    required String message,
    String? where,
    String? excerpt,
    String? help,
    String? after,
  }) {
    void put(String id, String? text) {
      final element = byId<web.HTMLElement>(id);
      element.textContent = text ?? '';
      element.hidden = (text == null).toJS;
    }

    put('studio-error-heading', heading);
    put('studio-error-where', where);
    put('studio-error-message', message);
    put('studio-error-excerpt', excerpt);
    put('studio-error-help', help);
    put('studio-error-after', after);
    byId<web.HTMLElement>('studio-error').hidden = false.toJS;
    byId('studio-stage').classList.add(StudioClasses.stopped);
  }

  void _clearError() {
    if (_error == null) return;
    _error = null;
    _editor.showError(null);
    if (_stopped == null) _hidePanel();
  }

  void _hidePanel() {
    byId<web.HTMLElement>('studio-error').hidden = true.toJS;
    byId('studio-stage').classList.remove(StudioClasses.stopped);
  }

  // The preview and its settings.

  /// The values to run the preset with: those the user changed.
  String _config() => jsonEncode({
    for (final MapEntry(:key, :value) in _draft.values.entries)
      key: key == PresetVisPlugin.titleKey ? value != 0 : value,
  });

  /// Starts the latest preset that loads, anew.
  void _load() {
    final source = _running;
    if (source == null) return;
    _loadTimer?.cancel();
    _stopped = null;
    if (_error == null) _hidePanel();
    _preview.load(source, _config());
  }

  /// From the start: time, the picture and the title's song.
  void _restart() {
    _time = 0;
    _songStart = 0;
    if (_paused) _once = true;
  }

  void _setPaused(bool value) {
    _paused = value;
    _audio.setPaused(value);
    final toggle = byId('studio-pause-button');
    toggle.setAttribute('aria-pressed', '$value');
    setLabel(toggle, value ? 'Play' : 'Pause');
    if (value) byId('studio-stats').textContent = 'Paused';
  }

  /// Whether the studio is changing between its layouts.
  bool _morphing = false;

  /// Runs [change] so that what it moves is animated, where the browser can
  /// (view transitions), and waits for that to end.
  Future<void> _morph(void Function() change) async {
    final document = web.document as JSObject;
    final reduced = web.window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (reduced || !document.has('startViewTransition')) {
      change();
      return;
    }
    final transition = document.callMethod<JSObject>('startViewTransition'.toJS, change.toJS);
    try {
      await (transition.getProperty('finished'.toJS) as JSPromise).toDart;
    } on Object {
      // A transition that is skipped has still made its change.
    }
  }

  /// The expanded layout. Going in, the panels travel to the side with the
  /// rest and the drawer then slides shut; going out, the drawer slides open
  /// first, so that the panels can be followed back to where they belong.
  void _wireExpand() {
    final root = web.document.documentElement!;
    final drawer = byId<web.HTMLElement>('studio-panels');
    final tab = byId('studio-panels-tab');
    final expand = byId('studio-expand');

    void showDrawer(bool open) {
      drawer.classList.toggle(StudioClasses.open, open);
      tab.setAttribute('aria-expanded', '$open');
      tab.setAttribute('aria-label', open ? 'Hide the sound and settings' : 'Show the sound and settings');
    }

    void showExpanded(bool on) {
      root.classList.toggle(StudioClasses.expanded, on);
      setLabel(expand, on ? 'Collapse' : 'Expand');
      expand.setAttribute('aria-pressed', '$on');
    }

    listen(tab, 'click', (_) => showDrawer(!drawer.classList.contains(StudioClasses.open)));
    listen(expand, 'click', (_) async {
      if (_morphing) return;
      _morphing = true;
      try {
        if (!root.classList.contains(StudioClasses.expanded)) {
          await _morph(() {
            showExpanded(true);
            showDrawer(true);
          });
          await Future<void>.delayed(const Duration(milliseconds: 350));
          showDrawer(false);
        } else {
          if (!drawer.classList.contains(StudioClasses.open)) {
            showDrawer(true);
            await Future<void>.delayed(const Duration(milliseconds: 300));
          }
          await _morph(() {
            showExpanded(false);
            showDrawer(false);
          });
        }
      } finally {
        _morphing = false;
      }
    });
  }

  /// The grip between the editor and the preview, dragged or moved with the
  /// arrow keys to give one more room and the other less.
  void _wireSplitter() {
    final grid = byId<web.HTMLElement>('studio-grid');
    final grip = byId<web.HTMLElement>('studio-splitter');
    var share = 0.55;
    void place(double value) {
      share = value < 0.25 ? 0.25 : (value > 0.75 ? 0.75 : value);
      grid.style.setProperty('--editor-fr', '${share}fr');
      grid.style.setProperty('--preview-fr', '${1 - share}fr');
      grip.setAttribute('aria-valuenow', '${(share * 100).round()}');
    }

    place(share);
    var dragging = false;
    listen(grip, 'pointerdown', (event) {
      dragging = true;
      grip.setPointerCapture((event as web.PointerEvent).pointerId);
      event.preventDefault();
    });
    listen(grip, 'pointermove', (event) {
      if (!dragging) return;
      final box = grid.getBoundingClientRect();
      // Read as a number of any kind: a pointer's position can be fractional.
      final x = ((event as JSObject).getProperty('clientX'.toJS) as JSNumber).toDartDouble;
      place((x - box.left) / box.width);
    });
    void stop(web.Event _) => dragging = false;
    listen(grip, 'pointerup', stop);
    listen(grip, 'pointercancel', stop);
    listen(grip, 'keydown', (event) {
      final key = (event as web.KeyboardEvent).key;
      if (key == 'ArrowLeft') place(share - 0.03);
      if (key == 'ArrowRight') place(share + 0.03);
    });
  }

  /// The handle under the preview, which makes its screen taller or shorter.
  void _wireStageHandle() {
    final stage = byId<web.HTMLElement>('studio-stage');
    final grip = byId<web.HTMLElement>('studio-stage-handle');
    void place(double height) {
      final tall = max(140.0, min(height, web.window.innerHeight * 1.2));
      stage.classList.add(StudioClasses.resized);
      stage.style.setProperty('--studio-stage-height', '${tall.round()}px');
      grip.setAttribute('aria-valuenow', '${tall.round()}');
    }

    var dragging = false;
    var startY = 0.0;
    var startHeight = 0.0;
    double y(web.Event event) => ((event as JSObject).getProperty('clientY'.toJS) as JSNumber).toDartDouble;
    listen(grip, 'pointerdown', (event) {
      dragging = true;
      startY = y(event);
      startHeight = stage.getBoundingClientRect().height;
      grip.setPointerCapture((event as web.PointerEvent).pointerId);
      event.preventDefault();
    });
    listen(grip, 'pointermove', (event) {
      if (dragging) place(startHeight + y(event) - startY);
    });
    void stop(web.Event _) => dragging = false;
    listen(grip, 'pointerup', stop);
    listen(grip, 'pointercancel', stop);
    // Twice, to go back to the picture's own proportions.
    listen(grip, 'dblclick', (_) {
      stage.classList.remove(StudioClasses.resized);
      stage.style.removeProperty('--studio-stage-height');
    });
    listen(grip, 'keydown', (event) {
      final key = (event as web.KeyboardEvent).key;
      final now = stage.getBoundingClientRect().height;
      if (key == 'ArrowUp') place(now - 24);
      if (key == 'ArrowDown') place(now + 24);
    });
  }

  void _wirePreview() {
    _preview
      ..onLoaded = () {
        if (_paused) _once = true;
      }
      ..onPicture = (width, height, milliseconds, overBudget) {
        _frames++;
        byId<web.HTMLElement>('studio-budget').hidden = (!overBudget).toJS;
        if (!_paused) {
          byId('studio-stats').textContent =
              '$width × $height · ${_rate > 0 ? '$_rate fps · ' : ''}'
              '${milliseconds.toStringAsFixed(milliseconds < 10 ? 1 : 0)} ms a frame';
        }
      }
      ..onFailed = (reason, {required slow}) {
        _stopped = reason;
        if (_error != null) return;
        _showPanel(
          heading: 'The preview stopped',
          message: reason,
          help: slow
              ? 'Your code is safe. Make the preset do less: fewer points:, a smaller grid:, or less in each repeat.'
              : 'Your code is safe. Restart the preview, or change the code.',
        );
        byId<web.HTMLElement>('studio-go').hidden = true.toJS;
        byId<web.HTMLElement>('studio-retry').hidden = false.toJS;
      };
    listen(byId('studio-retry'), 'click', (_) {
      _restart();
      _load();
    });
    listen(byId('studio-restart'), 'click', (_) {
      _restart();
      _load();
    });
    listen(byId('studio-pause-button'), 'click', (_) => _setPaused(!_paused));

    final stage = byId<web.HTMLElement>('studio-stage');
    final full = byId('studio-fullscreen');
    void showFull() {
      final on = web.document.fullscreenElement == stage || stage.classList.contains(StudioClasses.maximized);
      setLabel(full, on ? 'Exit fullscreen' : 'Fullscreen');
      full.setAttribute('aria-pressed', '$on');
      byId<web.HTMLElement>('studio-exit').hidden = (!on).toJS;
    }

    Future<void> toggleFull() async {
      if (web.document.fullscreenElement != null) {
        await web.document.exitFullscreen().toDart;
      } else if (!stage.classList.contains(StudioClasses.maximized)) {
        try {
          await stage.requestFullscreen().toDart;
        } on Object {
          // iPhones have no fullscreen for a part of a page.
          stage.classList.add(StudioClasses.maximized);
        }
      } else {
        stage.classList.remove(StudioClasses.maximized);
      }
      showFull();
    }

    listen(full, 'click', (_) => unawaited(toggleFull()));
    listen(byId('studio-exit'), 'click', (_) => unawaited(toggleFull()));
    listen(web.document, 'fullscreenchange', (_) => showFull());
    listen(web.window, 'keydown', (event) {
      if ((event as web.KeyboardEvent).key == 'Escape' && stage.classList.contains(StudioClasses.maximized)) {
        stage.classList.remove(StudioClasses.maximized);
        showFull();
      }
    });
    _wireExpand();
    _wireSplitter();
    _wireStageHandle();
    final quality = byId<web.HTMLInputElement>('studio-full-size');
    listen(quality, 'change', (_) {
      _preview.fullSize = quality.checked;
      if (_paused) _once = true;
    });

    web.ResizeObserver(
      ((JSArray<web.ResizeObserverEntry> _, web.ResizeObserver _) => _preview.paint()).toJS,
    ).observe(stage);

    final sample = byId<web.HTMLInputElement>('studio-sample');
    listen(sample, 'input', (_) {
      _draft.sampleTitle = sample.value;
      _showSaveState();
      _songStart = _time;
    });
    listen(byId('studio-replay'), 'click', (_) {
      _songStart = _time;
      if (_paused) _setPaused(false);
    });
    final title = byId<web.HTMLInputElement>('studio-title-switch');
    listen(title, 'change', (_) {
      _songStart = _time;
      _set(PresetVisPlugin.titleKey, title.checked ? 1 : 0);
    });
    listen(byId('studio-defaults'), 'click', (_) {
      _draft.values.clear();
      _showSaveState();
      _showSettings();
      _load();
    });
  }

  /// Takes in a setting the user changed, which starts the preset anew, as
  /// in the app.
  void _set(String id, int value) {
    _draft.values[id] = value;
    _showReset();
    _showSaveState();
    // A slider being dragged settles before the restart.
    _loadTimer?.cancel();
    _loadTimer = Timer(const Duration(milliseconds: 60), () {
      _load();
      if (_paused) _once = true;
    });
  }

  /// Lets the reset button be pressed when a setting differs from the
  /// preset's own.
  void _showReset() {
    final preset = _preset;
    if (preset == null) return;
    final defaults = {
      PresetVisPlugin.titleKey: preset.showTitle ? 1 : 0,
      for (final control in preset.controls) control.id: control.initial,
    };
    final changed = _draft.values.entries.any((set) => set.value != defaults[set.key]);
    (byId('studio-defaults') as web.HTMLButtonElement).disabled = !changed;
  }

  /// What the controls on the page were built from.
  String? _shownControls;

  void _showSettings() {
    final preset = _preset;
    if (preset == null) return;
    _showReset();
    byId<web.HTMLInputElement>('studio-title-switch').checked =
        (_draft.values[PresetVisPlugin.titleKey] ?? (preset.showTitle ? 1 : 0)) != 0;

    int value(PresetControl control) {
      final set = _draft.values[control.id];
      return set != null && control.accepts(set) ? set : control.initial;
    }

    final shape = jsonEncode([
      for (final c in preset.controls) [c.kind.name, c.id, c.label, c.min, c.max, c.initial, c.options, value(c)],
    ]);
    // Rebuilding would take the focus from a control in use.
    if (shape == _shownControls) return;
    _shownControls = shape;

    final list = byId('studio-controls');
    list.textContent = '';
    if (preset.controls.isEmpty) {
      list.append(element('p', classes: StudioClasses.hint, text: 'This preset has no settings of its own.'));
    }
    for (final control in preset.controls) {
      final row = element('div', classes: StudioClasses.control);
      final label = element('label', text: control.label) as web.HTMLLabelElement
        ..htmlFor = 'studio-control-${control.id}';
      final current = value(control);
      switch (control.kind) {
        case PresetControlKind.slider:
          final input = web.document.createElement('input') as web.HTMLInputElement
            ..type = 'range'
            ..min = '${control.min}'
            ..max = '${control.max}'
            ..step = '1'
            ..value = '$current';
          final output = element('output', text: '$current');
          listen(input, 'input', (_) {
            output.textContent = input.value;
            showFill(input);
            _keepShown();
            _set(control.id, int.parse(input.value));
          });
          row
            ..append(label)
            ..append(input..id = 'studio-control-${control.id}')
            ..append(output);
          showFill(input);
        case PresetControlKind.toggle:
          final input = web.document.createElement('input') as web.HTMLInputElement
            ..type = 'checkbox'
            ..checked = current != 0;
          listen(input, 'change', (_) {
            _keepShown();
            _set(control.id, input.checked ? 1 : 0);
          });
          row
            ..classList.add(StudioClasses.check)
            ..append(input..id = 'studio-control-${control.id}')
            ..append(label);
        case PresetControlKind.choice:
          final box = element('div', classes: StudioClasses.dropdown);
          final trigger = element('button', classes: StudioClasses.dropdownTrigger)
            ..id = 'studio-control-${control.id}'
            ..setAttribute('type', 'button')
            ..setAttribute('aria-haspopup', 'menu')
            ..setAttribute('aria-expanded', 'false')
            ..innerHTML = '<span></span>${StudioIcon.chevronDown.svg()}'.toJS;
          final shown = trigger.querySelector('span')!..textContent = control.options[current];
          final menu = element('div', classes: StudioClasses.menu)
            ..setAttribute('role', 'menu')
            ..setAttribute('hidden', '');
          final dropdown = DropdownMenu(trigger, menu);
          for (final (i, option) in control.options.indexed) {
            final item = element('button')
              ..setAttribute('type', 'button')
              ..setAttribute('role', 'menuitemradio')
              ..setAttribute('aria-checked', '${i == current}')
              ..innerHTML = '<span>${escapeHtml(option)}</span>${StudioIcon.check.svg(when: 'checked')}'.toJS;
            listen(item, 'click', (_) {
              for (final other in dropdown.items) {
                other.setAttribute('aria-checked', '${other == item}');
              }
              shown.textContent = option;
              dropdown.close(refocus: true);
              _keepShown();
              _set(control.id, i);
            });
            menu.append(item);
          }
          row
            ..append(label)
            ..append(
              box
                ..append(trigger)
                ..append(menu),
            );
        case PresetControlKind.color:
          final input = web.document.createElement('input') as web.HTMLInputElement
            ..type = 'color'
            ..value = '#${current.toRadixString(16).padLeft(6, '0')}';
          listen(input, 'input', (_) {
            _keepShown();
            _set(control.id, int.parse(input.value.substring(1), radix: 16));
          });
          row
            ..append(label)
            ..append(input..id = 'studio-control-${control.id}');
      }
      list.append(row);
    }
  }

  /// The controls on the page already show what the user set.
  void _keepShown() => scheduleMicrotask(() {
    final preset = _preset;
    if (preset == null) return;
    _shownControls = jsonEncode([
      for (final c in preset.controls)
        [
          c.kind.name,
          c.id,
          c.label,
          c.min,
          c.max,
          c.initial,
          c.options,
          switch (_draft.values[c.id]) {
            final set? when c.accepts(set) => set,
            _ => c.initial,
          },
        ],
    ]);
  });

  // Sound.

  void _wireSound() {
    final dropdown = DropdownMenu(
      byId<web.HTMLElement>('studio-source'),
      byId<web.HTMLElement>('studio-source-menu'),
    );
    final chooser = byId<web.HTMLInputElement>('studio-audio-file');
    listen(chooser, 'change', (_) {
      final file = chooser.files?.item(0);
      chooser.value = '';
      if (file != null) unawaited(_openAudio(file));
    });
    Future<void> choose(String source) async {
      switch (source) {
        case 'demo':
          _audio.use(SoundSource.demo);
          _showSound();
        case 'file':
          _audio.use(SoundSource.file);
          _showSound();
        case 'choose':
          chooser.click();
        case 'microphone':
          _soundNote('Waiting for your permission to use the microphone…');
          try {
            await _audio.useMicrophone();
            _showSound();
          } on Object {
            _showSound();
            _soundNote('The microphone couldn’t be used. Check the browser’s permission for this site.');
          }
      }
    }

    // Every item, hidden ones too, which show when there is a file.
    final all = byId<web.HTMLElement>('studio-source-menu').querySelectorAll('button');
    for (var i = 0; i < all.length; i++) {
      final item = all.item(i)! as web.HTMLElement;
      listen(item, 'click', (_) {
        final source = item.getAttribute('data-source')!;
        dropdown.close(refocus: true);
        unawaited(choose(source));
      });
    }
    final sound = byId('studio-sound');
    listen(sound, 'click', (_) async {
      await _audio.setAudible(!_audio.audible);
      _showSound();
    });
    final volume = byId<web.HTMLInputElement>('studio-volume');
    listen(volume, 'input', (_) {
      _audio.setVolume(int.parse(volume.value) / 100);
      showFill(volume);
    });
    showFill(volume);
    _showSound();
  }

  Future<void> _openAudio(web.File file) async {
    if (file.size > 100 * 1024 * 1024) {
      _soundNote('${file.name} is over 100 MB, too large to decode here.');
      return;
    }
    _soundNote('Reading ${file.name}…');
    try {
      await _audio.loadFile(file);
    } on Object {
      _showSound();
      _soundNote('This browser couldn’t decode ${file.name}.');
      return;
    }
    _songStart = _time;
    _showSound();
  }

  void _showSound() {
    final file = byId<web.HTMLElement>('studio-source-menu').querySelector('[data-source="file"]')! as web.HTMLElement;
    file.hidden = (!_audio.hasFile).toJS;
    file.querySelector('span')!.textContent = _audio.fileName ?? 'Your file';
    for (final name in ['demo', 'file', 'microphone']) {
      final item = byId<web.HTMLElement>('studio-source-menu').querySelector('[data-source="$name"]')!;
      item.setAttribute('aria-checked', '${_audio.source.name == name}');
    }
    byId('studio-source-label').textContent = switch (_audio.source) {
      SoundSource.demo => 'Demo signal',
      SoundSource.file => _audio.fileName ?? 'Your file',
      SoundSource.microphone => 'Microphone',
    };
    final sound = byId('studio-sound');
    final microphone = _audio.source == SoundSource.microphone;
    sound.setAttribute('aria-label', _audio.audible ? 'Turn sound off' : 'Turn sound on');
    sound.setAttribute('aria-pressed', '${_audio.audible}');
    (sound as web.HTMLButtonElement).disabled = microphone;
    // There is nothing to turn up while nothing is played.
    byId<web.HTMLInputElement>('studio-volume').disabled = microphone || !_audio.audible;
    _soundNote(switch ((microphone, _audio.audible)) {
      (true, _) => 'The preview is listening to your microphone. It isn’t played back, recorded or sent anywhere.',
      (_, true) => 'You’re hearing what the preview reacts to.',
      _ => 'The preview reacts to this sound silently. Turn sound on to hear it.',
    });
  }

  void _soundNote(String words) => byId('studio-sound-note').textContent = words;

  // The reference.

  void _wireReference() {
    final panel = byId<web.HTMLElement>('studio-reference');
    final button = byId<web.HTMLElement>('studio-reference-open');
    void show(bool on) {
      panel.hidden = (!on).toJS;
      button.setAttribute('aria-expanded', '$on');
      if (on) {
        byId<web.HTMLElement>('studio-reference-close').focus();
      } else {
        button.focus();
      }
    }

    listen(button, 'click', (_) => show(button.getAttribute('aria-expanded') != 'true'));
    listen(byId('studio-reference-close'), 'click', (_) => show(false));
    listen(panel, 'keydown', (event) {
      if ((event as web.KeyboardEvent).key == 'Escape') show(false);
    });
    // Its own links scroll it, and leave the address alone.
    listen(panel, 'click', (event) {
      final link = (event.target as web.Element).closest('a[href^="#"]');
      if (link == null) return;
      event.preventDefault();
      web.document.getElementById(link.getAttribute('href')!.substring(1))?.scrollIntoView();
    });
  }

  // The preview's frames.

  void _tickSoon() => web.window.requestAnimationFrame(_tick.toJS);

  void _tick(double milliseconds) {
    _tickSoon();
    final now = milliseconds / 1000;
    final elapsed = min(0.25, now - (_lastTick ?? now));
    _lastTick = now;
    _sinceFrame += elapsed;
    if (!_paused) {
      _time += elapsed;
      _audio.advance(elapsed);
    }
    _framesSince += elapsed;
    if (_framesSince >= 1) {
      _rate = (_frames / _framesSince).round();
      _frames = 0;
      _framesSince = 0;
    }
    if (_error != null || _stopped != null || (_paused && !_once)) return;
    // No faster than the app draws.
    if (!_preview.idle || (_sinceFrame < 0.015 && !_once)) return;
    _sinceFrame = 0;
    _once = false;
    _preview.draw(
      time: _time,
      samples: _audio.latest(),
      title: _draft.sampleTitle,
      position: _audio.positionSeconds,
      length: _audio.lengthSeconds,
      titleAge: _time - _songStart,
    );
  }
}
