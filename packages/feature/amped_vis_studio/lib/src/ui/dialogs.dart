import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "../model/toast.dart";
import "../theme/colors.dart";
import "../theme/text.dart";
import "buttons.dart";
import "scope.dart";

/// A question the studio asks in a box over the page.
class QuestionDialog extends StatelessWidget {
  const QuestionDialog({required this.question, super.key});

  final StudioQuestion question;

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.read(context);
    return Stack(
      children: [
        // Nothing behind the box takes a click.
        Positioned.fill(
          child: ColoredBox(
            color: AmpedColors.backdrop,
            child: GestureDetector(behavior: HitTestBehavior.opaque),
          ),
        ),
        Center(
          child: FocusScope(
            autofocus: true,
            child: Focus(
              onKeyEvent: (node, event) {
                if (event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.escape) {
                  controller.answer("cancel");
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: LayoutBuilder(
                builder: (context, box) => Container(
                  width: box.maxWidth - 32 < 520 ? box.maxWidth - 32 : 520,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AmpedColors.dialog,
                    border: Border.all(color: AmpedColors.overlayLine),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0xB3000000),
                        blurRadius: 80,
                        offset: Offset(0, 30),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        question.title,
                        style: AmpedText.rem(
                          1.5,
                          weight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(question.body, style: AmpedText.base),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final choice in question.choices)
                            StudioButton(
                              label: choice.label,
                              autofocus: choice.focused,
                              onPressed: () => controller.answer(choice.value),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// What covers the window while a file is dragged over it: a target to drop
/// on, which says what may be dropped.
class DropNote extends StatelessWidget {
  const DropNote({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.of(context);
    return IgnorePointer(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AmpedColors.dropZone,
            borderRadius: BorderRadius.circular(18),
          ),
          child: CustomPaint(
            foregroundPainter: const _DashedBorder(),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    "assets/preset-file.png",
                    package: "amped_vis_studio",
                    width: 48,
                    height: 48,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    controller.features.dropTitle,
                    style: AmpedText.rem(1.4, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    controller.features.dropHint,
                    textAlign: TextAlign.center,
                    style: AmpedText.rem(0.95, color: AmpedColors.muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(18),
        ).deflate(1.5),
      );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = AmpedColors.accentSoft;
    for (final metric in path.computeMetrics()) {
      var at = 0.0;
      while (at < metric.length) {
        canvas.drawPath(metric.extractPath(at, at + 9), paint);
        at += 15;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => false;
}

/// A boxed message above the editor.
class StudioBanner extends StatelessWidget {
  const StudioBanner({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AmpedColors.banner,
        border: Border.all(color: AmpedColors.hot),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: children,
      ),
    );
  }
}

/// The banners above the studio, for what the host has to say about the
/// work.
class StudioBanners extends StatelessWidget {
  const StudioBanners({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (controller.keptElsewhere)
          Semantics(
            liveRegion: true,
            child: StudioBanner(
              children: [
                const Text(
                  "This draft changed in another tab, so this one has "
                  "stopped saving it.",
                  style: AmpedText.base,
                ),
                StudioButton(
                  label: "Keep this tab’s version",
                  onPressed: () => controller.resolveElsewhere(keepMine: true),
                ),
                StudioButton(
                  label: "Load the other one",
                  onPressed: () => controller.resolveElsewhere(keepMine: false),
                ),
              ],
            ),
          ),
        if (controller.notKept)
          Semantics(
            liveRegion: true,
            child: const StudioBanner(
              children: [
                Text(
                  "This browser isn’t keeping your work. Download it before "
                  "you leave.",
                  style: AmpedText.base,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
