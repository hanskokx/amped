import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

import "icons.dart";
import "pressable.dart";

/// A button of a toolbar. It is a cell of its icon's size, in which it
/// stands apart from what is beside it: pointed at, it widens over that and
/// slides its label out. At the far end of a bar, [atEnd], the label slides
/// out to the left instead.
class ToolButton extends StatefulWidget {
  const ToolButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.pressedIcon,
    this.lit = false,
    this.atEnd = false,
    this.held = false,
    this.flared = false,
    this.widthOut,
    this.tapGroup,
    this.shortcut,
    this.iconWidget,
    this.onHold,
    super.key,
  }) : assert(icon != null || iconWidget != null, "a button needs a picture");

  final String label;
  final StudioIcon? icon;
  final VoidCallback? onPressed;

  /// The icon while the button is lit, where it is a toggle.
  final StudioIcon? pressedIcon;

  /// Switched on: a toggle that is on, a drawer that is open, or something
  /// to save.
  final bool lit;
  final bool atEnd;

  /// Kept out, with its label showing, as while its menu is open.
  final bool held;

  /// Whether, held, the outline bends away at its foot into the top edge of
  /// the menu that hangs from it, to the left of it.
  final bool flared;

  /// Told how wide the button is while it is held and [flared], for the menu
  /// to end its top edge where the button's outline bends into it.
  final ValueNotifier<double>? widthOut;

  /// The tap region group of the menu this opens: a tap on the label, which
  /// is in an overlay of its own, is inside it, so that it closes the menu
  /// and doesn't count as a tap outside it.
  final Object? tapGroup;

  /// What the keyboard does instead, for the label to say.
  final String? shortcut;

  /// A picture to show in place of [icon], 18 pixels square.
  final Widget? iconWidget;

  /// What a long press or a right click does, such as opening the other tools
  /// of its group. A button with it has a mark in its corner.
  final VoidCallback? onHold;

  @override
  State<ToolButton> createState() => _ToolButtonState();
}

