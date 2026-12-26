import "package:material_ui/material_ui.dart";

import "palette.dart";
import "text.dart";

/// The Material theme of the app's own windows, in the style of the website:
/// Inter type, outlined cards, rounded controls on tinted fills. [scheme]
/// has the colors the app chose; [palette] the shades the style needs
/// beside them.
ThemeData ampedTheme({
  required ColorScheme scheme,
  required AmpedPalette palette,
}) {
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(8),
    side: BorderSide(color: palette.controlLine),
  );
  final base = ThemeData(
    brightness: scheme.brightness,
    extensions: [palette],
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.background,
    fontFamily: AmpedText.family,
    package: AmpedText.package,
    dividerColor: palette.line,
    dividerTheme: DividerThemeData(color: palette.line, space: 1),
  );
  return base.copyWith(
    cardTheme: CardThemeData(
      color: palette.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: palette.line),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.dialog,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: palette.overlayLine),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: palette.dialog,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: palette.overlayLine),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style:
          OutlinedButton.styleFrom(
            backgroundColor: palette.control,
            foregroundColor: palette.text,
            shape: shape,
            side: BorderSide(color: palette.controlLine),
            textStyle: AmpedText.button,
          ).copyWith(
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.hovered)
                  ? palette.controlHover
                  : palette.control,
            ),
          ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: palette.accent,
        foregroundColor: scheme.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: AmpedText.button.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: palette.accentSoft,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: AmpedText.button,
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: palette.control,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: palette.fieldLine),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: palette.fieldLine),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: palette.accent),
      ),
    ),
    listTileTheme: ListTileThemeData(
      selectedTileColor: palette.controlOn,
      selectedColor: palette.text,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: palette.accent,
      inactiveTrackColor: palette.track,
      thumbColor: palette.accentSoft,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: palette.dialog,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: palette.overlayLine),
      ),
      textStyle: AmpedText.rem(0.85, color: palette.text),
    ),
  );
}
