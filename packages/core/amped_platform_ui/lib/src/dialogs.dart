import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";

import "buttons.dart";
import "platform_look.dart";

/// [builder], keeping the look of a route opened from [context]: a dialog is a route of its own,
/// above the [PlatformLookScope] it was opened from.
WidgetBuilder platformDialogBuilder(
  BuildContext context,
  WidgetBuilder builder,
) {
  final look = PlatformLookScope.ofRoute(context);
  return (context) => PlatformLookScope(
    look: look,
    child: Builder(builder: builder),
  );
}

/// [showDialog] with [platformDialogBuilder].
Future<T?> showPlatformDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) => showDialog<T>(
  context: context,
  barrierDismissible: barrierDismissible,
  builder: platformDialogBuilder(context, builder),
);

/// The corners of a glass dialog.
const double _radius = 22;

/// A dialog: a title, content and actions, or a list of choices, or a [child]
/// that is all of it.
class PlatformDialog extends StatelessWidget {
  const PlatformDialog({
    this.title,
    this.content,
    this.actions,
    this.children,
    this.child,
    this.insetPadding,
    super.key,
  });

  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;
  final List<Widget>? children;
  final Widget? child;
  final EdgeInsets? insetPadding;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final body =
        content ??
        (children == null
            ? null
            : Column(mainAxisSize: MainAxisSize.min, children: children!));
    return switch (look) {
      PlatformLook.amped ||
      PlatformLook.material ||
      PlatformLook.yaru => _MaterialDialog(this),
      PlatformLook.drawnGlass => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: insetPadding,
        // The glass and the panel on it share one shape, or both edges
        // show, as two dialogs stacked.
        child: GlassContainer.card(
          useOwnLayer: true,
          // Standard quality draws no refraction: the panel reads as solid.
          quality: GlassQuality.premium,
          padding: EdgeInsets.zero,
          shape: const LiquidRoundedSuperellipse(borderRadius: _radius),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: child ?? _GlassBody(title, body, actions),
          ),
        ),
      ),
      PlatformLook.fluent => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: insetPadding,
        child: _Acrylic(child: child ?? _FluentBody(title, body, actions)),
      ),
    };
  }
}

/// The surface of a Windows dialog.
class _Acrylic extends StatelessWidget {
  const _Acrylic({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => fluent.Acrylic(
    elevation: 6,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

/// Laid out as Fluent's ContentDialog, which can't be given a surface of
/// another kind: it takes all the room around its box.
class _FluentBody extends StatelessWidget {
  const _FluentBody(this.title, this.body, this.actions);

  final Widget? title;
  final Widget? body;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final theme = fluent.FluentTheme.of(context);
    final actions = this.actions;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 368),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  // Fluent's title takes the height it likes: a long one in
                  // large print scrolls, to leave room for the rest.
                  if (title != null)
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(context).height * 0.3,
                      ),
                      child: SingleChildScrollView(
                        child: DefaultTextStyle.merge(
                          style: theme.typography.title,
                          child: title!,
                        ),
                      ),
                    ),
                  if (body != null)
                    Flexible(
                      child: DefaultTextStyle.merge(
                        style: theme.typography.body,
                        child: body!,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (actions != null)
            ColoredBox(
              color: theme.micaBackgroundColor.withValues(alpha: 0.5),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: actions.length == 1
                    ? Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: actions.single,
                      )
                    : Row(
                        spacing: 10,
                        children: [
                          for (final action in actions) Expanded(child: action),
                        ],
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MaterialDialog extends StatelessWidget {
  const _MaterialDialog(this.dialog);

  final PlatformDialog dialog;

  @override
  Widget build(BuildContext context) {
    if (dialog.child != null) {
      return Dialog(insetPadding: dialog.insetPadding, child: dialog.child);
    }
    if (dialog.children != null) {
      return SimpleDialog(title: dialog.title, children: dialog.children);
    }
    return AlertDialog(
      title: dialog.title,
      content: dialog.content,
      actions: dialog.actions,
    );
  }
}

class _GlassBody extends StatelessWidget {
  const _GlassBody(this.title, this.body, this.actions);

  final Widget? title;
  final Widget? body;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minWidth: 300, maxWidth: 420),
    child: IntrinsicWidth(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            if (title != null)
              DefaultTextStyle.merge(
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
                child: title!,
              ),
            if (body != null) Flexible(child: body!),
            if (actions != null)
              OverflowBar(
                alignment: MainAxisAlignment.center,
                spacing: 8,
                overflowSpacing: 8,
                children: actions!,
              ),
          ],
        ),
      ),
    ),
  );
}

/// One of a [PlatformDialog]'s actions.
class PlatformDialogButton extends StatelessWidget {
  const PlatformDialogButton({
    required this.onPressed,
    required this.child,
    this.primary = false,
    this.destructive = false,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final VoidCallback? onPressed;
  final Widget child;

  /// Whether it is the answer the dialog leads to.
  final bool primary;

  /// Whether pressing it removes something.
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final style = destructive
        ? ButtonStyle(
            backgroundColor: WidgetStatePropertyAll(colors.error),
            foregroundColor: WidgetStatePropertyAll(colors.onError),
          )
        : null;
    if (PlatformLookScope.of(context) == PlatformLook.drawnGlass) {
      // Glass takes its color from the tint: a style of its own would be drawn
      // as Material's button.
      return primary || destructive
          ? PlatformFilledButton(
              logName: logName,
              onPressed: onPressed,
              tint: destructive ? colors.error : null,
              child: child,
            )
          : PlatformOutlinedButton(
              logName: logName,
              onPressed: onPressed,
              child: child,
            );
    }
    return primary
        ? PlatformFilledButton(
            logName: logName,
            onPressed: onPressed,
            style: style,
            child: child,
          )
        : PlatformTextButton(
            logName: logName,
            onPressed: onPressed,
            style: style,
            child: child,
          );
  }
}
