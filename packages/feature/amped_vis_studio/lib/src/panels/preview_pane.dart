import "dart:ui" as ui;

import "package:amped_preset/amped_preset.dart";
import "package:flutter/scheduler.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "../model/controller.dart";
import "../model/session.dart";
import "../preview/title_painter.dart";
import "../theme/colors.dart";
import "../theme/icons.dart";
import "../theme/text.dart";
import "../ui/buttons.dart";
import "../ui/fields.dart";
import "../ui/panel.dart";
import "../ui/scope.dart";
import "../ui/tool_button.dart";

/// The preset running, and the buttons that run it. A preset's error takes
/// the screen's place until the code is fixed.
class PreviewPane extends StatelessWidget {
  const PreviewPane({required this.session, this.fill = false, super.key});

  final StudioSession session;

  /// Whether the pane fills the height it is given, as in the expanded
  /// layout, rather than taking its own.
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.amped.card,
        border: Border.all(color: context.amped.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (fill)
            Expanded(child: _Screen(session: session, fill: true))
          else
            _Screen(session: session, fill: false),
          ListenableBuilder(
            listenable: session,
            builder: (context, _) => session.overBudget
                ? const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Hint(
                      "The shapes reached the drawing limit, 8 times the "
                      "picture’s pixels, so the rest of this frame was left "
                      "out, as Amped would.",
                      hot: true,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(height: 10),
          _Buttons(session: session),
        ],
      ),
    );
    if (fill) return box;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        box,
        _Handle(session: session),
      ],
    );
  }
}

class _Buttons extends StatelessWidget {
  const _Buttons({required this.session});

  final StudioSession session;

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([session, controller]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final narrow = box.maxWidth < 560;
          final stats = Text(
            session.stats,
            textAlign: narrow ? TextAlign.left : TextAlign.right,
            style: AmpedText.rem(0.8, color: context.amped.muted).copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          );
          final row = Row(
            children: [
              ToolButton(
                label: session.paused ? "Play" : "Pause",
                icon: StudioIcon.pause,
                pressedIcon: StudioIcon.play,
                lit: session.paused,
                onPressed: () => session.setPaused(!session.paused),
              ),
              ToolButton(
                label: "Restart",
                icon: StudioIcon.restart,
                onPressed: session.restart,
              ),
              ToolButton(
                label: controller.maximized ? "Exit fullscreen" : "Fullscreen",
                icon: StudioIcon.fullscreen,
                pressedIcon: StudioIcon.exitFullscreen,
                lit: controller.maximized,
                onPressed: controller.toggleMaximized,
              ),
              const SizedBox(width: 8),
              StudioCheckbox(
                value: session.fullSize,
                onChanged: (on) => session.setFullSize(value: on),
                label: "Full resolution",
                style: AmpedText.rem(0.9, color: context.amped.text),
              ),
              if (!narrow) ...[
                const SizedBox(width: 12),
                Expanded(child: stats),
              ],
            ],
          );
          if (!narrow) return row;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [row, const SizedBox(height: 8), stats],
          );
        },
      ),
    );
  }
}

/// The screen: the picture, or why there isn't one.
class _Screen extends StatelessWidget {
  const _Screen({required this.session, required this.fill});

  final StudioSession session;
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([session, controller]),
      builder: (context, _) {
        final stopped = session.panel != null;
        final inFront = controller.maximized;
        final Widget content;
        if (stopped) {
          content = ErrorPanel(session: session, scrolls: fill);
        } else if (inFront) {
          content = const SizedBox.expand();
        } else {
          content = StageView(session: session, expandedExit: false);
        }
        final decorated = DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFF000000),
            border: Border.all(
              color: stopped ? context.amped.bad : context.amped.line,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: content,
          ),
        );
        if (fill) return decorated;
        if (stopped) {
          return ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 240),
            child: decorated,
          );
        }
        return LayoutBuilder(
          builder: (context, box) => SizedBox(
            height: controller.stageHeight ?? box.maxWidth * 9 / 16,
            child: decorated,
          ),
        );
      },
    );
  }
}

/// The picture, drawn at the size of its room. It keeps the preview going.
class StageView extends StatefulWidget {
  const StageView({
    required this.session,
    required this.expandedExit,
    super.key,
  });

  final StudioSession session;

  /// Whether it covers the window, with a button to leave that.
  final bool expandedExit;

  @override
  State<StageView> createState() => _StageViewState();
}

class _StageViewState extends State<StageView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  void _tick(Duration elapsed) {
    final session = widget.session;
    final seconds = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (session.active) session.tick(seconds);
  }

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        session
          ..stageSize = Size(box.maxWidth, box.maxHeight)
          ..pixelRatio = ratio;
        return Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              image: true,
              label: "The preset running",
              child: ListenableBuilder(
                listenable: session,
                builder: (context, _) => CustomPaint(
                  painter: _PicturePainter(
                    picture: session.picture,
                    title: session.pictureTitle,
                    style: session.titleStyle,
                    pixels: ratio,
                    version: session.frameNumber,
                  ),
                ),
              ),
            ),
            if (widget.expandedExit)
              Positioned(
                top: 10,
                right: 10,
                child: _Faint(
                  child: StudioButton(
                    label: "Exit fullscreen",
                    icon: StudioIcon.exitFullscreen,
                    onPressed: StudioScope.of(context).toggleMaximized,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Faint extends StatefulWidget {
  const _Faint({required this.child});

  final Widget child;

  @override
  State<_Faint> createState() => _FaintState();
}

class _FaintState extends State<_Faint> {
  bool _in = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _in = true),
    onExit: (_) => setState(() => _in = false),
    child: Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (on) => setState(() => _in = on),
      child: Opacity(opacity: _in ? 1 : 0.35, child: widget.child),
    ),
  );
}

