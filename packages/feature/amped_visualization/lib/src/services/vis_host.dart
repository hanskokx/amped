import "dart:async";
import "dart:convert";
import "dart:math";
import "dart:ui" as ui;

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";

import "../classes/vis_song_clock.dart";
import "../classes/vis_title_painter.dart";
import "../contracts/vis_source.dart";
import "preset_store.dart";

/// What a frame is drawn from, besides what [VisContext] tells the module:
/// the latest samples, and how far along [song] is.
typedef VisInput = ({
  (Float32List, Float32List)? samples,
  Object? song,
  int elapsedSec,
  bool playing,
  bool paused,
});

/// What playback just did, which the picture says for a moment.
enum VisStatus { playing, paused, stopped }

/// Runs the selected visualization preset's module (`vis_start`/`vis_stop`
/// and the plug-in thread in VIS.cpp): each frame it hands the module what
/// is playing and turns the picture it draws into an [image].
class VisHost extends ArcaneService implements VisContext {
  VisHost(this.source, {required this._store, PresetStore? presets})
    : presets = presets ?? PresetStore() {
    _song = source.song;
    _was = _playState;
    source.addListener(_playerChanged);
  }

  /// How long [status] stays, as long as a song's title does.
  static const Duration statusTime = Duration(
    seconds: VisTitledModule.titleHold ~/ 1,
  );

  /// What playback did a moment ago while the visualization ran, or null.
  final ValueNotifier<VisStatus?> status = ValueNotifier(null);

  Timer? _statusTimer;
  late VisStatus _was;

  VisStatus get _playState => source.playing
      ? VisStatus.playing
      : (source.paused ? VisStatus.paused : VisStatus.stopped);

  /// Sets [status] when playback starts, pauses or stops.
  void _followPlayback() {
    final now = _playState;
    if (now == _was) return;
    _was = now;
    if (!isRunning) return;
    status.value = now;
    _statusTimer?.cancel();
    _statusTimer = Timer(statusTime, () => status.value = null);
  }

  /// What the visualization draws from.
  final VisSource source;
  final KeyValueStore _store;

  final PresetStore presets;

  /// The available plug-ins, all of them presets: those that come with the
  /// app, then the user's. It is empty until [load] is done, and stays so
  /// when no preset loads and none is added.
  final List<PresetVisPlugin> plugins = [];

  /// Whether [load] is done.
  bool _loaded = false;

  /// Why the latest preset couldn't be added or exported, if it couldn't.
  String? get presetProblem => _presetProblem;
  String? _presetProblem;

  /// Adds the preset file at [path] and selects it. Returns whether it
  /// loaded; [presetProblem] says why not.
  Future<bool> addPreset(String path) async {
    final PresetVisPlugin added;
    try {
      added = await presets.add(path);
    } on Object catch (error) {
      reportPresetProblem(path, error);
      return false;
    }
    _presetProblem = null;
    var preset = plugins.where((p) => p.id == added.id).firstOrNull;
    if (preset == null) {
      plugins.add(added);
      preset = added;
      await _loadConfig(preset);
    }
    select(preset, 0);
    return true;
  }

  /// Makes a preset of the user's own from [original], called [name], with
  /// its settings. What the visualization shows stays as it was. Returns null
  /// when it couldn't be saved; [presetProblem] says why.
  Future<PresetVisPlugin?> copyPreset(
    PresetVisPlugin original,
    String name,
  ) async {
    // Read before waiting, so that they are what the preset holds now.
    final config = original.saveConfig();
    final PresetVisPlugin copy;
    try {
      copy = await presets.create(
        renamedPreset(original.preset.source, _freeName(name)),
      );
    } on Object catch (error) {
      reportPresetProblem(original.description, error);
      return null;
    }
    copy.loadConfig(config);
    await _storeConfig(copy);
    _presetProblem = null;
    // With nothing chosen yet, the first is the one shown: it stays so even
    // if the copy is the only preset after it.
    _plugin ??= plugin;
    plugins.add(copy);
    notifyListeners();
    return copy;
  }

