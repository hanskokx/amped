import "dart:convert";

import "package:amped_storage/amped_storage.dart";
import "package:material_ui/material_ui.dart";

import "app_theme.dart";
import "editor_theme.dart";
import "palette.dart";
import "theme_import.dart";

/// How the studios look: their brightness, and the code editor's theme for
/// each brightness.
class StudioSettings extends ChangeNotifier {
  StudioSettings(this._store) {
    if (!_licensed) EditorTheme.addLicenses();
    _licensed = true;
  }

  static bool _licensed = false;

  /// The app's settings, which the studios read; null where there are none,
  /// which is Amped's look.
  static StudioSettings? shared;

  static const String brightnessKey = "amped.studio.brightness";
  static const String lightThemeKey = "amped.studio.lightTheme";
  static const String darkThemeKey = "amped.studio.darkTheme";

  final KeyValueStore _store;

  /// [ThemeMode.system] is the app's own.
  ThemeMode get brightness =>
      ThemeMode.values.asNameMap()[_store.getString(brightnessKey)] ??
      ThemeMode.system;

  static const String importedKey = "amped.studio.themes";

  /// Why the last import did not work, until the next one.
  ThemeImportProblem? get importProblem => _importProblem;
  ThemeImportProblem? _importProblem;

  /// The themes brought in from files.
  List<EditorTheme> get imported => _imported ??= [
    for (final saved in _saved)
      parseEditorTheme(
        saved["source"]!,
        id: saved["id"]!,
        fallbackName: saved["name"]!,
      ),
  ];
  List<EditorTheme>? _imported;

  List<Map<String, String>> get _saved => [
    for (final entry in _store.getStringList(importedKey) ?? const <String>[])
      (jsonDecode(entry) as Map).cast<String, String>(),
  ];

  /// Keeps the theme in [source], and chooses it for its brightness.
  Future<void> importTheme(
    String source, {
    required String fallbackName,
  }) async {
    final saved = _saved;
    var number = 1;
    while (saved.any((entry) => entry["id"] == "imported-$number")) {
      number++;
    }
    final id = "imported-$number";
    final EditorTheme theme;
    try {
      theme = parseEditorTheme(source, id: id, fallbackName: fallbackName);
    } on ThemeImportException catch (error) {
      _importProblem = error.problem;
      return notifyListeners();
    }
    _importProblem = null;
    await _keep([
      ...saved,
      {"id": id, "name": fallbackName, "source": source},
    ]);
    await setTheme(theme.brightness, id);
  }

  Future<void> removeTheme(String id) async {
    await _keep([
      for (final entry in _saved)
        if (entry["id"] != id) entry,
    ]);
    notifyListeners();
  }

  Future<void> _keep(List<Map<String, String>> themes) async {
    await _store.setStringList(importedKey, [
      for (final theme in themes) jsonEncode(theme),
    ]);
    _imported = null;
  }

  /// The themes there are of [brightness], besides Amped's own.
  List<EditorTheme> themes(Brightness brightness) => [
    for (final theme in [...EditorTheme.builtIn, ...imported])
      if (theme.brightness == brightness) theme,
  ];

  /// The id of the theme chosen for [brightness].
  String themeId(Brightness brightness) =>
      themeFor(brightness)?.id ?? EditorTheme.amped;

  /// The theme for [brightness], or null for Amped's own.
  EditorTheme? themeFor(Brightness brightness) {
    final id = _store.getString(_key(brightness));
    return themes(brightness).where((theme) => theme.id == id).firstOrNull;
  }

  Future<void> setBrightness(ThemeMode mode) => _set(brightnessKey, mode.name);

  Future<void> setTheme(Brightness brightness, String id) =>
      _set(_key(brightness), id);

  static String _key(Brightness brightness) =>
      brightness == Brightness.dark ? darkThemeKey : lightThemeKey;

  Future<void> _set(String key, String value) async {
    await _store.setString(key, value);
    notifyListeners();
  }
}

/// Gives what is under it the editor's chosen theme, by the brightness around
/// it.
class EditorThemeScope extends StatelessWidget {
  const EditorThemeScope({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final settings = StudioSettings.shared;
    if (settings == null) return child;
    return ListenableBuilder(
      listenable: settings,
      child: child,
      builder: (context, child) {
        final theme = Theme.of(context);
        final base = AmpedPalette.of(context);
        final chosen = settings.themeFor(base.brightness);
        // The same widgets with and without a theme, so the editor keeps
        // what it holds when one is picked.
        // platform-widget: allowed (only the palette is swapped, below the platform look)
        return Theme(
          data: theme.copyWith(
            extensions: [
              ...theme.extensions.values.where((e) => e is! AmpedPalette),
              chosen?.apply(base) ?? base,
            ],
          ),
          child: child!,
        );
      },
    );
  }
}

/// Gives what is under it the studios' brightness, in the app's tint.
class StudioBrightness extends StatelessWidget {
  const StudioBrightness({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final settings = StudioSettings.shared;
    if (settings == null) return child;
    return ListenableBuilder(
      listenable: settings,
      child: child,
      builder: (context, child) {
        final theme = Theme.of(context);
        final palette = AmpedPalette.of(context);
        final wanted = switch (settings.brightness) {
          ThemeMode.system => palette.brightness,
          ThemeMode.light => Brightness.light,
          ThemeMode.dark => Brightness.dark,
        };
        // platform-widget: allowed (only the palette is swapped, below the platform look)
        return Theme(
          data: wanted == palette.brightness
              ? theme
              : ampedThemeData(brightness: wanted, tint: palette.accent),
          child: child!,
        );
      },
    );
  }
}
