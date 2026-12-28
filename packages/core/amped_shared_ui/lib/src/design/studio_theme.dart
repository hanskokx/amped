import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:dockable_toolbar/dockable_toolbar.dart";
import "package:material_ui/material_ui.dart";

import "icons.dart";
import "tab_bar.dart";

/// What a studio adds to the app's theme: the look of dockable toolbars and
/// panels. Under an app without the design's theme, as in a test, it brings
/// the dark one too. Both studios are built inside one.
class StudioTheme extends StatelessWidget {
  const StudioTheme({required this.child, super.key});

  final Widget child;

  static const double radius = ampedRadius;

  static final ThemeData _fallback = ampedThemeData(
    brightness: Brightness.dark,
    tint: AmpedColors.accent,
  );

  /// Docked toolbars and panels have no outline; floating ones do, to stand
  /// apart from what is under them.
  static DockableToolbarThemeData toolbarsOf(AmpedPalette palette) =>
      DockableToolbarThemeData(
        frame: DockableToolbarFrameThemeData(
          backgroundColor: palette.background,
        ),
        docked: const DockableToolbarDockedThemeData(
          borderRadius: BorderRadius.all(Radius.circular(radius)),
          padding: EdgeInsets.zero,
          spacing: 0,
          hideGripUntilHover: true,
        ),
        floating: DockableToolbarFloatingThemeData(
          borderRadius: const BorderRadius.all(Radius.circular(radius)),
          border: BorderSide(color: palette.overlayLine),
        ),
        panel: DockableToolbarPanelThemeData(
          titleStyle: AmpedText.rem(
            0.95,
            weight: FontWeight.w700,
            height: 1.2,
            color: palette.text,
          ),
          iconColor: palette.muted,
          tabBuilder: (context, panel, selected) => Center(
            widthFactor: 1,
            child: StudioTabLabel(label: panel.title, chosen: selected),
          ),
          buttonBuilder: (context, button, label, onPressed) =>
              PlatformIconButton(
                tooltip: label.isEmpty ? null : label,
                visualDensity: VisualDensity.compact,
                iconSize: 14,
                onPressed: onPressed,
                // A collapsed panel's chevron points at it, turned on its side.
                icon: RotatedBox(
                  quarterTurns: button == DockablePanelButton.expand ? 3 : 0,
                  child: StudioIconView(
                    button == DockablePanelButton.close
                        ? StudioIcon.close
                        : StudioIcon.chevronDown,
                    size: 14,
                    color: palette.muted,
                  ),
                ),
              ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final styled = theme.extension<AmpedPalette>() == null ? _fallback : theme;
    // platform-widget: allowed (only the palette is swapped, below the platform look)
    return Theme(
      data: styled,
      child: StudioBrightness(
        child: Builder(
          builder: (context) {
            final own = Theme.of(context);
            return PlatformTheme(
              data: own,
              child: DockableToolbarTheme(
                data: toolbarsOf(own.extension<AmpedPalette>()!),
                child: child,
              ),
            );
          },
        ),
      ),
    );
  }
}
