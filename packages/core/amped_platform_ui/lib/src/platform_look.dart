import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:flutter/foundation.dart";
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";

import "theme.dart";

/// Which design library draws the controls, and with which font and icons.
enum PlatformLook {
  /// Amped's own, as the app is today.
  amped,
  material,
  drawnGlass,
  fluent,
  yaru;

  /// The look a platform gets unless a [PlatformLookScope] says otherwise.
  static PlatformLook forPlatform(TargetPlatform platform) =>
      switch (platform) {
        TargetPlatform.iOS || TargetPlatform.macOS => drawnGlass,
        TargetPlatform.android || TargetPlatform.fuchsia => material,
        TargetPlatform.windows => PlatformLook.fluent,
        TargetPlatform.linux => PlatformLook.yaru,
      };

  /// The platform's own font; null keeps the app's.
  String? get fontFamily => switch (this) {
    amped => null,
    material => "packages/amped_platform_ui/Roboto",
    drawnGlass =>
      defaultTargetPlatform == TargetPlatform.iOS
          ? "CupertinoSystemText"
          : ".AppleSystemUIFont",
    PlatformLook.fluent => "Segoe UI",
    PlatformLook.yaru => "packages/yaru/Ubuntu",
  };
}

/// A look picked over the platform's own, to preview another one.
final ValueNotifier<PlatformLook?> platformLookOverride = ValueNotifier(null);

/// Whether a finger works the controls, so they need its room.
bool get platformTouch =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.android;

/// Whether the Linux look takes the desktop's own colors, where it has a
/// theme file to read them from (KDE and COSMIC).
final ValueNotifier<bool> platformSystemColors = ValueNotifier(false);

/// Draws what is below it in the platform's look, or the one picked in
/// [platformLookOverride]. Below a scope that already draws that look it adds
/// nothing: a sheet or dialog takes a copy of every theme between the widget
/// that opens it and the navigator, and a theme of its own here would keep the
/// open one light or dark as it was.
class PlatformLookPreview extends StatelessWidget {
  const PlatformLookPreview({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([platformLookOverride, platformSystemColors]),
    builder: (context, _) {
      final look =
          platformLookOverride.value ??
          PlatformLook.forPlatform(defaultTargetPlatform);
      if (PlatformLookScope.of(context) == look) return child;
      return PlatformLookScope(look: look, child: child);
    },
  );
}

/// Draws the controls below it in [look], whatever the platform is, with the
/// design library's theme made from the app's accent and the platform's font.
class PlatformLookScope extends StatelessWidget {
  const PlatformLookScope({
    required this.look,
    required this.child,
    super.key,
  });

  final PlatformLook look;
  final Widget child;

  static PlatformLook of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Look>()?.look ??
      PlatformLook.amped;

  /// The look of a route opened from [context]. A screen that keeps the app's
  /// look inside the platform's, such as a skinned one, opens its dialogs and
  /// sheets in the platform's.
  static PlatformLook ofRoute(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Look>()?.route ??
      PlatformLook.amped;

  @override
  Widget build(BuildContext context) {
    final outer = context.dependOnInheritedWidgetOfExactType<_Look>();
    // A scope inside another starts from the app's theme, not the outer look.
    final app = outer?.app ?? Theme.of(context);
    if (look == PlatformLook.amped) {
      return _Look(
        look: look,
        route: outer?.route ?? look,
        app: app,
        child: outer == null ? child : Theme(data: app, child: child),
      );
    }
    final theme = platformTheme(look, app);
    final family = look.fontFamily;
    Widget themed = Theme(
      data: theme,
      child: DefaultTextStyle.merge(
        style: TextStyle(fontFamily: family),
        child: child,
      ),
    );
    if (look == PlatformLook.drawnGlass) {
      // Without this the glass follows the system's light or dark, not the
      // app's.
      // TODO(hanskokx): Follow Apple's transparency slider, see "Known gaps in
      // the look" in docs/app-layer.md.
      themed = GlassTheme(
        data: GlassThemeData(brightness: app.brightness),
        child: themed,
      );
    }
    if (look == PlatformLook.fluent) {
      // Fluent's widgets read their own strings, which the app doesn't load.
      themed = Localizations.override(
        context: context,
        delegates: const [fluent.FluentLocalizations.delegate],
        child: fluent.FluentTheme(
          data: fluent.FluentThemeData(
            brightness: app.brightness,
            accentColor: app.colorScheme.primary.toAccentColor(),
            fontFamily: family,
          ),
          child: themed,
        ),
      );
    }
    return _Look(look: look, route: look, app: app, child: themed);
  }
}

class _Look extends InheritedWidget {
  const _Look({
    required this.look,
    required this.route,
    required this.app,
    required super.child,
  });

  final PlatformLook look;
  final PlatformLook route;
  final ThemeData app;

  @override
  bool updateShouldNotify(_Look old) =>
      look != old.look || route != old.route || app != old.app;
}