  /// Makes a preset of the user's own from [source], which loads, with the
  /// settings of [config] and a file named [fileName] (or after the preset).
  /// What the visualization shows stays as it was. Throws a [PresetError] or
  /// [FileSystemException].
  Future<PresetVisPlugin> createPreset(
    String source,
    Object? config, {
    String? fileName,
  }) async {
    final created = await presets.create(source, fileName: fileName)
      ..loadConfig(config);
    await _storeConfig(created);
    _presetProblem = null;
    _plugin ??= plugin;
    plugins.add(created);
    notifyListeners();
    return created;
  }

  /// Saves [source] and [config] as the preset [old] of the user's, in a file
  /// called [base]. Returns the preset as it now is, which has another ID.
  /// Throws a [PresetError] or [FileSystemException].
  Future<PresetVisPlugin> renamePreset(
    PresetVisPlugin old,
    String base,
    String source,
    Object? config,
  ) async {
    final updated = await presets.saveAs(old, base, source)
      ..loadConfig(config);
    final selected = plugin?.id == old.id;
    final at = plugins.indexWhere((preset) => preset.id == old.id);
    at < 0 ? plugins.add(updated) : plugins[at] = updated;
    if (updated.id != old.id) {
      await _store.remove("amped.vis_config.${old.id}");
    }
    if (selected) {
      _plugin = updated;
      await _store.setString("amped.vis_plugin", "${updated.id}:0");
    }
    _presetProblem = null;
    await saveConfig(updated);
    notifyListeners();
    return updated;
  }

  /// Gives [preset], one of the user's, the name [name]. Returns the preset
  /// as it now is, or null when it couldn't be saved; [presetProblem] says
  /// why.
  Future<PresetVisPlugin?> nameOwn(PresetVisPlugin preset, String name) async {
    final wanted = name.trim();
    if (wanted.isEmpty || wanted == preset.description) return preset;
    final free = _freeName(wanted);
    try {
      return await renamePreset(
        preset,
        free,
        renamedPreset(preset.preset.source, free),
        preset.saveConfig(),
      );
    } on Object catch (error) {
      reportPresetProblem(preset.description, error);
      return null;
    }
  }

  /// [name], numbered when a preset already has it.
  String _freeName(String name) {
    final taken = {for (final preset in plugins) preset.description};
    var free = _numbered(name, "");
    for (var n = 2; taken.contains(free); n++) {
      free = _numbered(name, " $n");
    }
    return free;
  }

  /// [name] and [number], cut to the length a preset's name may have.
  static String _numbered(String name, String number) {
    final room = 80 - number.length;
    final cut = name.length > room ? name.substring(0, room) : name;
    return "${cut.trim()}$number";
  }

  /// [source], which loads, with its `name:` line saying [name].
  @visibleForTesting
  static String renamedPreset(String source, String name) =>
      source.replaceFirstMapped(
        RegExp(r"^([ \t]*name[ \t]*:[ \t]*)[^\r\n]*", multiLine: true),
        // A comment in the name would cut it short.
        (match) => "${match[1]}${name.replaceAll("//", "/ /")}",
      );

  /// Saves [source] over the preset [old] of the user's, which then has
  /// [config]. Returns the preset as it now is, or throws a [PresetError] or
  /// [FileSystemException].
  Future<PresetVisPlugin> updatePreset(
    PresetVisPlugin old,
    String source,
    Object? config,
  ) async {
    final updated = await presets.save(old, source)
      ..loadConfig(config);
    final selected = plugin?.id == old.id;
    final at = plugins.indexWhere((preset) => preset.id == old.id);
    at < 0 ? plugins.add(updated) : plugins[at] = updated;
    if (selected) _plugin = updated;
    _presetProblem = null;
    // Starts a running visualization anew, with the new code.
    await saveConfig(updated);
    notifyListeners();
    return updated;
  }

  /// Deletes a preset the user added.
  Future<void> removePreset(PresetVisPlugin preset) async {
    if (!PresetStore.isUserPreset(preset)) return;
    try {
      await presets.remove(preset);
    } on Object catch (error) {
      reportPresetProblem(preset.description, error);
      return;
    }
    await _store.remove("amped.vis_config.${preset.id}");
    final selected = identical(plugin, preset);
    if (selected) {
      stop();
      _plugin = null;
      _module = 0;
    }
    plugins.remove(preset);
    _presetProblem = null;
    notifyListeners();
  }

