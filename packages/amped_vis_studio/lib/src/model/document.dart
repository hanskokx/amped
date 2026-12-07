import "package:amped_preset/amped_preset.dart";
import "package:flutter/foundation.dart";

import "../editor/code_controller.dart";

/// What the preview's title shows until the user writes another.
const String defaultSampleTitle = "Sample Artist - Sample Song";

/// One preset being edited: its text, what it is called, the settings the
/// user changed and the sample title. A tab of the studio holds one.
class StudioDocument extends ChangeNotifier {
  StudioDocument({
    required String source,
    required this.label,
    this.file,
    this.bundled,
    this.link,
    String? saved,
    Map<String, int>? values,
    this.sampleTitle = defaultSampleTitle,
  }) : code = PresetCodeController(text: normalizeLines(source)),
       saved = normalizeLines(saved ?? source),
       values = values ?? {},
       savedValues = {...?values} {
    _lastText = code.text;
    code.addListener(_codeChanged);
  }

  /// The text in the editor, which the editor changes.
  final PresetCodeController code;

  /// The text as it was opened or last saved: while [text] differs, there is
  /// work that is kept nowhere else.
  String saved;

  /// What the document is called on the page, with its extension, until it
  /// has a name of its own.
  String label;

  /// The name it is saved under, once it has one.
  String? file;

  /// The file of the preset that comes with Amped which this began as, if it
  /// did.
  String? bundled;

  /// What the host knows the document by: the preset it is of, or the file
  /// it came from.
  Object? link;

  /// The settings the user changed, by control ID, and the title's switch.
  final Map<String, int> values;

  /// [values] as last saved.
  final Map<String, int> savedValues;

  String sampleTitle;

  String get text => code.text;

  /// The editor's own line ends.
  static String normalizeLines(String text) =>
      text.replaceAll("\r\n", "\n").replaceAll("\r", "\n");

  late String _lastText;

  /// Whether the text was changed since it was saved.
  bool get textChanged => text != saved;

  /// Whether the settings were changed since they were saved.
  bool get settingsChanged => !mapEquals(values, savedValues);

  /// What the document was called when it was last saved.
  String? savedFile;

  /// Whether the name was changed since it was saved.
  bool get nameChanged => file != savedFile;

  /// Whether the studio keeps the settings with the text: they are saved
  /// with a preset, but not with a draft in a browser.
  bool tracksSettings = false;

  /// Whether there is work that was not saved.
  bool get unsaved =>
      textChanged || (tracksSettings && (settingsChanged || nameChanged));

  /// What the preset is called: the `name:` in its code, as the list of
  /// presets has it, and otherwise what its file is called.
  String get title {
    final preset = RegExp(
      r"^name\s*:(.*)$",
      multiLine: true,
    ).firstMatch(text)?[1]?.trim();
    return preset == null || preset.isEmpty ? stem : preset;
  }

  /// What the file is called, without its extension: the name it was given,
  /// or else the preset's own.
  String get stem {
    var name = file;
    if (name == null) {
      final preset = RegExp(
        r"^name\s*:(.*)$",
        multiLine: true,
      ).firstMatch(text)?[1]?.trim();
      final slug = (preset ?? "preset")
          .toLowerCase()
          .replaceAll(RegExp("[^a-z0-9]+"), "_")
          .replaceAll(RegExp(r"^_+|_+$"), "");
      name = slug.isEmpty ? "preset" : slug;
    }
    final extension = Preset.extensionOf(name);
    return extension == null
        ? name
        : name.substring(0, name.length - extension.length - 1);
  }

  /// The extension of the file the document came from, or the usual one.
  String get extension => Preset.extensionOf(label) ?? Preset.extension;

  /// Names the file [typed], without an extension of the kind it already
  /// has. Returns whether that was a change.
  bool rename(String typed) {
    var name = typed.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), "").trim();
    final extension = Preset.extensionOf(name);
    if (extension != null) {
      name = name.substring(0, name.length - extension.length - 1).trim();
    }
    if (name.isEmpty || name == stem) return false;
    file = name;
    label = "$name.${this.extension}";
    notifyListeners();
    return true;
  }

  void _codeChanged() {
    if (text == _lastText) return;
    _lastText = text;
    notifyListeners();
  }

  /// Takes [text] as what is saved.
  void markSaved() {
    saved = text;
    savedValues
      ..clear()
      ..addAll(values);
    savedFile = file;
    notifyListeners();
  }

  /// Tells the listeners that something besides the text changed.
  void touch() => notifyListeners();

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }
}
