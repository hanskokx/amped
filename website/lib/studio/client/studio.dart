/// The studio page: a preset's code beside the preset running.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:math';

import 'package:amped_preset/amped_preset.dart';
import 'package:universal_web/web.dart' as web;

import 'audio.dart';
import 'dom.dart';
import 'editor.dart';
import 'preview.dart';
import 'storage.dart';

/// A preset that comes with Amped, as the page holds it.
typedef _Bundled = ({String file, String name, String source});

/// How long after the last key to look at the code.
const Duration _checkAfter = Duration(milliseconds: 300);

/// How long typing must rest before a new error is shown: longer on the line
/// being typed, which is likely half done.
const Duration _errorAfter = Duration(milliseconds: 900);
const Duration _errorAfterHere = Duration(milliseconds: 1800);

void runStudio() => _Studio().start();

class _Studio {
  late final List<_Bundled> _bundled = [
    for (final preset in jsonDecode(byId('studio-presets').textContent!) as List<Object?>)
      if (preset case {'file': final String file, 'name': final String name, 'source': final String source})
        (file: file, name: name, source: source),
  ];

  late final StudioEditor _editor = StudioEditor(
    input: byId('studio-code'),
    colored: byId('studio-colored'),
    numbers: byId('studio-numbers'),
    hint: byId('studio-tab-hint'),
  );

  late final StudioPreview _preview = StudioPreview(byId('studio-canvas'));
  final StudioAudio _audio = StudioAudio();

  late Draft _draft;

  /// The latest preset that loaded, and its text.
  Preset? _preset;
  String? _running;

  /// Why the text in the editor doesn't load, once that is shown.
  PresetError? _error;

  /// Why the preview stopped, other than the code's errors.
  String? _stopped;