  /// Shows why the preset file [path] couldn't be used.
  void reportPresetProblem(String path, Object error) {
    final name = path.split(RegExp(r"[/\\]")).last;
    _presetProblem = "$name: ${error is PresetError ? error : "$error"}";
    Arcane.log(
      "Preset problem",
      metadata: {"preset": name, "error": "$error"},
      level: Level.warning,
      module: "VisHost",
    );
    notifyListeners();
  }

  Future<void> _loadConfig(VisPlugin plugin) async {
    final saved = _store.getString("amped.vis_config.${plugin.id}");
    if (saved == null) return;
    try {
      plugin.loadConfig(jsonDecode(saved));
    } on FormatException {
      // Keep the defaults.
    }
  }

  PresetVisPlugin? _plugin;
  int _module = 0;

  /// Whether the visualization is on. Until the presets have loaded there is
  /// no [_running] module to go with it.
  bool _started = false;

  VisModule? _running;
  Timer? _timer;

  /// The isolate drawing the running module's frames, once it is up.
  VisWorker? _worker;

  /// Whether a frame is being drawn or decoded.
  bool _busy = false;

  /// The size of the pictures being drawn, and the title line drawn over
  /// the latest.
  (int, int)? _size;
  String? _title;
  VisTitleStyle _titleStyle = const VisTitleStyle();

  final VisSongClock _songClock = VisSongClock();
  final Stopwatch _time = Stopwatch()..start();

  /// The title's letters for the module to melt: what they were made from,
  /// and the ones the worker hasn't been sent yet.
  (String, int, int)? _maskOf;
  VisTitleMask? _newMask;

  /// Counts starts, so that a late worker or frame of an earlier run is
  /// dropped.
  int _run = 0;

  /// The picture before the current one, disposed once the next arrives
  /// (the screen may still be showing it).
  ui.Image? _previous;

  /// The latest picture. Only the visualization window listens to it, so
  /// frames do not rebuild anything else.
  final ValueNotifier<ui.Image?> picture = ValueNotifier(null);

  /// The selected plug-in (the first until one is chosen), or null while
  /// there is none.
  PresetVisPlugin? get plugin => _plugin ?? plugins.firstOrNull;

  /// The selected module of [plugin], or 0 without one.
  int get moduleIndex {
    final plugin = this.plugin;
    return plugin == null ? 0 : _module.clamp(0, plugin.modules.length - 1);
  }

  VisModule? get module => plugin?.modules[moduleIndex];

  /// The running module, if any.
  VisModule? get running => _running;

  /// Whether the visualization is on: its window shows, though nothing is
  /// drawn in it while the presets are still loading.
  bool get isRunning => _started;

  /// Whether the visualization fills the screen instead of its skinned
  /// window (the original's default is the window).
  bool get fullscreen => _fullscreen;
  bool _fullscreen = false;

  void setFullscreen(bool value) {
    if (_fullscreen == value) return;
    _fullscreen = value;
    _applySize();
    notifyListeners();
  }

  void toggleFullscreen() => setFullscreen(!_fullscreen);

  /// The strip at the top of the window that can't be seen (under a
  /// camera housing), which the picture stays below.
  double topInset = 0;

  /// The title line drawn over the picture.
  String? get overlayTitle => _title;
  VisTitleStyle get overlayStyle => _titleStyle;

  /// Whether the selected preset shows the song's title: the user's switch,
  /// which each preset keeps for itself.
  bool get showTitle => switch (module) {
    final VisTitledModule titled => titled.showTitle,
    _ => false,
  };

  Future<void> setShowTitle(bool value) async {
    final plugin = this.plugin;
    final module = this.module;
    if (plugin == null || module is! VisTitledModule) return;
    module.showTitle = value;
    await saveConfig(plugin);
    notifyListeners();
  }

  /// The playing song's name as the presets show it, without the playlist
  /// number and length that the main window's song ticker adds.
  @override
  String get title => source.title;

