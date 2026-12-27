import "package:amped_theme/amped_theme.dart";
import "package:dynamic_yaru/dynamic_yaru.dart";
import "package:material_ui/material_ui.dart";
import "package:yaru/theme.dart";

import "platform_look.dart";

/// The whole theme of a platform's look, in the colors of [app]: what gives
/// every widget that isn't drawn by the platform's own library its shape.
ThemeData platformTheme(PlatformLook look, ThemeData app) {
  final palette = app.extension<AmpedPalette>() ?? AmpedPalette.site;
  // Material's containers and on-colors have to agree with the accent, so the
  // whole scheme comes from it.
  final colors =
      ColorScheme.fromSeed(
        seedColor: palette.accent,
        brightness: app.brightness,
      ).copyWith(
        primary: palette.accent,
        onPrimary: Colors.white,
        // What a selected radio or checkbox row colors its words with.
        secondary: palette.accent,
        onSecondary: Colors.white,
        surface: palette.background,
        onSurface: palette.text,
        // What the lines under titles are written in.
        onSurfaceVariant: palette.muted,
        // Bars, headers and cards keep the app's surfaces, not grays.
        surfaceContainerLowest: app.colorScheme.surfaceContainerLowest,
        surfaceContainerLow: app.colorScheme.surfaceContainerLow,
        surfaceContainer: app.colorScheme.surfaceContainer,
        surfaceContainerHigh: app.colorScheme.surfaceContainerHigh,
        surfaceContainerHighest: app.colorScheme.surfaceContainerHighest,
        secondaryContainer: app.colorScheme.secondaryContainer,
        onSecondaryContainer: app.colorScheme.onSecondaryContainer,
      );
  final family = look.fontFamily;
  if (look == PlatformLook.yaru) {
    // A KDE or COSMIC desktop's own colors, where they are wanted and are as
    // light or dark as the app is.
    final system = platformSystemColors.value
        ? DynamicYaru.getTheme(fontFamily: family)
        : null;
    final desktop = system?.brightness == app.brightness ? system : null;
    final shown = desktop == null
        ? palette
        : palette.copyWith(
            background: desktop.scaffoldBackgroundColor,
            text: desktop.colorScheme.onSurface,
            dialog: desktop.scaffoldBackgroundColor,
            line: desktop.dividerColor,
          );
    final yaru =
        desktop ??
        (app.brightness == Brightness.dark
            ? createYaruDarkTheme(
                primaryColor: palette.accent,
                fontFamily: family,
              )
            : createYaruLightTheme(
                primaryColor: palette.accent,
                fontFamily: family,
              ));
    // Yaru's own menus are grays of its own: these are the app's, so that
    // they sit on it like its other surfaces.
    final menu = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: BorderSide(color: shown.line),
    );
    return yaru.copyWith(
      extensions: [shown],
      scaffoldBackgroundColor: shown.background,
      dialogTheme: yaru.dialogTheme.copyWith(
        constraints: app.dialogTheme.constraints,
      ),
      popupMenuTheme: yaru.popupMenuTheme.copyWith(
        color: shown.dialog,
        surfaceTintColor: Colors.transparent,
        shape: menu,
        menuPadding: const EdgeInsets.symmetric(vertical: 4),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(shown.dialog),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(menu),
        ),
      ),
    );
  }
  final base = ThemeData(
    brightness: app.brightness,
    colorScheme: colors,
    fontFamily: family,
    extensions: [palette],
    scaffoldBackgroundColor: palette.background,
    dividerColor: palette.line,
    dividerTheme: DividerThemeData(color: palette.line, space: 1),
    // The app's limits on how wide a dialog gets.
    dialogTheme: DialogThemeData(constraints: app.dialogTheme.constraints),
    listTileTheme: ListTileThemeData(selectedColor: palette.text),
  );
  if (look == PlatformLook.material) return base;

  final apple = look == PlatformLook.drawnGlass;
  final radius = BorderRadius.circular(apple ? 8 : 4);
  final shape = RoundedRectangleBorder(borderRadius: radius);
  final text = TextStyle(
    fontFamily: family,
    fontSize: 13,
    fontWeight: apple ? FontWeight.w500 : FontWeight.w400,
  );
  OutlineInputBorder field(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: color, width: width),
      );
  final button = ButtonStyle(
    shape: WidgetStatePropertyAll(apple ? const StadiumBorder() : shape),
    textStyle: WidgetStatePropertyAll(text),
    minimumSize: WidgetStatePropertyAll(Size(64, platformTouch ? 44 : 30)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 14),
    ),
  );
  return base.copyWith(
    splashFactory: NoSplash.splashFactory,
    // A flat bar: Apple's centers its title over a hairline.
    appBarTheme: base.appBarTheme.copyWith(
      centerTitle: apple,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: apple
          ? Border(bottom: BorderSide(color: palette.line, width: 0))
          : null,
    ),
    visualDensity: platformTouch
        ? VisualDensity.standard
        : VisualDensity.compact,
    hoverColor: palette.text.withValues(alpha: 0.05),
    highlightColor: Colors.transparent,
    filledButtonTheme: FilledButtonThemeData(style: button),
    outlinedButtonTheme: OutlinedButtonThemeData(style: button),
    textButtonTheme: TextButtonThemeData(style: button),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      elevation: 0,
      shape: apple ? const CircleBorder() : shape,
    ),
    listTileTheme: ListTileThemeData(
      dense: !platformTouch,
      shape: shape,
      selectedColor: palette.text,
      selectedTileColor: palette.accent.withValues(alpha: 0.18),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: palette.text.withValues(alpha: apple ? 0.06 : 0.04),
      border: field(palette.fieldLine),
      enabledBorder: field(apple ? Colors.transparent : palette.fieldLine),
      focusedBorder: field(palette.accent, 2),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: palette.dialog,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(apple ? 12 : 6),
        side: BorderSide(color: palette.line),
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(palette.dialog),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(apple ? 12 : 6),
            side: BorderSide(color: palette.line),
          ),
        ),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: palette.dialog,
        borderRadius: radius,
        border: Border.all(color: palette.line),
      ),
      textStyle: text.copyWith(color: palette.text),
    ),
    tabBarTheme: TabBarThemeData(
      labelStyle: text.copyWith(fontWeight: FontWeight.w600),
      unselectedLabelStyle: text,
      labelColor: palette.text,
      unselectedLabelColor: palette.muted,
      indicatorColor: palette.accent,
      dividerColor: Colors.transparent,
    ),
    chipTheme: ChipThemeData(shape: shape),
    sliderTheme: SliderThemeData(
      activeTrackColor: palette.accent,
      inactiveTrackColor: palette.track,
      thumbColor: apple ? Colors.white : palette.accent,
      trackHeight: 4,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: palette.accent,
      linearTrackColor: palette.track,
      borderRadius: BorderRadius.circular(2),
    ),
    snackBarTheme: SnackBarThemeData(
      shape: shape,
      behavior: SnackBarBehavior.floating,
    ),
  );
}
