import "package:material_ui/material_ui.dart";

import "palette.dart";
import "text.dart";
import "theme.dart";

/// The corner radius of the style's buttons, fields, toolbars and panels.
const double ampedRadius = 9;

/// The app's Material theme: the studios' design for Material's widgets, in
/// [brightness] and the hue of [tint], with a skin's [text] color if it has
/// one.
ThemeData ampedThemeData({
  required Brightness brightness,
  required Color tint,
  Color? text,
}) => _data(AmpedPalette.tinted(brightness, tint, text: text));

ThemeData _data(AmpedPalette p) {
  final scheme = ColorScheme(
    brightness: p.brightness,
    primary: p.accentSoft,
    onPrimary: p.background,
    primaryContainer: Color.alphaBlend(p.controlOn, p.background),
    onPrimaryContainer: p.text,
    secondary: p.hot,
    onSecondary: p.background,
    tertiary: p.hot,
    onTertiary: p.background,
    secondaryContainer: p.controlHover,
    onSecondaryContainer: p.text,
    surface: p.background,
    onSurface: p.text,
    onSurfaceVariant: p.muted,
    surfaceContainerLow: p.panel,
    surfaceContainer: p.panel,
    surfaceContainerHigh: p.dialog,
    surfaceContainerHighest: p.dialog,
    error: p.bad,
    onError: p.onBad,
    outline: p.controlLine,
    outlineVariant: p.line,
  );
  final base = ampedTheme(scheme: scheme, palette: p);
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(ampedRadius),
  );
  final small = AmpedText.button.copyWith(fontSize: 12.8);
  OutlineInputBorder field(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(ampedRadius),
    borderSide: BorderSide(color: color),
  );
  // A button rests, is pointed at or is switched on, as the studio's do.
  Color fill(Set<WidgetState> states, Color resting) =>
      states.contains(WidgetState.selected)
      ? p.controlOn
      : states.contains(WidgetState.hovered)
      ? p.controlHover
      : resting;
  BorderSide outline(Set<WidgetState> states, Color resting) => BorderSide(
    color:
        states.contains(WidgetState.selected) ||
            states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.focused)
        ? p.accentSoft
        : resting,
  );
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      bodySmall: AmpedText.rem(0.8, color: p.muted),
      bodyMedium: AmpedText.button.copyWith(color: p.text),
      bodyLarge: AmpedText.button.copyWith(color: p.text),
      labelSmall: AmpedText.rem(0.75, color: p.muted),
      labelLarge: AmpedText.button.copyWith(
        color: p.text,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: AmpedText.button.copyWith(
        color: p.text,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: AmpedText.rem(
        1.05,
        color: p.text,
        weight: FontWeight.w700,
      ),
    ),
    iconTheme: IconThemeData(color: p.text, size: 18),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(shape),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? p.muted.withValues(alpha: 0.45)
              : p.text,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => fill(states, Colors.transparent),
        ),
        side: WidgetStateProperty.resolveWith(
          (states) => outline(states, Colors.transparent),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(shape),
        textStyle: WidgetStatePropertyAll(small),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 10),
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? p.muted.withValues(alpha: 0.45)
              : p.text,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => fill(states, p.control),
        ),
        side: WidgetStateProperty.resolveWith(
          (states) => outline(states, p.controlLine),
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      isDense: true,
      fillColor: p.code,
      hintStyle: AmpedText.button.copyWith(color: p.muted),
      border: field(p.fieldLine),
      enabledBorder: field(p.fieldLine),
      focusedBorder: field(p.accentSoft),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.text,
      selectionColor: p.selection,
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(p.dialog),
        side: WidgetStatePropertyAll(
          BorderSide(color: p.overlayLine),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    ),
    menuButtonTheme: MenuButtonThemeData(
      style: ButtonStyle(
        textStyle: WidgetStatePropertyAll(
          AmpedText.button.copyWith(color: p.text),
        ),
        foregroundColor: WidgetStatePropertyAll(p.text),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => fill(states, Colors.transparent),
        ),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3.5)),
      side: BorderSide(color: p.muted, width: 1.5),
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? p.accent
            : Colors.transparent,
      ),
      checkColor: const WidgetStatePropertyAll(Color(0xFFFFFFFF)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.accent,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(p.track),
    ),
  );
}