  @override
  int get positionSeconds => source.playing ? source.elapsedSec : 0;

  @override
  int get lengthSeconds => source.lengthSeconds;

  /// Ids a saved selection may still hold, and the preset that took the
  /// plug-in's place. Any other id that is gone gives way to the first
  /// preset.
  static const Map<String, String> _replaced = {
    "waveform": "preset.bundled.waveform",
  };

  /// Loads the presets, then restores the saved plug-in, module and plug-in
  /// configurations. A visualization started in the meantime then begins to
  /// draw, or stops when there is no preset at all.
  Future<void> load() async {
    presets.registerLicenses();
    final found = await presets.load();
    for (final preset in found) {
      await _loadConfig(preset);
    }
    // One the user added while the others loaded is already here.
    final added = {for (final preset in plugins) preset.id};
    plugins.insertAll(0, found.where((preset) => !added.contains(preset.id)));
    _loaded = true;
    final saved = _store.getString("amped.vis_plugin")?.split(":");
    if (_plugin == null && saved != null && saved.length == 2) {
      final id = _replaced[saved[0]] ?? saved[0];
      _plugin = plugins.where((preset) => preset.id == id).firstOrNull;
      if (_plugin != null) _module = int.tryParse(saved[1]) ?? 0;
    }
    if (_started && _running == null) _begin();
    notifyListeners();
  }

  /// The current track when the player last changed.
  Object? _song;

  /// With Random on, a running visualization takes another module for each
  /// new track.
  void _playerChanged() {
    _followPlayback();
    final song = source.song;
    if (identical(song, _song)) return;
    _song = song;
    if (song != null && _random && isRunning) next();
  }

  /// Draws [plugin] in place of the one before, without making it the choice
  /// that is saved.
  @protected
  void present(PresetVisPlugin plugin) {
    final restart = isRunning;
    if (restart) stop();
    _plugin = plugin;
    _module = 0;
    if (restart) start();
  }

  /// What the next frame is drawn from, or null to leave the picture as it
  /// is.
  @protected
  VisInput? input() => (
    samples: source.samples,
    song: source.song,
    elapsedSec: source.elapsedSec,
    playing: source.playing,
    paused: source.paused,
  );

  /// Whether Escape and Alt+Enter work the visualization's fullscreen while
  /// it runs.
  @protected
  bool get takesKeys => true;

  /// Selects [module] of [plugin] (restarting it when one is running,
  /// fullscreen or not as it was).
  void select(PresetVisPlugin plugin, int module) {
    // Its options may be open in the dialog, which saves only the preset
    // selected when it closes.
    final outgoing = this.plugin;
    if (outgoing != null && !identical(outgoing, plugin)) {
      unawaited(_storeConfig(outgoing));
    }
    final restart = isRunning;
    if (restart) {
      _halt();
      _clearPicture();
    }
    _plugin = plugin;
    _module = module;
    unawaited(_store.setString("amped.vis_plugin", "${plugin.id}:$module"));
    if (restart) _begin();
    notifyListeners();
  }

  /// Whether the next module is picked at random (the options' Random).
  bool get random => _random;
  bool _random = false;

  void setRandom(bool value) {
    if (_random == value) return;
    _random = value;
    notifyListeners();
  }

  /// [plugins] in the order they are listed and stepped through: built-ins
  /// before the user's presets, each group by name.
  List<PresetVisPlugin> get listedPlugins => [...plugins]..sort(_listedOrder);

  static int _listedOrder(PresetVisPlugin a, PresetVisPlugin b) {
    final own = PresetStore.isUserPreset(a);
    if (own != PresetStore.isUserPreset(b)) return own ? 1 : -1;
    final byName = LogicalOrder.compare(a.description, b.description);
    return byName != 0 ? byName : a.id.compareTo(b.id);
  }

  /// Every (plug-in, module) pair, in the listed order.
  List<(PresetVisPlugin, int)> get _allModules => [
    for (final plugin in listedPlugins)
      for (var i = 0; i < plugin.modules.length; i++) (plugin, i),
  ];

  /// Moves to the next module (a random one when [random]).
  void next() => _step(1);

