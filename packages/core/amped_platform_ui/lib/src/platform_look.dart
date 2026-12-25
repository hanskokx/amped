import "package:amped_theme/amped_theme.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";
import "package:yaru/theme.dart";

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

/// Draws what is below it in the platform's look, or the one picked in
/// [platformLookOverride].
class PlatformLookPreview extends StatelessWidget {
  const PlatformLookPreview({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: platformLookOverride,
    builder: (context, look, _) => PlatformLookScope(
      look: look ?? PlatformLook.forPlatform(defaultTargetPlatform),
      child: child,
    ),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final accent = context.amped.accent;
    final family = look.fontFamily;
    final text = TextStyle(
      fontFamily: family,
      fontSize: 14,
      fontWeight: FontWeight.w500,
    );
    final themed = switch (look) {
      PlatformLook.amped => child,
      PlatformLook.material || PlatformLook.drawnGlass => Theme(
        data: theme.copyWith(
          textTheme: theme.textTheme.apply(fontFamily: family),
          filledButtonTheme: FilledButtonThemeData(
            style: ButtonStyle(textStyle: WidgetStatePropertyAll(text)),
          ),
          segmentedButtonTheme: SegmentedButtonThemeData(
            style: ButtonStyle(textStyle: WidgetStatePropertyAll(text)),
          ),
        ),
        child: child,
      ),
      // Fluent's widgets read their own strings, which the app doesn't load.
      PlatformLook.fluent => Localizations.override(
        context: context,
        delegates: const [fluent.FluentLocalizations.delegate],
        child: fluent.FluentTheme(
          data: fluent.FluentThemeData(
            brightness: brightness,
            accentColor: accent.toAccentColor(),
            fontFamily: family,
          ),
          child: child,
        ),
      ),
      PlatformLook.yaru => Theme(
        data: brightness == Brightness.dark
            ? createYaruDarkTheme(primaryColor: accent, fontFamily: family)
            : createYaruLightTheme(primaryColor: accent, fontFamily: family),
        child: child,
      ),
    };
    return _Look(
      look: look,
      child: DefaultTextStyle.merge(
        style: TextStyle(fontFamily: family),
        child: themed,
      ),
    );
  }
}

class _Look extends InheritedWidget {
  const _Look({required this.look, required super.child});

  final PlatformLook look;

  @override
  bool updateShouldNotify(_Look old) => look != old.look;
}
