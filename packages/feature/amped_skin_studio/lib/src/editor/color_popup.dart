import "dart:async";
import "dart:math";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "../graphics/color_picker.dart";
import "../graphics/paint_state.dart";

/// Shows the color picker beside [anchor], a place on screen, to change
/// [color]; a tap outside closes it.
Future<void> showColorPopup(
  BuildContext context, {
  required Rect anchor,
  required int color,
  required ValueChanged<int> onChanged,
  VoidCallback? onSettled,
  PaintState? kept,
}) {
  final navigator = Navigator.of(context);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final box = navigator.context.findRenderObject()! as RenderBox;
  return navigator.push(
    RawDialogRoute<void>(
      barrierColor: const Color(0x00000000),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      transitionDuration: Duration.zero,
      pageBuilder: (context, _, _) => themes.wrap(
        // The studio brings its own strings, which a route is outside of.
        Localizations.override(
          context: context,
          delegates: const [SkinStudioLocalizations.delegate],
          child: CustomSingleChildLayout(
            delegate: _Beside(anchor.shift(-box.localToGlobal(Offset.zero))),
            child: _Popup(
              color: color,
              onChanged: onChanged,
              onSettled: onSettled,
              kept: kept,
            ),
          ),
        ),
      ),
    ),
  );
}

// Right of the anchor, level with it, and kept on screen.
class _Beside extends SingleChildLayoutDelegate {
  _Beside(this.anchor);

  final Rect anchor;

  static const double _margin = 8;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tight(
        Size(
          min(ColorPicker.minSize.width, constraints.maxWidth - 2 * _margin),
          min(ColorPicker.minSize.height, constraints.maxHeight - 2 * _margin),
        ),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    max(_margin, min(anchor.right + 4, size.width - childSize.width - _margin)),
    max(_margin, min(anchor.top, size.height - childSize.height - _margin)),
  );

  @override
  bool shouldRelayout(_Beside old) => old.anchor != anchor;
}

// The picker over a paint state of its own, so that the color drawn with stays.
class _Popup extends StatefulWidget {
  const _Popup({
    required this.color,
    required this.onChanged,
    this.onSettled,
    this.kept,
  });

  /// Told when a press or drag on the picker ends.
  final VoidCallback? onSettled;

  final PaintState? kept;

  final int color;
  final ValueChanged<int> onChanged;

  @override
  State<_Popup> createState() => _PopupState();
}

class _PopupState extends State<_Popup> {
  late final PaintState _paint = PaintState(kept: widget.kept)
    ..color = widget.color;
  late int _said = widget.color;

  @override
  void initState() {
    super.initState();
    _paint.addListener(_changed);
  }

  // Keeping a swatch tells of a change too, with the same color.
  void _changed() {
    if (_paint.color == _said) return;
    _said = _paint.color;
    widget.onChanged(_said);
  }

  @override
  void dispose() {
    _paint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // After the tap that ends with the pointer has had its say.
    void settle(PointerEvent _) => scheduleMicrotask(() {
      if (mounted) widget.onSettled?.call();
    });
    return Listener(
      onPointerUp: settle,
      onPointerCancel: settle,
      child: _picker(context),
    );
  }

  Widget _picker(BuildContext context) {
    return PlatformMaterial(
      elevation: 8,
      color: context.amped.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: context.amped.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: ColorPicker(paint: _paint, before: widget.color),
    );
  }
}