  /// Moves to the previous module (a random one when [random]).
  void previous() => _step(-1);

  void _step(int delta) {
    final all = _allModules;
    if (all.length < 2) return;
    final current = all.indexWhere(
      (e) => e.$1 == plugin && e.$2 == moduleIndex,
    );
    final int target;
    if (_random) {
      // Any module but the current one.
      target =
          (current + 1 + _randomSource.nextInt(all.length - 1)) % all.length;
    } else {
      target = (current + delta) % all.length;
    }
    select(all[target].$1, all[target].$2);
  }

  final Random _randomSource = Random();

  /// Saves [plugin]'s configuration (after its dialog closes).
  Future<void> saveConfig(PresetVisPlugin plugin) async {
    await _storeConfig(plugin);
    // The module runs on a copy of the configuration, so it starts anew
    // with the saved one.
    if (isRunning && identical(plugin, this.plugin)) {
      _halt();
      _clearPicture();
      _begin();
    }
  }

  Future<void> _storeConfig(PresetVisPlugin plugin) async {
    // Read before waiting, so that it is what the plug-in holds now.
    final config = jsonEncode(plugin.saveConfig());
    await _store.setString("amped.vis_config.${plugin.id}", config);
  }

  /// Visualization > Start/Stop plug-in.
  void toggle() => isRunning ? stop() : start();

  /// The latest sizes of the picture in the skinned window and on the
  /// screen. Both stay laid out (the hidden one too), so each reports its
  /// own and the current mode's is used.
  (int, int)? _windowSize, _screenSize;

  /// The picture's area in the skinned window or, when [fullscreen], on
  /// the screen is [w] by [h] pixels.
  void resize(int w, int h, {required bool fullscreen}) {
    // Not a place to draw in, such as a skin's one-pixel placeholder: it
    // would make the picture one square, and some modules can't draw it.
    if (w < 2 || h < 2) return;
    if (fullscreen) {
      _screenSize = (w, h);
    } else {
      _windowSize = (w, h);
    }
    _applySize();
  }

  /// Draws at the current mode's size, within 1080p.
  void _applySize() {
    final running = _running;
    final size = _fullscreen ? _screenSize : _windowSize;
    if (running == null || size == null) return;
    _size = limitVisSize(size.$1, size.$2);
  }

  /// Turns the visualization on. Before the presets have loaded, it waits
  /// for them; when there are none, nothing happens.
  void start() {
    if (isRunning || (_loaded && plugins.isEmpty)) return;
    // Each start shows the window first, as the original's default.
    _fullscreen = false;
    _started = true;
    source.startCapture();
    if (takesKeys) HardwareKeyboard.instance.addHandler(_onKey);
    if (plugin != null) _begin();
    notifyListeners();
  }

  /// The pause between frames: no faster than the display.
  static const Duration _frameTime = Duration(milliseconds: 16);

  /// Draws the selected module, or turns the visualization off without one.
  void _begin() {
    final plugin = this.plugin;
    if (plugin == null) {
      stop();
      return;
    }
    final module = plugin.modules[moduleIndex];
    final size = (_fullscreen ? _screenSize : null) ?? _windowSize;
    final (width, height) = size ?? (640, 480);
    _size = limitVisSize(width, height);
    _running = module;
    final run = ++_run;
    // A new worker has no letters yet.
    _maskOf = null;
    _newMask = null;
    unawaited(_startWorker(plugin, moduleIndex, run));
    _timer = Timer.periodic(_frameTime, (_) => _render());
  }

  /// Starts the isolate that runs the module (`Init` and `Render`), which
  /// frames wait for.
  Future<void> _startWorker(
    PresetVisPlugin plugin,
    int module,
    int run,
  ) async {
    VisWorker? worker;
    try {
      worker = await VisWorker.start(
        // The isolate builds the preset from its source.
        plugins: plugin.factory,
        pluginId: plugin.id,
        module: module,
        config: plugin.saveConfig(),
      );
    } on Object catch (error) {
      Arcane.log(
        "Visualization unavailable",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "VisHost",
      );
    }
    if (run != _run || !isRunning) {
      worker?.dispose();
      return;
    }
    if (worker == null) {
      stop();
      return;
    }
    _worker = worker;
  }

