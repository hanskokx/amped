import "package:amped_theme/amped_theme.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";

import "platform_look.dart";

/// [builder], keeping the look of [context]: a dialog is a route of its own,
/// above the [PlatformLookScope] it was opened from.
WidgetBuilder platformDialogBuilder(
  BuildContext context,
  WidgetBuilder builder,
) {
  final look = PlatformLookScope.of(context);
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
        child: GlassContainer.card(
          useOwnLayer: true,
          padding: EdgeInsets.zero,
          child: Material(
            color: context.amped.dialog.withValues(alpha: 0.82),
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: child ?? _GlassBody(title, body, actions),
          ),
        ),
      ),
      PlatformLook.fluent =>
        child != null
            ? Dialog(insetPadding: insetPadding, child: child)
            : fluent.ContentDialog(
                title: title,
                content: body == null
                    ? null
                    : Material(type: MaterialType.transparency, child: body),
                actions: actions,
              ),
    };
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
    super.key,
  });

  final VoidCallback? onPressed;
  final Widget child;

  /// Whether it is the answer the dialog leads to.
  final bool primary;

  /// Whether pressing it removes something.
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final colors = Theme.of(context).colorScheme;
    if (look == PlatformLook.fluent) {
      if (!primary) {
        return fluent.Button(onPressed: onPressed, child: child);
      }
      return fluent.FilledButton(
        onPressed: onPressed,
        style: destructive
            ? fluent.ButtonStyle(
                backgroundColor: WidgetStatePropertyAll(colors.error),
              )
            : null,
        child: child,
      );
    }
    final style = ButtonStyle(
      shape: look == PlatformLook.drawnGlass
          ? const WidgetStatePropertyAll(StadiumBorder())
          : null,
      backgroundColor: destructive
          ? WidgetStatePropertyAll(colors.error)
          : null,
      foregroundColor: destructive
          ? WidgetStatePropertyAll(colors.onError)
          : null,
    );
    return primary
        ? FilledButton(onPressed: onPressed, style: style, child: child)
        : TextButton(onPressed: onPressed, style: style, child: child);
  }
}
