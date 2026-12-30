import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";

import "logged.dart";
import "platform_look.dart";
import "sheets.dart";

/// A passing message at the bottom, to show with a [ScaffoldMessengerState]:
/// Material's bar on Android, a floating glass capsule on iOS and macOS, and a
/// card in the manner of the platform on Windows and Linux.
///
/// The action is logged as [actionLogName].
///
/// [width] is the widest a floating one gets; null spans the screen. With the
/// colors of an [error], it is a bar in them that stays until closed.
SnackBar platformSnackBar(
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  String? actionLogName,
  Duration duration = const Duration(seconds: 4),
  double? width,
  ColorScheme? error,
}) {
  if (error != null) {
    // What went wrong stays, in the error's colors, until it is closed.
    return SnackBar(
      content: Text(message, style: TextStyle(color: error.onErrorContainer)),
      backgroundColor: error.errorContainer,
      closeIconColor: error.onErrorContainer,
      showCloseIcon: true,
      persist: true,
      behavior: SnackBarBehavior.floating,
      width: width,
    );
  }
  final look = platformSheetLook;
  final action = actionLabel != null && onAction != null
      ? SnackBarAction(
          label: actionLabel,
          onPressed: Logged.tap(actionLogName, onAction)!,
        )
      : null;
  if (look == PlatformLook.amped || look == PlatformLook.material) {
    return SnackBar(
      content: Text(message),
      action: action,
      duration: duration,
      behavior: width == null ? null : SnackBarBehavior.floating,
      width: width,
    );
  }
  return SnackBar(
    content: PlatformLookScope(
      look: look,
      child: _FloatingMessage(message, look: look, action: action),
    ),
    duration: duration,
    behavior: SnackBarBehavior.floating,
    width: width,
    padding: EdgeInsets.zero,
    backgroundColor: Colors.transparent,
    elevation: 0,
  );
}

class _FloatingMessage extends StatelessWidget {
  const _FloatingMessage(
    this.message, {
    required this.look,
    required this.action,
  });

  final String message;
  final PlatformLook look;
  final SnackBarAction? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final glass = look == PlatformLook.drawnGlass;
    // A capsule on glass, Fluent's small corners, Yaru's rounder ones.
    final radius = switch (look) {
      PlatformLook.drawnGlass => 26.0,
      PlatformLook.fluent => 4.0,
      _ => 10.0,
    };
    final surface = Material(
      // Enough of the surface's color that the words read over anything.
      color: colors.surfaceContainerHigh.withValues(alpha: glass ? 0.82 : 1),
      elevation: glass ? 0 : 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: Text(
                  message,
                  textAlign: glass && action == null
                      ? TextAlign.center
                      : TextAlign.start,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              ),
              if (action case final action?)
                TextButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).hideCurrentSnackBar();
                    action.onPressed();
                  },
                  child: Text(action.label),
                ),
            ],
          ),
        ),
      ),
    );
    if (!glass) return surface;
    return GlassContainer.card(
      padding: EdgeInsets.zero,
      useOwnLayer: true,
      shape: const LiquidRoundedSuperellipse(borderRadius: 26),
      child: surface,
    );
  }
}

/// The button on a message.
class PlatformSnackBarAction extends SnackBarAction {
  const PlatformSnackBarAction({
    required super.label,
    required super.onPressed,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;

  @override
  VoidCallback get onPressed => Logged.tap(logName, super.onPressed)!;
}
