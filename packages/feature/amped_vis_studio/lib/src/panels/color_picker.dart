import "dart:math";

import "package:flutter/widgets.dart";

import "../theme/colors.dart";
import "../theme/text.dart";
import "../ui/fields.dart";
import "../ui/pressable.dart";

/// A color a preset asks for: a swatch that opens a picker, as the browser's
/// own color input does.
class ColorControl extends StatefulWidget {
  const ColorControl({
    required this.value,
    required this.onChanged,
    this.semanticLabel,
    super.key,
  });

  /// The color as 0xRRGGBB.
  final int value;
  final ValueChanged<int> onChanged;
  final String? semanticLabel;

  @override
  State<ColorControl> createState() => _ColorControlState();
}

class _ColorControlState extends State<ColorControl> {
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  final Object _group = Object();

  void _close() {
    if (_portal.isShowing) setState(_portal.hide);
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => CompositedTransformFollower(
          link: _link,
          targetAnchor: Alignment.bottomLeft,
          followerAnchor: Alignment.topLeft,
          offset: const Offset(0, 4),
          child: Align(
            alignment: Alignment.topLeft,
            child: TapRegion(
              groupId: _group,
              onTapOutside: (_) => _close(),
              child: _Picker(
                value: widget.value,
                onChanged: widget.onChanged,
              ),
            ),
          ),
        ),
        child: TapRegion(
          groupId: _group,
          child: Pressable(
            semanticLabel: widget.semanticLabel,
            onPressed: () => setState(
              _portal.isShowing ? _portal.hide : _portal.show,
            ),
            builder: (context, state) => Container(
              width: 56,
              height: 34,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: context.amped.control,
                border: Border.all(
                  color: state.hovered || _portal.isShowing
                      ? context.amped.accentSoft
                      : context.amped.controlLine,
                ),
                borderRadius: BorderRadius.circular(7),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0xFF000000 | widget.value),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Picker extends StatefulWidget {
  const _Picker({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  late HSVColor _color = HSVColor.fromColor(Color(0xFF000000 | widget.value));
  late final TextEditingController _hex = TextEditingController(
    text: _text(widget.value),
  );

  static String _text(int value) =>
      "#${(value & 0xFFFFFF).toRadixString(16).padLeft(6, "0")}";

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _set(HSVColor color) {
    setState(() => _color = color);
    final value = _color.toColor().toARGB32() & 0xFFFFFF;
    _hex.text = _text(value);
    widget.onChanged(value);
  }

  void _typed(String text) {
    final digits = text.startsWith("#") ? text.substring(1) : text;
    if (digits.length != 6) return;
    final value = int.tryParse(digits, radix: 16);
    if (value == null) return;
    setState(() => _color = HSVColor.fromColor(Color(0xFF000000 | value)));
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.amped.control,
        border: Border.all(color: context.amped.overlayLine),
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [
          BoxShadow(
            color: Color(0x8C000000),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 130,
            child: _Drag(
              onAt: (x, y) => _set(
                _color.withSaturation(x).withValue(1 - y),
              ),
              child: CustomPaint(painter: _SquarePainter(_color)),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 14,
            child: _Drag(
              onAt: (x, y) => _set(_color.withHue(min(359.99, x * 360))),
              child: CustomPaint(painter: _HuePainter(_color.hue)),
            ),
          ),
          const SizedBox(height: 10),
          AmpedTextField(
            controller: _hex,
            maxLength: 7,
            semanticLabel: "Color as hex",
            onChanged: _typed,
            style: AmpedText.code(size: 13, color: context.amped.text),
          ),
        ],
      ),
    );
  }
}

/// Reports where, from 0 to 1 on each side, the pointer is in its box while
/// it is down.
class _Drag extends StatelessWidget {
  const _Drag({required this.onAt, required this.child});

  final void Function(double x, double y) onAt;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        void at(Offset point) => onAt(
          (point.dx / box.maxWidth).clamp(0.0, 1.0),
          (point.dy / box.maxHeight).clamp(0.0, 1.0),
        );
        return MouseRegion(
          cursor: SystemMouseCursors.precise,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanDown: (d) => at(d.localPosition),
            onPanUpdate: (d) => at(d.localPosition),
            child: child,
          ),
        );
      },
    );
  }
}

class _SquarePainter extends CustomPainter {
  const _SquarePainter(this.color);

  final HSVColor color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final round = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    canvas
      ..save()
      ..clipRRect(round)
      ..drawRect(
        rect,
        Paint()..color = HSVColor.fromAHSV(1, color.hue, 1, 1).toColor(),
      )
      ..drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFFFFFFFF), Color(0x00FFFFFF)],
          ).createShader(rect),
      )
      ..drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00000000), Color(0xFF000000)],
          ).createShader(rect),
      )
      ..restore();
    final at = Offset(
      color.saturation * size.width,
      (1 - color.value) * size.height,
    );
    canvas
      ..drawCircle(
        at,
        6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFF000000),
      )
      ..drawCircle(
        at,
        6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFFFFFFFF),
      );
  }

  @override
  bool shouldRepaint(_SquarePainter old) => old.color != color;
}

class _HuePainter extends CustomPainter {
  const _HuePainter(this.hue);

  final double hue;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(7)),
      Paint()
        ..shader = LinearGradient(
          colors: [
            for (var i = 0; i <= 6; i++)
              HSVColor.fromAHSV(1, i * 60.0, 1, 1).toColor(),
          ],
        ).createShader(rect),
    );
    final x = hue / 360 * size.width;
    canvas
      ..drawCircle(
        Offset(x, size.height / 2),
        7,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFF000000),
      )
      ..drawCircle(
        Offset(x, size.height / 2),
        7,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFFFFFFFF),
      );
  }

  @override
  bool shouldRepaint(_HuePainter old) => old.hue != hue;
}
