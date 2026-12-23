import "package:flutter/gestures.dart";
import "package:flutter/rendering.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "carets.dart";

/// The extra carets over a text field, and the mouse that makes them: with
/// Alt (Option) held, a drag selects a box and a click adds or takes a caret.
///
/// [child] holds the text field and scrolls with it, not around it.
class CodeCaretLayer extends StatefulWidget {
  const CodeCaretLayer({
    required this.carets,
    required this.focusNode,
    required this.child,
    this.color = const Color(0xFFFFFFFF),
    this.selectionColor = const Color(0x668B4DFF),
    super.key,
  });

  final CodeCarets carets;
  final FocusNode focusNode;
  final Widget child;
  final Color color;
  final Color selectionColor;

  @override
  State<CodeCaretLayer> createState() => _CodeCaretLayerState();
}

class _CodeCaretLayerState extends State<CodeCaretLayer> {
  final GlobalKey _stack = GlobalKey();
  // Where an Alt drag started, within the text so that it scrolls with it;
  // where the pointer is, on screen; and whether it has moved.
  Offset? _anchor;
  Offset _pointer = Offset.zero;
  bool _dragged = false;
  // What scrolls the text, watched while the drag lasts.
  List<ScrollPosition> _scrolls = const [];

  // The text the field draws.
  RenderEditable? get _editable {
    RenderEditable? found;
    void visit(Element element) {
      if (found != null) return;
      if (element is StatefulElement && element.state is EditableTextState) {
        found = (element.state as EditableTextState).renderEditable;
        return;
      }
      element.visitChildren(visit);
    }

    context.visitChildElements(visit);
    return found;
  }

  void _down(PointerDownEvent event) {
    if (event.buttons != kPrimaryButton) return;
    if (!HardwareKeyboard.instance.isAltPressed) return widget.carets.clear();
    final editable = _editable;
    if (editable == null) return;
    widget.focusNode.requestFocus();
    _end();
    _anchor = editable.globalToLocal(event.position);
    _pointer = event.position;
    _dragged = false;
    _scrolls = [
      for (final axis in Axis.values)
        ?Scrollable.maybeOf(context, axis: axis)?.position,
    ];
    for (final scroll in _scrolls) {
      scroll.addListener(_stretch);
    }
  }

  void _move(PointerMoveEvent event) {
    if (_anchor == null) return;
    _pointer = event.position;
    _stretch();
  }

  // Draws the box from where the drag started to the pointer.
  void _stretch() {
    final editable = _editable;
    final anchor = _anchor;
    if (editable == null || anchor == null) return;
    final from = editable.localToGlobal(anchor);
    if (!_dragged && (_pointer - from).distance < 4) return;
    _dragged = true;
    final box = _box(from, _pointer);
    if (box.isNotEmpty) widget.carets.select(box);
  }

  void _end() {
    _anchor = null;
    for (final scroll in _scrolls) {
      scroll.removeListener(_stretch);
    }
    _scrolls = const [];
  }

  @override
  void dispose() {
    _end();
    super.dispose();
  }

  void _up(PointerUpEvent event) {
    final editable = _editable;
    if (_anchor == null || editable == null) return;
    _end();
    if (_dragged) return;
    final at = TextSelection.collapsed(
      offset: editable.getPositionForPoint(event.position).offset,
    );
    final all = widget.carets.all;
    final there = all.indexWhere(
      (s) => s.isCollapsed && s.baseOffset == at.baseOffset,
    );
    if (there < 0) {
      widget.carets.select([...all, at]);
    } else if (all.length > 1) {
      widget.carets.select(all..removeAt(there));
    }
  }

  // A selection on every line of the box between two corners, the line the
  // pointer is on last.
  List<TextSelection> _box(Offset anchor, Offset to) {
    final editable = _editable;
    if (editable == null) return const [];
    final step = editable.preferredLineHeight / 2;
    final down = to.dy >= anchor.dy;
    final wide = (to.dx - anchor.dx).abs() > 4;
    final rows = <int, TextSelection>{};
    for (var y = anchor.dy; ; y += down ? step : -step) {
      final last = down ? y >= to.dy : y <= to.dy;
      final dy = last ? to.dy : y;
      final base = editable.getPositionForPoint(Offset(anchor.dx, dy));
      final extent = editable.getPositionForPoint(Offset(to.dx, dy));
      final line = editable.getLineAtOffset(base).start;
      // A line that ends before the box is not in it.
      if (!wide || base.offset != extent.offset) {
        rows[line] = TextSelection(
          baseOffset: base.offset,
          extentOffset: extent.offset,
        );
      }
      if (last) break;
    }
    return rows.values.toList();
  }

  @override
  Widget build(BuildContext context) => Stack(
    key: _stack,
    fit: StackFit.passthrough,
    children: [
      // The field takes a press that misses it for one outside it, and gives
      // up the keyboard: the shield's presses are the field's too.
      TextFieldTapRegion(
        child: Listener(
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: (_) => _end(),
          child: _AltShield(child: widget.child),
        ),
      ),
      Positioned.fill(
        child: IgnorePointer(
          child: CustomPaint(
            key: const ValueKey("extraCarets"),
            painter: _CaretPainter(
              carets: widget.carets,
              editable: () => _editable,
              over: () => _stack.currentContext?.findRenderObject(),
              color: widget.color,
              selectionColor: widget.selectionColor,
            ),
          ),
        ),
      ),
    ],
  );
}

/// Keeps the pointer from the field while Alt is held, so that the field's own
/// selection does not fight the box.
class _AltShield extends SingleChildRenderObjectWidget {
  const _AltShield({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderAltShield();
}

class _RenderAltShield extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!HardwareKeyboard.instance.isAltPressed) {
      return super.hitTest(result, position: position);
    }
    if (!size.contains(position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}

class _CaretPainter extends CustomPainter {
  _CaretPainter({
    required this.carets,
    required this.editable,
    required this.over,
    required this.color,
    required this.selectionColor,
  }) : super(repaint: Listenable.merge([carets, carets.text]));

  final CodeCarets carets;
  final RenderEditable? Function() editable;
  final RenderObject? Function() over;
  final Color color;
  final Color selectionColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (!carets.several) return;
    final text = editable();
    final stack = over();
    if (text == null || stack == null) return;
    canvas.transform(text.getTransformTo(stack).storage);
    final fill = Paint()..color = selectionColor;
    final line = Paint()..color = color;
    for (final selection in carets.extras) {
      if (!selection.isCollapsed) {
        for (final box in text.getBoxesForSelection(selection)) {
          canvas.drawRect(box.toRect(), fill);
        }
      }
      final caret = text.getLocalRectForCaret(selection.extent);
      canvas.drawRect(
        Rect.fromLTWH(caret.left, caret.top, 1.5, text.preferredLineHeight),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_CaretPainter old) => true;
}
