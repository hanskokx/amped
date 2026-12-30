/// The pieces a screen is built of. Every look draws them as Material does, so
/// the app asks here and a look that wants its own is given it in one place.
library;

import "package:cupertino_ui/cupertino_ui.dart" hide RefreshCallback;
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:material_ui/material_ui.dart";

import "logged.dart";
import "platform_look.dart";

/// The app at the root of a window.
class PlatformApp extends MaterialApp {
  const PlatformApp({
    super.title,
    super.home,
    super.builder,
    super.theme,
    super.darkTheme,
    super.themeMode,
    super.locale,
    super.localizationsDelegates,
    super.supportedLocales,
    super.navigatorKey,
    super.scaffoldMessengerKey,
    super.debugShowCheckedModeBanner,
    super.key,
  });
}

/// A screen.
class PlatformScaffold extends Scaffold {
  const PlatformScaffold({
    super.appBar,
    super.body,
    super.floatingActionButton,
    super.floatingActionButtonLocation,
    super.backgroundColor,
    super.resizeToAvoidBottomInset,
    super.extendBodyBehindAppBar,
    super.key,
  });
}

/// The bar at the top of a screen.
class PlatformAppBar extends AppBar {
  PlatformAppBar({
    super.title,
    super.bottom,
    super.backgroundColor,
    super.elevation,
    super.scrolledUnderElevation,
    super.key,
  });
}

/// A surface that ink draws on. It holds a [Material] rather than being one, as
/// Flutter looks ancestors up by their exact type.
class PlatformMaterial extends StatelessWidget {
  const PlatformMaterial({
    this.child,
    this.type = MaterialType.canvas,
    this.color,
    this.elevation = 0,
    this.textStyle,
    this.shape,
    this.borderRadius,
    this.clipBehavior = Clip.none,
    super.key,
  });

  final Widget? child;
  final MaterialType type;
  final Color? color;
  final double elevation;
  final TextStyle? textStyle;
  final ShapeBorder? shape;
  final BorderRadiusGeometry? borderRadius;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) => Material(
    type: type,
    color: color,
    elevation: elevation,
    textStyle: textStyle,
    shape: shape,
    borderRadius: borderRadius,
    clipBehavior: clipBehavior,
    child: child,
  );
}

/// A rectangle that answers a press with ink.
class PlatformInkWell extends StatelessWidget {
  /// Takes what [InkWell] takes, of what the app uses.
  const PlatformInkWell({
    this.child,
    this.onTap,
    this.borderRadius,
    this.customBorder,
    this.mouseCursor,
    this.canRequestFocus = true,
    this.hoverColor,
    this.logName,
    super.key,
  });

  /// What is drawn on the ink.
  final Widget? child;

  /// What a tap does; with null it answers none.
  final VoidCallback? onTap;

  /// The corners the ink keeps to.
  final BorderRadius? borderRadius;

  /// The shape the ink keeps to.
  final ShapeBorder? customBorder;

  /// The pointer over it.
  final MouseCursor? mouseCursor;

  /// Whether the keyboard can reach it.
  final bool canRequestFocus;

  /// Its color under the pointer.
  final Color? hoverColor;

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: Logged.tap(logName, onTap),
    borderRadius: borderRadius,
    customBorder: customBorder,
    mouseCursor: mouseCursor,
    canRequestFocus: canRequestFocus,
    hoverColor: hoverColor,
    child: child,
  );
}

/// A spot that answers a press with a round of ink.
class PlatformInkResponse extends StatelessWidget {
  /// Takes what [InkResponse] takes, of what the app uses.
  const PlatformInkResponse({
    this.child,
    this.onTap,
    this.radius,
    this.logName,
    super.key,
  });

  /// What is drawn on the ink.
  final Widget? child;

  /// What a tap does; with null it answers none.
  final VoidCallback? onTap;

  /// How far the round of ink spreads.
  final double? radius;

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;

  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: Logged.tap(logName, onTap),
    radius: radius,
    child: child,
  );
}

class PlatformTooltip extends StatelessWidget {
  const PlatformTooltip({required this.message, this.child, super.key});

  /// Nothing shows when this is empty.
  final String message;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    if (look == PlatformLook.fluent) {
      return message.isEmpty
          ? child ?? const SizedBox.shrink()
          : fluent.Tooltip(message: message, child: child);
    }
    if (look != PlatformLook.drawnGlass) {
      return Tooltip(message: message, child: child);
    }
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: message,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: scheme.outlineVariant, width: 0.5),
      ),
      textStyle: TextStyle(fontSize: 11, color: scheme.onSurface),
      child: child,
    );
  }
}

class PlatformSelectableText extends SelectableText {
  const PlatformSelectableText(
    super.data, {
    super.style,
    super.textAlign,
    super.key,
  });
}

class PlatformSelectionArea extends SelectionArea {
  const PlatformSelectionArea({required super.child, super.key});
}

class PlatformScrollbar extends StatelessWidget {
  const PlatformScrollbar({
    required this.child,
    this.controller,
    this.thumbVisibility,
    super.key,
  });

  final Widget child;
  final ScrollController? controller;
  final bool? thumbVisibility;