  Timer? _checkTimer, _errorTimer, _saveTimer, _loadTimer;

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
    _draft = restored ?? Draft(source: first.source, saved: first.source, label: first.name);
    _editor.text = _draft.source;
    byId<web.HTMLInputElement>('studio-sample').value = _draft.sampleTitle;
    _wireDocument();
    _wireEditor();
    _wirePreview();
    _wireSound();
    _wireReference();
    _showDocument();
    if (restored != null && restored.unsaved) {
      _say('Your work from last time is back.');
    }
    // Those who ask for less motion start it themselves.
    if (web.window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
      _setPaused(true);
      _once = true;
    }
    _check(showNow: true);
    web.document.documentElement!.classList.add('studio-ready');
    _tickSoon();
  }

  // The document: loading and saving.

  void _wireDocument() {
    final picker = byId<web.HTMLSelectElement>('studio-load');
    listen(picker, 'change', (_) async {
      final file = picker.value;
      picker.value = '';
      final preset = _bundled.where((p) => p.file == file).firstOrNull;
      if (preset != null) {
        await _replace(Draft(source: preset.source, saved: preset.source, label: preset.name));
      }
    });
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
        _download();
      } else if (key.shiftKey && key.altKey && key.code == 'KeyF') {
        key.preventDefault();
        _format();
      }
    });

    listen(web.window, 'dragover', (event) {
      final drag = event as web.DragEvent;
      if (!_hasFiles(drag)) return;
      drag.preventDefault();
      drag.dataTransfer!.dropEffect = 'copy';
      web.document.body!.classList.add('dropping');
    });
    listen(web.window, 'dragleave', (event) {
      // Only on the way out of the window.
      if ((event as web.DragEvent).relatedTarget == null) {
        web.document.body!.classList.remove('dropping');
      }
    });
    listen(web.window, 'drop', (event) {
      final drag = event as web.DragEvent;
      if (!_hasFiles(drag)) return;
      drag.preventDefault();
      web.document.body!.classList.remove('dropping');
      final file = drag.dataTransfer!.files.item(0);
      if (file == null) return;
      if (Preset.extensionOf(file.name) != null) {
        unawaited(_openFile(file));
      } else if (file.type.startsWith('audio/') || _audioName.hasMatch(file.name.toLowerCase())) {
        unawaited(_openAudio(file));
      } else {
        _say('${file.name} is neither a preset (.ampvis, .avz, .aviz) nor an audio file.');
      }
    });

    // The browser may close the page before a waiting save.
    listen(web.window, 'pagehide', (_) => _save());
    listen(web.document, 'visibilitychange', (_) {
      if (web.document.visibilityState == 'hidden' && _saveTimer?.isActive == true) _save();
    });
    listen(web.window, 'beforeunload', (event) {
      // Only when leaving would lose something.
      if (_draft.unsaved && (!_stored || _elsewhere)) event.preventDefault();
    });
    listen(web.window, 'storage', (event) {
      final change = event as web.StorageEvent;
      if (change.key != draftKey || change.newValue == _draft.encode()) return;
      _elsewhere = true;
      _saveTimer?.cancel();
      byId<web.HTMLElement>('studio-elsewhere').hidden = false.toJS;
    });
    listen(byId('studio-keep-mine'), 'click', (_) {
      _elsewhere = false;
      byId<web.HTMLElement>('studio-elsewhere').hidden = true.toJS;
      _save();
    });
    listen(byId('studio-take-theirs'), 'click', (_) => web.window.location.reload());
  }

  static final RegExp _audioName = RegExp(r'\.(mp3|flac|ogg|oga|opus|wav|m4a|aac|webm)$');

  static bool _hasFiles(web.DragEvent event) =>
      event.dataTransfer?.types.toDart.any((type) => type.toDart == 'Files') ?? false;

  Future<void> _openFile(web.File file) async {
    if (Preset.extensionOf(file.name) == null) {
      _say('${file.name} isn’t a preset file. They end in .ampvis, .avz or .aviz.');
      return;
    }
    if (file.size > Preset.maxBytes) {
      _say('${file.name} is over 64 KiB, the most a preset can be.');
      return;
    }
    final String source;
    try {
      final bytes = (await file.arrayBuffer().toDart).toDart.asUint8List();
      // The editor's own line ends.
      source = utf8.decode(bytes).replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    } on Object {
      _say('${file.name} couldn’t be read as UTF-8 text.');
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
    _save();
    _say('Opened ${next.label}.');
  }

  void _download() {
    final source = _editor.text;
    var name = _draft.file;
    if (name == null) {
      final preset = RegExp(r'^name\s*:(.*)$', multiLine: true).firstMatch(source)?[1]?.trim();
      final slug = (preset ?? 'preset')
          .toLowerCase()
          .replaceAll(RegExp('[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      name = slug.isEmpty ? 'preset' : slug;
    }
    final extension = Preset.extensionOf(name);
    if (extension != null) name = name.substring(0, name.length - extension.length - 1);
    final blob = web.Blob([source.toJS].toJS, web.BlobPropertyBag(type: 'text/plain;charset=utf-8'));
    final url = web.URL.createObjectURL(blob);
    final link = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = url
      ..download = '$name.${Preset.extension}';
    link.click();
    Timer(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
    _draft.saved = source;
    _showDocument();
    _save();
    _say('Downloaded $name.${Preset.extension}.');
  }

  void _showDocument() {
    byId('studio-document').textContent = _draft.label;
    byId<web.HTMLElement>('studio-unsaved').hidden = (!_draft.unsaved).toJS;
  }

  void _save() {
    _saveTimer?.cancel();
    if (_elsewhere) return;
    final stored = writeDraft(_draft);
    if (stored == _stored) return;
    _stored = stored;
    byId<web.HTMLElement>('studio-no-storage').hidden = stored.toJS;
  }

  /// Says something that happened, where screen readers hear it too.
  void _say(String words) => byId('studio-notice').textContent = words;

  // The editor: checking the code as it is typed.

  void _wireEditor() {
    _editor.onInput = () {
      _draft.source = _editor.text;
      _showDocument();
      _saveTimer?.cancel();
      _saveTimer = Timer(const Duration(milliseconds: 400), _save);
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
      _say('Only code without errors can be formatted.');
      return;
    }
    if (formatted == _editor.text) {
      _say('Already formatted.');
      return;
    }
    _editor.replaceAll(formatted);
    _say('Formatted. Undo brings back how it was.');
  }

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
      _status(_error == null ? 'Typing…' : null);
      _errorTimer = Timer(wait - _checkAfter, () => _showError(error));
      return;
    }
    _clearError();
    final before = _running;
    // Comments and spacing leave the running preset be.
    final changed = before == null || presetSignature(before) != presetSignature(source);
    _preset = preset;
    _running = source;
    _status(
      'Loads. ${_grouped(preset.operations)} of ${_grouped(Preset.maxOperations)} operations a frame.',
      good: true,
    );
    if (changed || _stopped != null) {
      _showSettings();
      _load();
    }
  }

  static String _grouped(int number) => '$number'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

  void _status(String? words, {bool good = false, bool bad = false}) {
    if (words == null) return;
    final status = byId('studio-status');
    status.textContent = words;
    status.classList
      ..toggle('good', good)
      ..toggle('bad', bad);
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
    byId('studio-stage').classList.add('stopped');
  }

  void _clearError() {
    if (_error == null) return;
    _error = null;
    _editor.showError(null);
    if (_stopped == null) _hidePanel();
  }

  void _hidePanel() {
    byId<web.HTMLElement>('studio-error').hidden = true.toJS;
    byId('studio-stage').classList.remove('stopped');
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
    final button = byId('studio-pause');
    button.textContent = value ? 'Play' : 'Pause';
    button.setAttribute('aria-pressed', '$value');
    if (value) byId('studio-stats').textContent = 'Paused';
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
    listen(byId('studio-pause'), 'click', (_) => _setPaused(!_paused));

    final stage = byId<web.HTMLElement>('studio-stage');
    final full = byId('studio-fullscreen');
    void showFull() {
      final on = web.document.fullscreenElement == stage || stage.classList.contains('maximized');
      full.textContent = on ? 'Exit fullscreen' : 'Fullscreen';
      byId<web.HTMLElement>('studio-exit').hidden = (!on).toJS;
    }

    Future<void> toggleFull() async {
      if (web.document.fullscreenElement != null) {
        await web.document.exitFullscreen().toDart;
      } else if (!stage.classList.contains('maximized')) {
        try {
          await stage.requestFullscreen().toDart;
        } on Object {
          // iPhones have no fullscreen for a part of a page.
          stage.classList.add('maximized');
        }
      } else {
        stage.classList.remove('maximized');
      }
      showFull();
    }

    listen(full, 'click', (_) => unawaited(toggleFull()));
    listen(byId('studio-exit'), 'click', (_) => unawaited(toggleFull()));
    listen(web.document, 'fullscreenchange', (_) => showFull());
    listen(web.window, 'keydown', (event) {
      if ((event as web.KeyboardEvent).key == 'Escape' && stage.classList.contains('maximized')) {
        stage.classList.remove('maximized');
        showFull();
      }
    });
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
      _saveTimer?.cancel();
      _saveTimer = Timer(const Duration(milliseconds: 400), _save);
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
      _save();
      _showSettings();
      _load();
    });
  }

  /// Takes in a setting the user changed, which starts the preset anew, as
  /// in the app.
  void _set(String id, int value) {
    _draft.values[id] = value;
    _save();
    // A slider being dragged settles before the restart.
    _loadTimer?.cancel();
    _loadTimer = Timer(const Duration(milliseconds: 60), () {
      _load();
      if (_paused) _once = true;
    });
  }

  /// What the controls on the page were built from.
  String? _shownControls;

  void _showSettings() {
    final preset = _preset;
    if (preset == null) return;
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
      list.append(element('p', classes: 'hint', text: 'This preset has no settings of its own.'));
    }
    for (final control in preset.controls) {
      final row = element('div', classes: 'control');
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
            _keepShown();
            _set(control.id, int.parse(input.value));
          });
          row
            ..append(label)
            ..append(input..id = 'studio-control-${control.id}')
            ..append(output);
        case PresetControlKind.toggle:
          final input = web.document.createElement('input') as web.HTMLInputElement
            ..type = 'checkbox'
            ..checked = current != 0;
          listen(input, 'change', (_) {
            _keepShown();
            _set(control.id, input.checked ? 1 : 0);
          });
          row
            ..classList.add('check')
            ..append(input..id = 'studio-control-${control.id}')
            ..append(label);
        case PresetControlKind.choice:
          final input = web.document.createElement('select') as web.HTMLSelectElement;
          for (final (i, option) in control.options.indexed) {
            input.append(
              element('option', text: option) as web.HTMLOptionElement..value = '$i',
            );
          }
          input.value = '$current';
          listen(input, 'change', (_) {
            _keepShown();
            _set(control.id, int.parse(input.value));
          });
          row
            ..append(label)
            ..append(input..id = 'studio-control-${control.id}');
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
    final source = byId<web.HTMLSelectElement>('studio-source');
    final chooser = byId<web.HTMLInputElement>('studio-audio-file');
    listen(byId('studio-audio-open'), 'click', (_) => chooser.click());
    listen(chooser, 'change', (_) {
      final file = chooser.files?.item(0);
      chooser.value = '';
      if (file != null) unawaited(_openAudio(file));
    });
    listen(source, 'change', (_) {
      switch (source.value) {
        case 'demo':
          _audio.use(SoundSource.demo);
        case 'file':
          _audio.use(SoundSource.file);
        case 'microphone':
          // Asked for by its button only.
          break;
      }
      _showSound();
    });
    listen(byId('studio-microphone'), 'click', (_) async {
      _soundNote('Waiting for your permission to use the microphone…');
      try {
        await _audio.useMicrophone();
        _showSound();
      } on Object {
        _showSound();
        _soundNote('The microphone couldn’t be used. Check the browser’s permission for this site.');
      }
    });
    final sound = byId('studio-sound');
    listen(sound, 'click', (_) async {
      await _audio.setAudible(!_audio.audible);
      _showSound();
    });
    final volume = byId<web.HTMLInputElement>('studio-volume');
    listen(volume, 'input', (_) => _audio.setVolume(int.parse(volume.value) / 100));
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
    final source = byId<web.HTMLSelectElement>('studio-source');
    final option = byId<web.HTMLOptionElement>('studio-source-file');
    option.disabled = !_audio.hasFile;
    option.textContent = _audio.fileName ?? 'Your file (choose one first)';
    byId<web.HTMLOptionElement>('studio-source-microphone').hidden = (_audio.source != SoundSource.microphone).toJS;
    source.value = _audio.source.name;
    final sound = byId('studio-sound');
    final microphone = _audio.source == SoundSource.microphone;
    sound.textContent = _audio.audible ? 'Turn sound off' : 'Turn sound on';
    sound.setAttribute('aria-pressed', '${_audio.audible}');
    (sound as web.HTMLButtonElement).disabled = microphone;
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
