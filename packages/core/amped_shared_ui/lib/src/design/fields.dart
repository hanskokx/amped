import "dart:math";

import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "pressable.dart";

/// A field to type a line in, sunk into the page where a button stands out
/// of it.
class AmpedTextField extends StatefulWidget {
  const AmpedTextField({
    required this.controller,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.maxLength,
    this.semanticLabel,
    this.style,
    this.hint,
    super.key,
  });

  /// What an empty field says it is for.
  final String? hint;

  final TextEditingController controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final int? maxLength;
  final String? semanticLabel;
  final TextStyle? style;

  @override
  State<AmpedTextField> createState() => _AmpedTextFieldState();
}

class _AmpedTextFieldState extends State<AmpedTextField> {
  FocusNode? _own;

  FocusNode get _node => widget.focusNode ?? (_own ??= FocusNode());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final given = widget.style ?? AmpedText.button;
    final style = given.copyWith(color: given.color ?? context.amped.text);
    return ListenableBuilder(
      listenable: _node,
      builder: (context, _) => Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: context.amped.code,
          border: Border.all(
            color: _node.hasFocus
                ? context.amped.accentSoft
                : context.amped.fieldLine,
          ),
          borderRadius: BorderRadius.circular(9),
          boxShadow: const [
            BoxShadow(
              color: Color(0x80000000),
              offset: Offset(0, 2),
              blurRadius: 6,
              blurStyle: BlurStyle.inner,
            ),
          ],
        ),
        child: Semantics(
          label: widget.semanticLabel,
          textField: true,
          child: Stack(
            children: [
              if (widget.hint case final hint?)
                ExcludeSemantics(
                  child: ListenableBuilder(
                    listenable: widget.controller,
                    builder: (context, _) => Text(
                      widget.controller.text.isEmpty ? hint : "",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style.copyWith(color: context.amped.muted),
                    ),
                  ),
                ),
              EditableText(
                controller: widget.controller,
                focusNode: _node,
                style: style,
                cursorColor: context.amped.text,
                backgroundCursorColor: context.amped.muted,
                selectionColor: context.amped.selection,
                cursorWidth: 1.5,
                maxLines: 1,
                inputFormatters: [
                  if (widget.maxLength != null)
                    LengthLimitingTextInputFormatter(widget.maxLength),
                ],
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted,
                autocorrect: false,
                enableSuggestions: false,
                mouseCursor: SystemMouseCursors.text,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A box to tick, with its label after it.
class StudioCheckbox extends StatelessWidget {
  const StudioCheckbox({
    required this.value,
    required this.onChanged,
    required this.label,
    this.style,
    super.key,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String label;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPressed: onChanged == null ? null : () => onChanged!(!value),
      semanticLabel: label,
      toggled: value,
      builder: (context, state) => Opacity(
        opacity: state.enabled ? 1 : 0.45,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: value ? context.amped.accent : const Color(0x00000000),
                border: Border.all(
                  color: state.focused
                      ? context.amped.hot
                      : (value ? context.amped.accent : context.amped.muted),
                  width: state.focused ? 2 : 1.5,
                ),
                borderRadius: BorderRadius.circular(3.5),
              ),
              child: value
                  ? CustomPaint(painter: _TickPainter())
                  : const SizedBox.shrink(),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style:
                    style ??
                    AmpedText.button.copyWith(color: context.amped.text),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TickPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.22, size.height * 0.52)
      ..lineTo(size.width * 0.43, size.height * 0.72)
      ..lineTo(size.width * 0.78, size.height * 0.3);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_TickPainter oldDelegate) => false;
}

/// A slider of whole numbers: a thin track, filled up to a round thumb in
/// the gradient of the pause button.
class StudioSlider extends StatefulWidget {
  const StudioSlider({
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.onChangeEnd,
    this.semanticLabel,
    super.key,
  });

  final int value;
  final int min;
  final int max;

  /// Null makes the slider unavailable.
  final ValueChanged<int>? onChanged;

  /// Says where the thumb was left, after a drag, a click or a key.
  final ValueChanged<int>? onChangeEnd;
  final String? semanticLabel;

  @override
  State<StudioSlider> createState() => _StudioSliderState();
}

class _StudioSliderState extends State<StudioSlider> {
  bool _focused = false;

  // The last value reported and not yet left.
  int? _moved;

  void _leave() {
    final value = _moved;
    _moved = null;
    if (value != null) widget.onChangeEnd?.call(value);
  }

  void _at(double x, double width) {
    final onChanged = widget.onChanged;
    if (onChanged == null || width <= 16) return;
    final share = ((x - 8) / (width - 16)).clamp(0.0, 1.0);
    final value = widget.min + (share * (widget.max - widget.min)).round();
    if (value == widget.value) return;
    _moved = value;
    onChanged(value);
  }

  void _step(int by) {
    final onChanged = widget.onChanged;
    if (onChanged == null) return;
    final value = (widget.value + by).clamp(widget.min, widget.max);
    if (value == widget.value) return;
    onChanged(value);
    widget.onChangeEnd?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onChanged != null;
    final span = max(1, widget.max - widget.min);
    final share = ((widget.value - widget.min) / span).clamp(0.0, 1.0);
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Semantics(
        slider: true,
        label: widget.semanticLabel,
        value: "${widget.value}",
        child: Focus(
          canRequestFocus: enabled,
          onFocusChange: (on) => setState(() => _focused = on),
          onKeyEvent: (node, event) {
            if (event is KeyUpEvent) return KeyEventResult.ignored;
            final key = event.logicalKey;
            if (key == LogicalKeyboardKey.arrowLeft ||
                key == LogicalKeyboardKey.arrowDown) {
              _step(-1);
              return KeyEventResult.handled;
            }
            if (key == LogicalKeyboardKey.arrowRight ||
                key == LogicalKeyboardKey.arrowUp) {
              _step(1);
              return KeyEventResult.handled;
            }
            if (key == LogicalKeyboardKey.home) {
              _step(-span);
              return KeyEventResult.handled;
            }
            if (key == LogicalKeyboardKey.end) {
              _step(span);
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: MouseRegion(
            cursor: enabled
                ? SystemMouseCursors.click
                : SystemMouseCursors.basic,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _at(d.localPosition.dx, width),
                  onTapUp: (_) => _leave(),
                  onHorizontalDragStart: (d) => _at(d.localPosition.dx, width),
                  onHorizontalDragUpdate: (d) => _at(d.localPosition.dx, width),
                  onHorizontalDragEnd: (_) => _leave(),
                  onHorizontalDragCancel: _leave,
                  child: SizedBox(
                    height: 20,
                    width: width,
                    child: CustomPaint(
                      painter: _SliderPainter(
                        palette: context.amped,
                        share,
                        focused: _focused,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _SliderPainter extends CustomPainter {
  const _SliderPainter(
    this.share, {
    required this.palette,
    required this.focused,
  });

  final AmpedPalette palette;

  final double share;
  final bool focused;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final left = 8.0, right = size.width - 8;
    final at = left + (right - left) * share;
    final track = RRect.fromLTRBR(
      left - 8,
      y - 3,
      right + 8,
      y + 3,
      const Radius.circular(3),
    );
    canvas
      ..save()
      ..clipRRect(track)
      ..drawRect(
        Rect.fromLTRB(left - 8, y - 3, right + 8, y + 3),
        Paint()..color = palette.track,
      )
      ..drawRect(
        Rect.fromLTRB(left - 8, y - 3, at, y + 3),
        Paint()..color = palette.accent,
      )
      ..restore();
    final center = Offset(at, y);
    canvas.drawCircle(
      center.translate(0, 1),
      8,
      Paint()
        ..color = const Color(0x80000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawCircle(
      center,
      8,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.hot, palette.accent],
        ).createShader(Rect.fromCircle(center: center, radius: 8)),
    );
    if (focused) {
      canvas.drawCircle(
        center,
        11,
        Paint()
          ..color = palette.hot
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_SliderPainter oldDelegate) =>
      oldDelegate.palette != palette ||
      oldDelegate.share != share ||
      oldDelegate.focused != focused;
}
