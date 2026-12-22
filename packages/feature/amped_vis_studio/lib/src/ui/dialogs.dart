import "package:amped_studio_ui/amped_studio_ui.dart" show StudioDialogBox;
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
    return StudioDialogBox(
      title: question.title,
      body: question.body,
      onCancel: () => controller.answer("cancel"),
      actions: [
        for (final choice in question.choices)
          StudioButton(
            label: choice.label,
            autofocus: choice.focused,
            onPressed: () => controller.answer(choice.value),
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
