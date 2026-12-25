import "dart:math";

import "package:flutter/widgets.dart";

import "../model/controller.dart";
import "../model/toast.dart";
import "../theme/colors.dart";
import "../theme/icons.dart";
import "../theme/text.dart";
import "pressable.dart";
import "scope.dart";

/// Where the studio's toasts appear, in the bottom right corner.
///
/// A toast slides up and fades in, waits while a ring around its close button
/// runs down, and slides off to the right. Later toasts stack below earlier
/// ones, overlapping a little.
class ToastStack extends StatelessWidget {
  const ToastStack({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 26),
      child: Align(
        alignment: Alignment.bottomRight,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, toast) in controller.toasts.indexed)
              Transform.translate(
                offset: Offset(0, -10.0 * i),
                child: _Card(
                  key: ObjectKey(toast),
                  toast: toast,
                  controller: controller,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatefulWidget {
  const _Card({required this.toast, required this.controller, super.key});

  final StudioToast toast;
  final StudioController controller;

  @override
  State<_Card> createState() => _CardState();
}

class _CardState extends State<_Card> with TickerProviderStateMixin {
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  )..forward();
  late final AnimationController _out = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late final AnimationController _life = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.toast.kind.seconds),
  );
  double _drag = 0;
  bool _held = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _life
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _leave();
      })
      ..forward();
  }

  void _leave() {
    if (_leaving) return;
    _leaving = true;
    _life.stop();
    _out.forward().whenComplete(() {
      if (mounted) widget.controller.dismiss(widget.toast);
    });
  }

  void _hold(bool value) {
    _held = value;
    if (_leaving) return;
    if (value) {
      _life.stop();
    } else {
      _life.forward();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _out.dispose();
    _life.dispose();
    super.dispose();
  }

  Color get _color => switch (widget.toast.kind) {
    ToastKind.success => context.amped.good,
    ToastKind.info => context.amped.accentSoft,
    ToastKind.warning => context.amped.hot,
    ToastKind.error => context.amped.bad,
  };

  @override
  Widget build(BuildContext context) {
    final toast = widget.toast;
    return AnimatedBuilder(
      animation: Listenable.merge([_in, _out]),
      builder: (context, child) {
        final inward = Curves.easeOut.transform(_in.value);
        final outward = Curves.easeIn.transform(_out.value);
        return Opacity(
          opacity: (inward * (1 - outward)).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(
              _drag + outward * 340 * 1.3,
              (1 - inward) * 18,
            ),
            child: child,
          ),
        );
      },
      child: MouseRegion(
        onEnter: (_) => _hold(true),
        onExit: (_) => _hold(false),
        cursor: SystemMouseCursors.grab,
        child: GestureDetector(
          onHorizontalDragStart: (_) => _life.stop(),
          onHorizontalDragUpdate: (d) => setState(() => _drag += d.delta.dx),
          onHorizontalDragEnd: (_) {
            if (_drag.abs() > 80) {
              _leave();
            } else {
              setState(() => _drag = 0);
              if (!_held) _life.forward();
            }
          },
          child: Container(
            width: 340,
            margin: const EdgeInsets.only(bottom: 0),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: context.amped.dialog,
              border: Border.all(color: context.amped.overlayLine),
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x80000000),
                  blurRadius: 30,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StudioIconView(toast.kind.icon, size: 22, color: _color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        toast.title,
                        style: AmpedText.rem(
                          0.95,
                          weight: FontWeight.w700,
                          color: context.amped.text,
                        ),
                      ),
                      if (toast.message.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          toast.message,
                          style: AmpedText.rem(
                            0.88,
                            color: context.amped.muted,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _CloseRing(life: _life, onPressed: _leave, onHold: _hold),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The close button: a ring that runs down, and an x in its place while it
/// is pointed at.
class _CloseRing extends StatefulWidget {
  const _CloseRing({
    required this.life,
    required this.onPressed,
    required this.onHold,
  });

  final Animation<double> life;
  final VoidCallback onPressed;
  final ValueChanged<bool> onHold;

  @override
  State<_CloseRing> createState() => _CloseRingState();
}

class _CloseRingState extends State<_CloseRing> {
  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: const Offset(4, -2),
      child: Pressable(
        onPressed: widget.onPressed,
        semanticLabel: "Close",
        builder: (context, state) {
          final lit = state.hovered || state.focused;
          return Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: lit ? context.amped.controlHover : null,
              shape: BoxShape.circle,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (!lit)
                  AnimatedBuilder(
                    animation: widget.life,
                    builder: (context, _) => CustomPaint(
                      size: const Size.square(26),
                      painter: _RingPainter(
                        palette: context.amped,
                        widget.life.value,
                      ),
                    ),
                  ),
                if (lit)
                  StudioIconView(
                    StudioIcon.close,
                    size: 14,
                    color: context.amped.text,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.spent, {required this.palette});

  final AmpedPalette palette;

  final double spent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.width / 2 - 2,
    );
    canvas.drawArc(
      rect,
      0,
      2 * pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = palette.track,
    );
    canvas.drawArc(
      rect,
      -pi / 2,
      2 * pi * (1 - spent),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = palette.muted,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.palette != palette || old.spent != spent;
}
