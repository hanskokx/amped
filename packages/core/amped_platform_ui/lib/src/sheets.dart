import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:flutter/foundation.dart";
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";

import "platform_look.dart";

/// The look a sheet gets here: the platform's own, or the one picked in
/// [platformLookOverride].
PlatformLook get platformSheetLook =>
    platformLookOverride.value ??
    PlatformLook.forPlatform(defaultTargetPlatform);

/// A bottom sheet in the platform's look: drawn glass or Acrylic where
/// [platformSheetLook] is Apple's or Windows', and Material's sheet anywhere
/// else.
///
/// The content draws its own drag handle with [showDragHandle] false. A
/// [backgroundColor] and a [shape] are Material's alone, as glass and Acrylic
/// have a surface of their own.
Future<T?> showPlatformSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  bool showDragHandle = false,
  ShapeBorder? shape,
}) {
  if (platformSheetLook == PlatformLook.fluent) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (context) => PlatformLookScope(
        look: PlatformLook.fluent,
        child: fluent.Acrylic(
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showDragHandle) const _Handle(),
                Flexible(child: Builder(builder: builder)),
              ],
            ),
          ),
        ),
      ),
    );
  }
  if (platformSheetLook != PlatformLook.drawnGlass) {
    final look = PlatformLookScope.ofRoute(context);
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: showDragHandle,
      backgroundColor: backgroundColor,
      shape: shape,
      builder: look == PlatformLook.amped
          ? builder
          : (context) => PlatformLookScope(
              look: look,
              child: Builder(builder: builder),
            ),
    );
  }
  // Material's route, for its height, drag and dismissal, with a floating
  // glass card for its surface, as the dialogs have.
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    builder: (context) => PlatformLookScope(
      look: PlatformLook.drawnGlass,
      child: Builder(
        builder: (context) => Padding(
          padding: const EdgeInsets.all(8),
          // The glass and the panel on it share one shape, or both edges
          // show, as two sheets stacked.
          child: GlassContainer.card(
            useOwnLayer: true,
            // Standard quality draws no refraction: the panel reads as solid.
            quality: GlassQuality.premium,
            padding: EdgeInsets.zero,
            shape: const LiquidRoundedSuperellipse(borderRadius: _radius),
            clipBehavior: Clip.antiAlias,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showDragHandle) const _Handle(),
                  Flexible(child: Builder(builder: builder)),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The sheet's corners.
const double _radius = 34;

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 12),
    child: Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.onSurfaceVariant.withAlpha(128),
          borderRadius: BorderRadius.circular(2),
        ),
        child: const SizedBox(width: 36, height: 4),
      ),
    ),
  );
}
