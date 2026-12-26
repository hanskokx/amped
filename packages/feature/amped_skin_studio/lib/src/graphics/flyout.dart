import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

/// One choice of a flyout: a picture, and a label beside it unless the
/// picture says it all.
class FlyoutItem {
  const FlyoutItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onChosen,
    this.pictureOnly = false,
    this.shortcut,
  });

  final Widget icon;
  final String label;
  final bool selected;
  final VoidCallback onChosen;
  final bool pictureOnly;

  /// The key that picks it, shown after its name.
  final String? shortcut;
}

/// Opens [items] beside [at]. The button may still be held: the item under the
/// pointer lights up, and letting go over it picks it. A click picks one too,
/// and one beside them, or Escape, closes it.
///
/// It is laid over the page, not pushed as a route, which would cancel the
/// pointer that is held.
void showFlyout(
  BuildContext context, {
  required Offset at,
  required List<FlyoutItem> items,
  required String barrierLabel,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  late final OverlayEntry entry;
  var open = true;
  void close([FlyoutItem? chosen]) {
    if (!open) return;
    open = false;
    entry
      ..remove()
      ..dispose();
    chosen?.onChosen();
  }

  entry = OverlayEntry(
    builder: (context) => Stack(
      children: [
        Positioned.fill(
          child: Semantics(
            label: barrierLabel,
            onTap: close,
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => close(),
            ),
          ),
        ),
        CustomSingleChildLayout(
          delegate: _Beside(at),
          child: _Flyout(items, onChosen: close, onClose: close),
        ),
      ],
    ),
  );
  overlay.insert(entry);
}

class _Beside extends SingleChildLayoutDelegate {
  const _Beside(this.at);

  final Offset at;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    at.dx.clamp(0, size.width - childSize.width),
    at.dy.clamp(0, size.height - childSize.height),
  );

  @override
  bool shouldRelayout(_Beside old) => old.at != at;
}

class _Flyout extends StatefulWidget {
  const _Flyout(this.items, {required this.onChosen, required this.onClose});

  final List<FlyoutItem> items;
  final ValueChanged<FlyoutItem> onChosen;
  final VoidCallback onClose;

  @override
  State<_Flyout> createState() => _FlyoutState();
}

class _FlyoutState extends State<_Flyout> {
  late final List<GlobalKey> _keys = [
    for (final _ in widget.items) GlobalKey(),
  ];
  int? _over;
  // Takes the keys while this is open; they go back where they were after.
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointer);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointer);
    _focus.dispose();
    super.dispose();
  }

  int? _at(Offset global) {
    for (final (i, key) in _keys.indexed) {
      final box = key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      if ((Offset.zero & box.size).contains(box.globalToLocal(global))) {
        return i;
      }
    }
    return null;
  }

  // Followed wherever it is, as the pointer that opened this is not its own.
  void _pointer(PointerEvent event) {
    if (event is! PointerMoveEvent &&
        event is! PointerHoverEvent &&
        event is! PointerUpEvent) {
      return;
    }
    final over = _at(event.position);
    if (event is PointerUpEvent) {
      if (over != null) widget.onChosen(widget.items[over]);
    } else if (over != _over) {
      setState(() => _over = over);
    }
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _focus,
    onKeyEvent: (node, event) {
      if (event.logicalKey != LogicalKeyboardKey.escape) {
        return KeyEventResult.ignored;
      }
      if (event is KeyDownEvent) widget.onClose();
      return KeyEventResult.handled;
    },
    child: PlatformMaterial(
      color: context.amped.dialog,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(color: context.amped.overlayLine),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: IntrinsicWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, item) in widget.items.indexed)
                Semantics(
                  button: true,
                  selected: item.selected,
                  label: item.label,
                  excludeSemantics: true,
                  child: Container(
                    key: _keys[i],
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _over == i
                          ? context.amped.controlHover
                          : item.selected
                          ? context.amped.controlOn
                          : null,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: item.pictureOnly
                        ? item.icon
                        : Row(
                            spacing: 8,
                            children: [
                              item.icon,
                              Text(
                                item.label,
                                style: AmpedText.button.copyWith(
                                  color: context.amped.text,
                                ),
                              ),
                              if (item.shortcut case final key?) ...[
                                const SizedBox(width: 16),
                                const Spacer(),
                                Text(
                                  key,
                                  style: AmpedText.rem(
                                    0.75,
                                    color: context.amped.muted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
