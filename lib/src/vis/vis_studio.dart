import "dart:async";
import "dart:convert";

import "package:amped_vis/amped_vis.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";

import "preset_code_editor.dart";
import "vis_host.dart";

/// How long after the last key to look at the code.
const Duration _checkAfter = Duration(milliseconds: 300);

/// How long typing must rest before a new error is shown: longer on the line
/// being typed, which is likely half done.
const Duration _errorAfter = Duration(milliseconds: 900);
const Duration _errorAfterHere = Duration(milliseconds: 1800);

/// The editing of one of the user's presets in the studio window: its text
/// and settings as they are being changed, apart from the saved preset until
/// [save]. It outlives the window's widgets, so that closing the window or
/// quitting can ask about changes first.
class VisStudio extends ChangeNotifier {
  VisStudio({required this.vis, required PresetVisPlugin preset})
    : _saved = preset,
      code = PresetCodeController(text: _lines(preset.preset.source)) {
    _savedText = code.text;
    _working = _compile(preset.preset, preset.saveConfig());
    _savedConfig = _configOf(_working);
    _text = code.text;
    code.addListener(_codeChanged);
  }

  final VisHost vis;
  final PresetCodeController code;

  PresetVisPlugin _saved;
  late String _savedText;
  late String _savedConfig;

  /// The preset as it is saved.
  PresetVisPlugin get saved => _saved;

  late PresetVisPlugin _working;

  /// The latest text that loaded, with the settings made here: what the
  /// preview runs.
  PresetVisPlugin get working => _working;

  /// Why the text doesn't load, once that is shown.
  PresetError? get error => _error;
  PresetError? _error;

  /// Why the latest save failed, if it wasn't the code.
  String? get saveProblem => _saveProblem;
  String? _saveProblem;

  /// What waits to be done until the user has said what happens to the
  /// changes.
  VoidCallback? _leaving;

  /// Whether the user is to be asked about unsaved changes.
  bool get asking => _leaving != null;

  /// The text as last looked at: the caret moving is not a change.
  late String _text;

  Timer? _checkTimer, _errorTimer;

  bool get _settingsChanged => _configOf(_working) != _savedConfig;

  /// Whether there is anything [save] would change.
  bool get dirty => code.text != _savedText || _settingsChanged;

  /// The editor's own line ends.
  static String _lines(String source) =>
      source.replaceAll("\r\n", "\n").replaceAll("\r", "\n");

  static String _configOf(PresetVisPlugin plugin) =>
      jsonEncode(plugin.saveConfig());

  PresetVisPlugin _compile(Preset preset, Object? config) =>
      PresetVisPlugin(_saved.id, preset)..loadConfig(config);

  void _codeChanged() {
    if (code.text == _text) return;
    _text = code.text;
    _saveProblem = null;
    _checkTimer?.cancel();
    _errorTimer?.cancel();
    _checkTimer = Timer(_checkAfter, check);
    notifyListeners();
  }

  /// Compiles the text. An error is shown at once with [now], and otherwise
  /// once typing rests.
  void check({bool now = false}) {
    _checkTimer?.cancel();
    _errorTimer?.cancel();
    final source = code.text;
    final Preset preset;
    try {
      preset = Preset.parse(source);
    } on PresetError catch (error) {
      if (now) {
        _showError(error);
      } else {
        final wait = error.line == code.caretLine
            ? _errorAfterHere
            : _errorAfter;
        _errorTimer = Timer(wait - _checkAfter, () => _showError(error));
      }
      return;
    }
    _error = null;
    code.errorLine = null;
    // Comments and spacing leave the running preset be.
    if (presetSignature(_working.preset.source) != presetSignature(source)) {
      _working = _compile(preset, _working.saveConfig());
    }
    notifyListeners();
  }

  void _showError(PresetError error) {
    _error = error;
    code.errorLine = error.line;
    notifyListeners();
  }

  /// A setting of [working] was changed.
  void settingsChanged() {
    _saveProblem = null;
    notifyListeners();
  }

  /// Puts every setting back to what the code says.
  void resetSettings() {
    _working.loadConfig(const <String, Object?>{});
    settingsChanged();
  }

  /// Lays the code out the usual way. Returns whether it could: only code
  /// that loads can be.
  bool format() {
    final String formatted;
    try {
      formatted = formatPreset(code.text);
    } on PresetError catch (error) {
      _showError(error);
      return false;
    }
    replaceText(formatted);
    return true;
  }

  /// Puts [source] in the editor as one edit, which undo takes back.
  void replaceText(String source) {
    final text = _lines(source);
    if (text == code.text) return;
    final offset = code.selection.isValid ? code.selection.start : 0;
    code.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: offset.clamp(0, text.length),
      ),
    );
    check(now: true);
  }

  /// Saves the preset. Returns whether it did: code that doesn't load isn't
  /// saved, as the app couldn't load it again.
  Future<bool> save() async {
    check(now: true);
    if (_error != null) return false;
    final source = code.text;
    final working = _working;
    // Settings left alone here keep what Preferences may have since made
    // them.
    final current = vis.plugins.where((p) => p.id == _saved.id).firstOrNull;
    final config = _settingsChanged || current == null
        ? working.saveConfig()
        : current.saveConfig();
    final PresetVisPlugin updated;
    try {
      updated = await vis.updatePreset(_saved, source, config);
    } on Object catch (error) {
      _saveProblem = "$error";
      notifyListeners();
      return false;
    }
    _saved = updated;
    _savedText = source;
    working.loadConfig(updated.saveConfig());
    _savedConfig = _configOf(working);
    _saveProblem = null;
    notifyListeners();
    return true;
  }

  /// Drops the changes made since the last save.
  void revert() {
    replaceText(_savedText);
    _working = _compile(Preset.parse(_savedText), _saved.saveConfig());
    _savedConfig = _configOf(_working);
    notifyListeners();
  }

  /// Does [then], which would drop the changes: at once when there are none,
  /// and otherwise once [answer] says what happens to them.
  void leave(VoidCallback then) {
    if (!dirty) return then();
    _leaving = then;
    notifyListeners();
  }

  /// The answer to [asking].
  Future<void> answer(VisStudioAnswer answer) async {
    final then = _leaving;
    _leaving = null;
    notifyListeners();
    if (then == null) return;
    switch (answer) {
      case VisStudioAnswer.cancel:
        return;
      case VisStudioAnswer.save:
        if (!await save()) return;
      case VisStudioAnswer.discard:
        revert();
    }
    then();
  }

  @override
  void dispose() {
    _checkTimer?.cancel();
    _errorTimer?.cancel();
    code.dispose();
    super.dispose();
  }
}

enum VisStudioAnswer { save, discard, cancel }