class _ToolButtonState extends State<ToolButton>
    with SingleTickerProviderStateMixin {
  static const double _cell = 38;

  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  );

  bool _hovering = false;
  bool _focused = false;

  bool get _wanted =>
      widget.onPressed != null && (_hovering || _focused || widget.held);

  @override
  void initState() {
    super.initState();
    _slide.addStatusListener((status) {
      if (status == AnimationStatus.dismissed && _portal.isShowing) {
        _portal.hide();
      }
    });
  }

  @override
  void didUpdateWidget(ToolButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.held != widget.held ||
        (oldWidget.onPressed == null) != (widget.onPressed == null)) {
      // An overlay can't be shown while its button is being rebuilt, and the
      // button may be opened with no pointer on it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _follow();
      });
    }
  }

  void _follow() {
    if (_wanted) {
      if (!_portal.isShowing) _portal.show();
      _slide.forward();
    } else {
      _slide.reverse();
    }
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  void _hover({required bool on}) {
    _hovering = on;
    _follow();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => CompositedTransformFollower(
          link: _link,
          targetAnchor: widget.atEnd ? Alignment.topRight : Alignment.topLeft,
          followerAnchor: widget.atEnd ? Alignment.topRight : Alignment.topLeft,
          child: Align(
            alignment: widget.atEnd ? Alignment.topRight : Alignment.topLeft,
            child: MouseRegion(
              // The label covers the button, so the pointer is in it now.
              onEnter: (_) => _hover(on: true),
              onExit: (_) => _hover(on: false),
              child: _Expanded(this),
            ),
          ),
        ),
        child: _Holdable(
          onHold: widget.onHold,
          child: Opacity(
            opacity: enabled ? 1 : 0.45,
            child: SizedBox(
              width: _cell,
              height: _cell,
              child: Pressable(
                onPressed: widget.onPressed,
                semanticLabel: widget.label,
                toggled: widget.pressedIcon != null ? widget.lit : null,
                onHover: (on) => _hover(on: on),
                builder: (context, state) {
                  if (state.focused != _focused) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted) return;
                      _focused = state.focused;
                      _follow();
                    });
                  }
                  return _ToolFace(
                    widget,
                    state: state,
                    lit: widget.lit,
                    label: 0,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [child] taking a long press or right click, marked as doing so.
class _Holdable extends StatelessWidget {
  const _Holdable({required this.onHold, required this.child});

  final VoidCallback? onHold;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hold = onHold;
    if (hold == null) return child;
    return GestureDetector(
      onLongPress: hold,
      onSecondaryTap: hold,
      child: child,
    );
  }
}

/// The button as it looks: its icon, and its label by [label] out.
class _ToolFace extends StatelessWidget {
  const _ToolFace(
    this.widget, {
    required this.state,
    required this.lit,
    required this.label,
  });

  final ToolButton widget;
  final PressState state;
  final bool lit;
  final double label;

  @override
  Widget build(BuildContext context) {
    final shown = lit ? (widget.pressedIcon ?? widget.icon) : widget.icon;
    final out = state.hovered || state.focused || label > 0 || widget.held;
    final icon =
        widget.iconWidget ?? StudioIconView(shown!, color: context.amped.text);
    final text = ClipRect(
      child: Align(
        alignment: widget.atEnd ? Alignment.centerRight : Alignment.centerLeft,
        widthFactor: label,
        child: Opacity(
          opacity: label,
          child: Padding(
            padding: EdgeInsets.only(
              left: widget.atEnd ? 0 : 8,
              right: widget.atEnd ? 8 : 0,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Text(
                  widget.label,
                  maxLines: 1,
                  softWrap: false,
                  style: AmpedText.button.copyWith(color: context.amped.text),
                ),
                if (widget.shortcut case final key?)
                  Text(
                    key,
                    maxLines: 1,
                    softWrap: false,
                    style: AmpedText.button.copyWith(
                      color: context.amped.muted,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return Container(
      height: _ToolButtonState._cell,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: widget.held
            ? context.amped.menuOpen
            : (out || lit
                  ? Color.alphaBlend(
                      lit ? context.amped.controlOn : const Color(0x00000000),
                      context.amped.control,
                    )
                  : null),
        // A held, flared button has its outline drawn over it, in one piece
        // with the elbow.
        border: widget.held
            ? (widget.flared
                  ? null
                  : Border(
                      top: BorderSide(color: context.amped.accentSoft),
                      left: BorderSide(color: context.amped.accentSoft),
                      right: BorderSide(color: context.amped.accentSoft),
                    ))
            : Border.all(
                color: out || lit
                    ? context.amped.accentSoft
                    : const Color(0x00000000),
              ),
        borderRadius: widget.held
            ? const BorderRadius.vertical(top: Radius.circular(9))
            : BorderRadius.circular(9),
      ),
      // Wide as its content where it has room, as in the overlay, and its
      // content in the middle where it hasn't.
      child: Center(
        widthFactor: 1,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: widget.atEnd ? TextDirection.rtl : TextDirection.ltr,
          children: [
            if (widget.onHold == null)
              icon
            else
              CustomPaint(
                foregroundPainter: _HoldMark(
                  palette: context.amped,
                ),
                child: icon,
              ),
            text,
          ],
        ),
      ),
    );
  }
}

class _Expanded extends StatelessWidget {
  const _Expanded(this.owner);

  final _ToolButtonState owner;

  @override
  Widget build(BuildContext context) {
    final widget = owner.widget;
    return AnimatedBuilder(
      animation: owner._slide,
      builder: (context, _) {
        final t = Curves.ease.transform(owner._slide.value);
        final tapped = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          onLongPress: widget.onHold,
          onSecondaryTap: widget.onHold,
          child: SizedBox(
            height: _ToolButtonState._cell,
            child: Semantics(
              excludeSemantics: true,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  _ToolFace(
                    widget,
                    state: const PressState(hovered: true),
                    lit: widget.lit,
                    label: t,
                  ),
                  if (widget.held && widget.flared)
                    Positioned.fill(
                      child: _Foot(widthOut: widget.widthOut),
                    ),
                ],
              ),
            ),
          ),
        );
        final group = widget.tapGroup;
        return group == null
            ? tapped
            : TapRegion(groupId: group, child: tapped);
      },
    );
  }
}

/// The foot of a held button: its outline bends away to the left into the top
/// edge of the menu under it, as the drawer's does at its tab, and the seam
/// between the two is covered, so that they read as one piece.
class _FlarePainter extends CustomPainter {
  const _FlarePainter(this.foot, {required this.palette});

  final AmpedPalette palette;

  /// How far down the button's foot is.
  final double foot;

  static const double _radius = 14.5;

  @override
  void paint(Canvas canvas, Size size) {
    const corner = 9.0;
    final w = size.width;
    // Up the button's left from where the menu's elbow ends, over its top,
    // and down its right to the menu's right edge.
    final outline = Path()
      ..moveTo(0.5, foot - _radius + 0.5)
      ..lineTo(0.5, 0.5 + corner)
      ..arcToPoint(
        const Offset(0.5 + corner, 0.5),
        radius: const Radius.circular(corner),
      )
      ..lineTo(w - 0.5 - corner, 0.5)
      ..arcToPoint(
        Offset(w - 0.5, 0.5 + corner),
        radius: const Radius.circular(corner),
      )
      ..lineTo(w - 0.5, foot);
    canvas.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = palette.accentSoft,
    );
  }

  @override
  bool shouldRepaint(_FlarePainter old) =>
      old.palette != palette || old.foot != foot;
}

/// The foot of a held button, which says how wide the button is.
class _Foot extends StatelessWidget {
  const _Foot({this.widthOut});

  final ValueNotifier<double>? widthOut;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final out = widthOut;
        if (out != null && out.value != width) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            out.value = width;
          });
        }
        return CustomPaint(
          painter: _FlarePainter(
            palette: context.amped,
            _ToolButtonState._cell,
          ),
        );
      },
    );
  }
}

/// The small triangle that says there is more under a button.
class _HoldMark extends CustomPainter {
  const _HoldMark({required this.palette});

  final AmpedPalette palette;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(size.width + 4, size.height - 1)
      ..lineTo(size.width + 4, size.height + 4)
      ..lineTo(size.width - 1, size.height + 4)
      ..close(),
    Paint()..color = palette.text,
  );

  @override
  bool shouldRepaint(_HoldMark old) => old.palette != palette;
}
