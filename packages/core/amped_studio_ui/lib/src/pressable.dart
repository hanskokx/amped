import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

/// How a control stands to the pointer and the keyboard.
class PressState {
  const PressState({
    this.hovered = false,
    this.pressed = false,
    this.focused = false,
    this.enabled = true,
  });

  final bool hovered;
  final bool pressed;

  /// Focused by the keyboard, which is when the outline shows.
  final bool focused;
  final bool enabled;
}

/// A control that takes a press: from the pointer, or the keyboard with
/// Enter or Space. It knows nothing of how it looks.
class Pressable extends StatefulWidget {
  const Pressable({
    required this.builder,
    this.onPressed,
    this.focusNode,
    this.autofocus = false,
    this.cursor,
    this.semanticLabel,
    this.toggled,
    this.canRequestFocus = true,
    this.onHover,
    super.key,
  });

  final Widget Function(BuildContext context, PressState state) builder;

  /// Null makes the control unavailable.
  final VoidCallback? onPressed;
  final FocusNode? focusNode;
  final bool autofocus;
  final MouseCursor? cursor;
  final String? semanticLabel;

  /// Whether the control is a toggle that is on; null for one that isn't.
  final bool? toggled;
  final bool canRequestFocus;
  final ValueChanged<bool>? onHover;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  bool get _enabled => widget.onPressed != null;

  void _set(VoidCallback change) {
    if (mounted) setState(change);
  }

  @override
  Widget build(BuildContext context) {
    final state = PressState(
      hovered: _hovered && _enabled,
      pressed: _pressed && _enabled,
      focused: _focused && _enabled,
      enabled: _enabled,
    );
    return Semantics(
      button: true,
      enabled: _enabled,
      toggled: widget.toggled,
      label: widget.semanticLabel,
      container: true,
      child: FocusableActionDetector(
        enabled: _enabled && widget.canRequestFocus,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        mouseCursor:
            widget.cursor ??
            (_enabled ? SystemMouseCursors.click : SystemMouseCursors.basic),
        onShowHoverHighlight: (on) {
          _set(() => _hovered = on);
          widget.onHover?.call(on);
        },
        onShowFocusHighlight: (on) => _set(() => _focused = on),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onPressed?.call();
              return null;
            },
          ),
        },
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _enabled ? (_) => _set(() => _pressed = true) : null,
          onTapCancel: () => _set(() => _pressed = false),
          onTapUp: (_) => _set(() => _pressed = false),
          onTap: widget.onPressed,
          child: widget.builder(context, state),
        ),
      ),
    );
  }
}