class _PicturePainter extends CustomPainter {
  const _PicturePainter({
    required this.picture,
    required this.title,
    required this.style,
    required this.pixels,
    required this.version,
  });

  final ui.Image? picture;
  final String? title;
  final VisTitleStyle style;
  final double pixels;
  final int version;

  @override
  void paint(Canvas canvas, Size size) {
    final image = picture;
    if (image == null || image.width == 0) return;
    final target = Offset.zero & size;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      target,
      Paint()..filterQuality = FilterQuality.medium,
    );
    final line = title;
    if (line != null && line.isNotEmpty) {
      paintVisTitle(canvas, target, line, style, pixels: pixels);
    }
  }

  @override
  bool shouldRepaint(_PicturePainter old) =>
      old.version != version || old.picture != picture || old.pixels != pixels;
}

/// The grip under the preview, dragged to make its screen taller or
/// shorter.
class _Handle extends StatefulWidget {
  const _Handle({required this.session});

  final StudioSession session;

  @override
  State<_Handle> createState() => _HandleState();
}

class _HandleState extends State<_Handle> {
  bool _lit = false;
  bool _focused = false;
  double _start = 0;
  double _startHeight = 0;

  double _current(StudioController controller, double width) =>
      controller.stageHeight ?? width * 9 / 16;

  void _place(StudioController controller, double height) {
    final most = MediaQuery.sizeOf(context).height * 1.2;
    controller.setStageHeight(height.clamp(140.0, most));
  }

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.of(context);
    return LayoutBuilder(
      builder: (context, box) => Focus(
        onFocusChange: (on) => setState(() => _focused = on),
        onKeyEvent: (node, event) {
          if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
            return KeyEventResult.ignored;
          }
          final now = _current(controller, box.maxWidth - 26);
          if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
            _place(controller, now - 24);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            _place(controller, now + 24);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Semantics(
          label: "Resize the preview",
          child: MouseRegion(
            cursor: SystemMouseCursors.resizeRow,
            onEnter: (_) => setState(() => _lit = true),
            onExit: (_) => setState(() => _lit = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragStart: (details) {
                _start = details.globalPosition.dy;
                _startHeight = _current(controller, box.maxWidth - 26);
              },
              onVerticalDragUpdate: (details) => _place(
                controller,
                _startHeight + details.globalPosition.dy - _start,
              ),
              onDoubleTap: () => controller.setStageHeight(null),
              child: SizedBox(
                height: 16,
                child: CustomPaint(
                  painter: _GripPainter(
                    palette: context.amped,
                    lit: _lit || _focused,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GripPainter extends CustomPainter {
  const _GripPainter({required this.palette, required this.lit});

  final AmpedPalette palette;

  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    if (lit) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          0,
          3,
          size.width,
          size.height - 3,
          const Radius.circular(5),
        ),
        Paint()..color = palette.accent.withValues(alpha: 0.45),
      );
    }
    final dot = Paint()..color = lit ? palette.text : palette.muted;
    final center = Offset(size.width / 2, size.height / 2);
    for (var row = 0; row < 2; row++) {
      for (var column = 0; column < 4; column++) {
        canvas.drawCircle(
          center + Offset((column - 1.5) * 6, (row - 0.5) * 4),
          1,
          dot,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GripPainter old) =>
      old.palette != palette || old.lit != lit;
}

/// Why the preview stopped, in the screen's place.
class ErrorPanel extends StatelessWidget {
  const ErrorPanel({required this.session, required this.scrolls, super.key});

  final StudioSession session;

  /// Whether the screen is as tall as its room, so the panel scrolls in it,
  /// where it otherwise grows to fit up to most of the window.
  final bool scrolls;

  @override
  Widget build(BuildContext context) {
    final panel = session.panel;
    if (panel == null) return const SizedBox.shrink();
    final maxHeight = MediaQuery.sizeOf(context).height * 0.8;
    final body = Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            panel.heading,
            style: AmpedText.rem(
              1.15,
              color: context.amped.bad,
              weight: FontWeight.w700,
              height: 1.2,
            ),
          ),
          if (panel.where != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                panel.where!,
                style: AmpedText.rem(1, color: context.amped.muted),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              panel.message,
              style: AmpedText.rem(
                1.05,
                weight: FontWeight.w700,
                color: context.amped.text,
              ),
            ),
          ),
          if (panel.excerpt != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: context.amped.code,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Text(
                    panel.excerpt!,
                    softWrap: false,
                    style: AmpedText.code(
                      size: 13,
                      lineHeight: 19.5,
                      color: context.amped.text,
                    ),
                  ),
                ),
              ),
            ),
          if (panel.help != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                panel.help!,
                style: AmpedText.rem(1, color: context.amped.text),
              ),
            ),
          if (panel.after != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Hint(panel.after!),
            ),
          if (panel.canGo)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: StudioButton(
                label: "Go to the line",
                icon: StudioIcon.goToLine,
                onPressed: session.goToError,
              ),
            ),
          if (panel.canRetry)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: StudioButton(
                label: "Restart the preview",
                icon: StudioIcon.restart,
                onPressed: session.restart,
              ),
            ),
        ],
      ),
    );
    final scrolled = SingleChildScrollView(child: body);
    return Container(
      color: context.amped.errorPanel,
      width: double.infinity,
      child: scrolls
          ? scrolled
          : ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: scrolled,
            ),
    );
  }
}
