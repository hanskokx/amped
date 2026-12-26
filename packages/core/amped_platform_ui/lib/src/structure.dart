/// The pieces a screen is built of. Every look draws them as Material does, so
/// the app asks here and a look that wants its own is given it in one place.
library;

import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:material_ui/material_ui.dart";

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
class PlatformInkWell extends InkWell {
  const PlatformInkWell({
    super.child,
    super.onTap,
    super.borderRadius,
    super.customBorder,
    super.mouseCursor,
    super.canRequestFocus,
    super.key,
  });
}

/// A spot that answers a press with a round of ink.
class PlatformInkResponse extends InkResponse {
  const PlatformInkResponse({
    super.child,
    super.onTap,
    super.radius,
    super.key,
  });
}

class PlatformTooltip extends Tooltip {
  const PlatformTooltip({super.message, super.child, super.key});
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

class PlatformScrollbar extends Scrollbar {
  const PlatformScrollbar({
    required super.child,
    super.controller,
    super.thumbVisibility,
    super.key,
  });
}

class PlatformRefreshIndicator extends RefreshIndicator {
  const PlatformRefreshIndicator({
    required super.child,
    required super.onRefresh,
    super.color,
    super.backgroundColor,
    super.notificationPredicate,
    super.key,
  });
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

class PlatformChip extends Chip {
  const PlatformChip({required super.label, super.avatar, super.key});
}

class PlatformFilterChip extends FilterChip {
  const PlatformFilterChip({
    required super.label,
    required super.onSelected,
    super.selected,
    super.key,
  });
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

/// The route to a page, arriving the look's way. Fluent's has its own; the
/// theme gives Material's route Apple's, Yaru's and Android's.
PageRoute<T> platformPageRoute<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool fullscreenDialog = false,
}) => PlatformLookScope.of(context) == PlatformLook.fluent
    ? fluent.FluentPageRoute<T>(
        builder: builder,
        fullscreenDialog: fullscreenDialog,
      )
    : MaterialPageRoute<T>(
        builder: builder,
        fullscreenDialog: fullscreenDialog,
      );
