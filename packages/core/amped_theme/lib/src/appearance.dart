import "package:amped_storage/amped_storage.dart";
import "package:arcane_framework/arcane_framework.dart";
import "package:material_ui/material_ui.dart";

import "app_theme.dart";
import "colors.dart";

/// The colors the app can be tinted.
enum AmpedTint {
  violet(AmpedColors.accent),
  blue(Color(0xFF3B82F6)),
  teal(Color(0xFF14AAA0)),
  green(Color(0xFF3CAA5A)),
  amber(Color(0xFFEBA51E)),
  orange(Color(0xFFF07828)),
  red(Color(0xFFE6414B)),
  pink(Color(0xFFE14BA5)),
  graphite(Color(0xFF7D7D87)),

  /// The current skin's accent.
  skin(null);

  const AmpedTint(this.color);

  /// The tint's own color; null for [skin], whose color is the skin's.
  final Color? color;
}

/// How the app looks: light, dark or the system's choice, and its tint. It
/// saves both and hands the themes they make to Arcane's theme service, which
/// every window reads them from.
class AppearanceService extends ArcaneService {
  AppearanceService(this._store)
    : _mode =
          ThemeMode.values.asNameMap()[_store.getString(modeKey)] ??
          ThemeMode.system,
      _tint =
          AmpedTint.values.asNameMap()[_store.getString(tintKey)] ??
          AmpedTint.violet {
    _applyThemes();
  }

  static const String modeKey = "amped.themeMode";
  static const String tintKey = "amped.themeTint";

  final KeyValueStore _store;
  ThemeMode _mode;
  AmpedTint _tint;
  Color? _skinAccent;
  Color? _skinText;

  ThemeMode get mode => _mode;
  AmpedTint get tint => _tint;

  /// The color the themes are made in.
  Color get color => _tint.color ?? _skinColor;

  /// The color the themes write text in: the skin's under [AmpedTint.skin],
  /// else null for the style's own.
  Color? get textColor => _tint == AmpedTint.skin ? _skinText : null;

  /// The color the skin highlights with: its text color, as its lists and tabs
  /// do, else its accent, else violet. A black, white or gray one has no hue
  /// to tint with.
  Color get _skinColor {
    for (final color in [_skinText, _skinAccent]) {
      if (color != null && HSLColor.fromColor(color).saturation >= 0.15) {
        return color.withAlpha(255);
      }
    }
    return AmpedColors.accent;
  }

  void setMode(ThemeMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    _store.setString(modeKey, mode.name).ignore();
    applyMode();
    notifyListeners();
  }

  void setTint(AmpedTint tint) {
    if (tint == _tint) return;
    final before = (color, textColor);
    _tint = tint;
    _store.setString(tintKey, tint.name).ignore();
    if ((color, textColor) != before) _applyThemes();
    notifyListeners();
  }

  /// What the current skin's accent and text color are, each null when it has
  /// none.
  void setSkinColors({Color? accent, Color? text}) {
    if (accent == _skinAccent && text == _skinText) return;
    final before = (color, textColor);
    _skinAccent = accent;
    _skinText = text;
    if ((color, textColor) == before) return;
    _applyThemes();
    notifyListeners();
  }

  /// Tells Arcane's theme service the saved mode. `ArcaneApp` starts out
  /// following the system, so this has to run once it is up.
  void applyMode() => Arcane.theme.switchTheme(themeMode: _mode);

  void _applyThemes() {
    Arcane.theme
      ..setLightTheme(
        ampedThemeData(
          brightness: Brightness.light,
          tint: color,
          text: textColor,
        ),
      )
      ..setDarkTheme(
        ampedThemeData(
          brightness: Brightness.dark,
          tint: color,
          text: textColor,
        ),
      );
  }
}