  @override
  Widget build(BuildContext context) => switch (PlatformLookScope.of(context)) {
    PlatformLook.fluent => fluent.Scrollbar(
      controller: controller,
      thumbVisibility: thumbVisibility,
      child: child,
    ),
    PlatformLook.drawnGlass => CupertinoScrollbar(
      controller: controller,
      thumbVisibility: thumbVisibility,
      child: child,
    ),
    _ => Scrollbar(
      controller: controller,
      thumbVisibility: thumbVisibility,
      child: child,
    ),
  };
}

/// Pull to refresh, with Apple's spinner on its platforms.
class PlatformRefreshIndicator extends StatelessWidget {
  const PlatformRefreshIndicator({
    required this.child,
    required this.onRefresh,
    this.color,
    this.backgroundColor,
    this.notificationPredicate = defaultScrollNotificationPredicate,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final Widget child;
  final RefreshCallback onRefresh;
  final Color? color;
  final Color? backgroundColor;
  final ScrollNotificationPredicate notificationPredicate;

  /// [onRefresh], logged.
  Future<void> _refresh() {
    late final Future<void> done;
    Logged.tap(logName, () => done = onRefresh())!();
    return done;
  }

  @override
  Widget build(BuildContext context) =>
      PlatformLookScope.of(context) == PlatformLook.drawnGlass
      ? RefreshIndicator.adaptive(
          onRefresh: _refresh,
          color: color,
          backgroundColor: backgroundColor,
          notificationPredicate: notificationPredicate,
          child: child,
        )
      : RefreshIndicator(
          onRefresh: _refresh,
          color: color,
          backgroundColor: backgroundColor,
          notificationPredicate: notificationPredicate,
          child: child,
        );
}

class PlatformTheme extends Theme {
  const PlatformTheme({required super.data, required super.child, super.key});
}

/// A [SliderTheme] is found by its exact type, so this holds one.
class PlatformSliderTheme extends StatelessWidget {
  const PlatformSliderTheme({
    required this.data,
    required this.child,
    super.key,
  });

  final SliderThemeData data;
  final Widget child;

  @override
  Widget build(BuildContext context) => SliderTheme(data: data, child: child);
}

/// A [TextSelectionTheme] is found by its exact type, so this holds one.
class PlatformTextSelectionTheme extends StatelessWidget {
  const PlatformTextSelectionTheme({
    required this.data,
    required this.child,
    super.key,
  });

  final TextSelectionThemeData data;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      TextSelectionTheme(data: data, child: child);
}

/// A label that states something.
class PlatformChip extends StatelessWidget {
  const PlatformChip({required this.label, this.avatar, super.key});

  final Widget label;
  final Widget? avatar;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    if (look != PlatformLook.fluent && look != PlatformLook.drawnGlass) {
      return Chip(label: label, avatar: avatar);
    }
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(
          look == PlatformLook.fluent ? 4 : 100,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            ?avatar,
            Flexible(child: label),
          ],
        ),
      ),
    );
  }
}

/// A choice that is on or off.
class PlatformFilterChip extends StatelessWidget {
  const PlatformFilterChip({
    required this.label,
    required this.onSelected,
    this.selected = false,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final Widget label;
  final ValueChanged<bool>? onSelected;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final changed = Logged.change(logName, onSelected);
    switch (PlatformLookScope.of(context)) {
      case PlatformLook.fluent:
        return fluent.ToggleButton(
          checked: selected,
          onChanged: changed,
          child: label,
        );
      case PlatformLook.drawnGlass:
        final accent = Theme.of(context).colorScheme.primary;
        return CupertinoButton(
          sizeStyle: CupertinoButtonSize.small,
          color: accent.withValues(alpha: selected ? 0.35 : 0.1),
          onPressed: changed == null ? null : () => changed(!selected),
          child: label,
        );
      case _:
        return FilterChip(
          label: label,
          selected: selected,
          onSelected: changed,
        );
    }
  }
}

class PlatformCircleAvatar extends CircleAvatar {
  const PlatformCircleAvatar({
    super.child,
    super.radius,
    super.backgroundColor,
    super.foregroundColor,
    super.key,
  });
}

class PlatformInputDecorator extends InputDecorator {
  const PlatformInputDecorator({
    required super.decoration,
    super.child,
    super.key,
  });
}

class PlatformAnimatedIcon extends AnimatedIcon {
  const PlatformAnimatedIcon({
    required super.icon,
    required super.progress,
    super.color,
    super.size,
    super.key,
  });
}

// Fluent's route reads its theme from where the navigator is, so it can't be
// used under a navigator that has no Fluent theme above it.
bool _fluentAbove(BuildContext context) {
  final navigator = Navigator.maybeOf(context);
  return navigator != null &&
      fluent.FluentTheme.maybeOf(navigator.context) != null;
}

/// The route to a page, arriving the look's way. Fluent's has its own; the
/// theme gives Material's route Apple's, Yaru's and Android's.
PageRoute<T> platformPageRoute<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool fullscreenDialog = false,
}) =>
    PlatformLookScope.of(context) == PlatformLook.fluent &&
        _fluentAbove(context)
    ? fluent.FluentPageRoute<T>(
        builder: builder,
        fullscreenDialog: fullscreenDialog,
      )
    : MaterialPageRoute<T>(
        builder: builder,
        fullscreenDialog: fullscreenDialog,
      );
