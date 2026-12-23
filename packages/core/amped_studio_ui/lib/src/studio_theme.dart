import "package:amped_theme/amped_theme.dart";
import "package:dockable_toolbar/dockable_toolbar.dart";
import "package:material_ui/material_ui.dart";

import "icons.dart";
import "tab_bar.dart";

/// The studios' design, over whatever theme the app has: the colors, type and
/// shapes of the visualizer studio, for Material's widgets and for dockable
/// toolbars and panels. Both studios are built inside one.
class StudioTheme extends StatelessWidget {
  const StudioTheme({required this.child, super.key});

  final Widget child;

  static const double radius = 9;

  /// Docked toolbars and panels have no outline; floating ones do, to stand
  /// apart from what is under them.
  static final DockableToolbarThemeData toolbars = DockableToolbarThemeData(
    frame: const DockableToolbarFrameThemeData(
      backgroundColor: AmpedColors.background,
    ),
    docked: const DockableToolbarDockedThemeData(
      borderRadius: BorderRadius.all(Radius.circular(radius)),
      padding: EdgeInsets.zero,
      spacing: 0,
      hideGripUntilHover: true,
    ),
    floating: const DockableToolbarFloatingThemeData(
      borderRadius: BorderRadius.all(Radius.circular(radius)),
      border: BorderSide(color: AmpedColors.overlayLine),
    ),
    panel: DockableToolbarPanelThemeData(
      titleStyle: AmpedText.rem(0.95, weight: FontWeight.w700, height: 1.2),
      iconColor: AmpedColors.muted,
      tabBuilder: (context, panel, selected) => Center(
        widthFactor: 1,
        child: StudioTabLabel(label: panel.title, chosen: selected),
      ),
      buttonBuilder: (context, button, label, onPressed) => IconButton(
        tooltip: label.isEmpty ? null : label,
        visualDensity: VisualDensity.compact,
        iconSize: 14,
        onPressed: onPressed,
        icon: StudioIconView(
          switch (button) {
            DockablePanelButton.collapse => StudioIcon.chevronDown,
            DockablePanelButton.expand => StudioIcon.expand,
            DockablePanelButton.close => StudioIcon.close,
          },
          size: 14,
          color: AmpedColors.muted,
        ),
      ),
    ),
  );

  static final ThemeData data = _data();

  static ThemeData _data() {
    const scheme = ColorScheme.dark(
      primary: AmpedColors.accentSoft,
      onPrimary: AmpedColors.background,
      primaryContainer: AmpedColors.controlOn,
      onPrimaryContainer: AmpedColors.text,
      secondary: AmpedColors.hot,
      onSecondary: AmpedColors.background,
      tertiary: AmpedColors.hot,
      onTertiary: AmpedColors.background,
      secondaryContainer: AmpedColors.controlHover,
      onSecondaryContainer: AmpedColors.text,
      surface: AmpedColors.background,
      onSurface: AmpedColors.text,
      onSurfaceVariant: AmpedColors.muted,
      surfaceContainerLow: AmpedColors.panel,
      surfaceContainer: AmpedColors.panel,
      surfaceContainerHigh: AmpedColors.dialog,
      surfaceContainerHighest: AmpedColors.dialog,
      error: AmpedColors.bad,
      onError: AmpedColors.onBad,
      outline: AmpedColors.controlLine,
      outlineVariant: AmpedColors.line,
    );
    final base = ampedTheme(scheme: scheme, palette: AmpedPalette.site);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
    );
    final small = AmpedText.button.copyWith(fontSize: 12.8);
    OutlineInputBorder field(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(radius),
      borderSide: BorderSide(color: color),
    );
    // A button rests, is pointed at or is switched on, as the studio's do.
    Color fill(Set<WidgetState> states, Color resting) =>
        states.contains(WidgetState.selected)
        ? AmpedColors.controlOn
        : states.contains(WidgetState.hovered)
        ? AmpedColors.controlHover
        : resting;
    BorderSide outline(Set<WidgetState> states, Color resting) => BorderSide(
      color:
          states.contains(WidgetState.selected) ||
              states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)
          ? AmpedColors.accentSoft
          : resting,
    );
    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        bodySmall: AmpedText.rem(0.8, color: AmpedColors.muted),
        bodyMedium: AmpedText.button,
        bodyLarge: AmpedText.button,
        labelSmall: AmpedText.rem(0.75, color: AmpedColors.muted),
        labelLarge: AmpedText.button.copyWith(fontWeight: FontWeight.w600),
        titleSmall: AmpedText.button.copyWith(fontWeight: FontWeight.w700),
        titleMedium: AmpedText.rem(1.05, weight: FontWeight.w700),
      ),
      iconTheme: const IconThemeData(color: AmpedColors.text, size: 18),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(shape),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? AmpedColors.muted.withValues(alpha: 0.45)
                : AmpedColors.text,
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
                ? AmpedColors.muted.withValues(alpha: 0.45)
                : AmpedColors.text,
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => fill(states, AmpedColors.control),
          ),
          side: WidgetStateProperty.resolveWith(
            (states) => outline(states, AmpedColors.controlLine),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        isDense: true,
        fillColor: AmpedColors.code,
        hintStyle: AmpedText.button.copyWith(color: AmpedColors.muted),
        border: field(AmpedColors.fieldLine),
        enabledBorder: field(AmpedColors.fieldLine),
        focusedBorder: field(AmpedColors.accentSoft),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AmpedColors.text,
        selectionColor: AmpedColors.selection,
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: const WidgetStatePropertyAll(AmpedColors.dialog),
          side: const WidgetStatePropertyAll(
            BorderSide(color: AmpedColors.overlayLine),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ),
      menuButtonTheme: MenuButtonThemeData(
        style: ButtonStyle(
          textStyle: const WidgetStatePropertyAll(AmpedText.button),
          foregroundColor: const WidgetStatePropertyAll(AmpedColors.text),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => fill(states, Colors.transparent),
          ),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3.5)),
        side: const BorderSide(color: AmpedColors.muted, width: 1.5),
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AmpedColors.accent
              : Colors.transparent,
        ),
        checkColor: const WidgetStatePropertyAll(Color(0xFFFFFFFF)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AmpedColors.accent,
      ),
      scrollbarTheme: const ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(AmpedColors.track),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: data,
    child: DockableToolbarTheme(data: toolbars, child: child),
  );
}