  void stop() {
    if (!_started) return;
    _started = false;
    _statusTimer?.cancel();
    status.value = null;
    // Not left fullscreen for whatever shows it next.
    _fullscreen = false;
    HardwareKeyboard.instance.removeHandler(_onKey);
    source.stopCapture();
    _halt();
    notifyListeners();
    // Let the window go before its pictures.
    _clearPicture();
  }

  /// Stops drawing the running module.
  void _halt() {
    _running = null;
    _timer?.cancel();
    _timer = null;
    _run++;
    _worker?.dispose();
    _worker = null;
    _busy = false;
    _size = null;
    _title = null;
  }

  void _clearPicture() {
    final current = picture.value, previous = _previous;
    picture.value = null;
    _previous = null;
    scheduleMicrotask(() {
      current?.dispose();
      previous?.dispose();
    });
  }

  /// Escape leaves fullscreen and Alt+Enter toggles it, wherever the
  /// keyboard focus is (the original's window passes other keys on to
  /// the main window).
  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (event.logicalKey == LogicalKeyboardKey.escape && _fullscreen) {
      setFullscreen(false);
      return true;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter &&
        HardwareKeyboard.instance.isAltPressed) {
      toggleFullscreen();
      return true;
    }
    return false;
  }

  /// Has the worker draw a frame, unless it is still busy with the last.
  Future<void> _render() async {
    final module = _running;
    final worker = _worker;
    final size = _size;
    if (module == null || worker == null || size == null || _busy) return;
    final input = this.input();
    if (input == null) return;
    _busy = true;
    final run = _run;
    final samples = input.samples;
    final silent = samples == null || !input.playing || input.paused;
    final VisWorkerFrame? frame;
    final titleAge = _songClock.update(
      song: input.song,
      title: title,
      position: input.elapsedSec,
      playing: input.playing,
      paused: input.paused,
      now: _time.elapsed,
    );
    final mask = _newMask;
    _newMask = null;
    try {
      frame = await worker.render(
        left: silent ? null : samples.$1,
        right: silent ? null : samples.$2,
        width: size.$1,
        height: size.$2,
        title: title,
        positionSeconds: positionSeconds,
        lengthSeconds: lengthSeconds,
        titleAge: titleAge,
        titleMask: mask,
      );
    } on Object catch (error) {
      Arcane.log(
        "Visualization stopped",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "VisHost",
      );
      if (run == _run) stop();
      return;
    }
    if (run != _run) return;
    if (frame == null) {
      stop();
      return;
    }
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      frame.pixels,
      frame.width,
      frame.height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final image = await completer.future;
    _busy = false;
    if (run != _run) {
      image.dispose();
      return;
    }
    _title = frame.title;
    _titleStyle = frame.titleStyle ?? const VisTitleStyle();
    _previous?.dispose();
    _previous = picture.value;
    picture.value = image;
    if (frame.title case final shown?) {
      unawaited(_makeMask(shown, _titleStyle, frame.width, frame.height, run));
    }
  }

  /// Draws [title]'s letters for a picture of [width] by [height], unless
  /// that is done, for the worker's next frame.
  Future<void> _makeMask(
    String title,
    VisTitleStyle style,
    int width,
    int height,
    int run,
  ) async {
    // How much the picture is enlarged where it is shown.
    final shownAt = _fullscreen ? _screenSize : _windowSize;
    final zoom = shownAt == null
        ? 1.0
        : min(shownAt.$1 / width, shownAt.$2 / height);
    final size = visTitleFontSize(
      style,
      shortestSide: min(width, height).toDouble(),
      least: visTitleMinSize / zoom,
    ).round();
    final of = (title, size, width);
    if (of == _maskOf) return;
    _maskOf = of;
    final mask = await visTitleMask(title, size: size, pictureWidth: width);
    if (run == _run && of == _maskOf) _newMask = mask;
  }

  @override
  void dispose() {
    source.removeListener(_playerChanged);
    stop();
    picture.dispose();
    status.dispose();
    super.dispose();
  }
}
