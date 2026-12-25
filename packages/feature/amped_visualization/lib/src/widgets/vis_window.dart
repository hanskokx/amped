import "dart:math";
import "dart:ui" as ui;

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter/widgets.dart";

import "../classes/vis_title_painter.dart";
import "../services/vis_host.dart";

/// A visualization plug-in's picture, scaled to fit (keeping its shape) on
/// black, with the title line over it: inside the skinned visualization
/// window, or filling the screen with no pointer when [fullscreen]. A
/// double-click switches between the two (as does Alt+Enter; Escape leaves
/// fullscreen, see [VisHost]).
class VisWindowContent extends StatelessWidget {
  const VisWindowContent({
    required this.host,
    required this.fullscreen,
    this.showPointer = false,
    super.key,
  });

  final VisHost host;
  final bool fullscreen;
  final bool showPointer;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final top = fullscreen ? host.topInset : 0.0;
        host.resize(
          constraints.maxWidth.toInt(),
          (constraints.maxHeight - top).toInt(),
          fullscreen: fullscreen,
        );
        final ratio = MediaQuery.devicePixelRatioOf(context);
        return GestureDetector(
          onDoubleTap: host.toggleFullscreen,
          child: MouseRegion(
            cursor: fullscreen && !showPointer
                ? SystemMouseCursors.none
                : MouseCursor.defer,
            child: ColoredBox(
              color: const Color(0xFF000000),
              child: ListenableBuilder(
                listenable: Listenable.merge([host.picture, host.status]),
                builder: (context, _) => Padding(
                  padding: EdgeInsets.only(top: top),
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _VisPicturePainter(
                      image: host.picture.value,
                      title: host.overlayTitle,
                      status: switch (host.status.value) {
                        null => null,
                        VisStatus.playing => AppLocalizations.of(
                          context,
                        ).visStatusPlaying,
                        VisStatus.paused => AppLocalizations.of(
                          context,
                        ).visStatusPaused,
                        VisStatus.stopped => AppLocalizations.of(
                          context,
                        ).visStatusStopped,
                      },
                      style: host.overlayStyle,
                      screenTransform: () => _screenTransform(context, ratio),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// How the paint coordinates of [context] map to the screen's own pixels:
/// the scale, and where their origin is. A skinned window is drawn at the
/// skin's size and scaled up, which this takes in.
(double, Offset) _screenTransform(BuildContext context, double ratio) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.attached) return (ratio, Offset.zero);
  final m = box.getTransformTo(null).storage;
  final scale = sqrt(m[0] * m[0] + m[1] * m[1]);
  return (
    (scale > 0 ? scale : 1) * ratio,
    Offset(m[12] * ratio, m[13] * ratio),
  );
}

class _VisPicturePainter extends CustomPainter {
  const _VisPicturePainter({
    required this.image,
    required this.title,
    required this.status,
    required this.style,
    required this.screenTransform,
  });

  final ui.Image? image;
  final String? title;

  /// What playback just did, drawn as the title is.
  final String? status;
  final VisTitleStyle style;
  final (double, Offset) Function() screenTransform;

  @override
  void paint(Canvas canvas, Size size) {
    final image = this.image;
    if (image == null) return;
    final iw = image.width.toDouble(), ih = image.height.toDouble();
    final scale = (size.width / iw) < (size.height / ih)
        ? size.width / iw
        : size.height / ih;
    final dest = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: iw * scale,
      height: ih * scale,
    );
    // Enlarged pixels stay sharp; a picture shrunk into the small window
    // is smoothed, and so is one held to 1080p on a larger screen, which is
    // only a little enlarged and would otherwise show uneven pixels.
    final limited =
        max(iw, ih) >= visMaxLongSide || min(iw, ih) >= visMaxShortSide;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, iw, ih),
      dest,
      Paint()
        ..filterQuality = scale < 1
            ? FilterQuality.medium
            : (limited && scale > 1 ? FilterQuality.low : FilterQuality.none),
    );
    final title = this.title;
    final status = this.status;
    final titled = title != null && title.isNotEmpty;
    if (!titled && status == null) return;
    final (pixels, origin) = screenTransform();
    final area = dest.intersect(Offset.zero & size);
    if (titled) {
      paintVisTitle(
        canvas,
        area,
        title,
        style,
        pixels: pixels,
        origin: origin,
      );
    }
    if (status == null) return;
    // Clear of the title, towards the middle of the picture. A preset fades
    // its title's style out, which the status doesn't follow.
    final away = titled
        ? 2 * visTitleFontSize(style, shortestSide: area.shortestSide)
        : 0.0;
    final shift = style.y > 0.5 ? -away : away;
    canvas
      ..save()
      ..translate(0, shift);
    paintVisTitle(
      canvas,
      area,
      status,
      VisTitleStyle(
        x: style.x,
        y: style.y,
        align: style.align,
        size: style.size,
        color: style.color,
      ),
      pixels: pixels,
      origin: origin.translate(0, shift * pixels),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_VisPicturePainter oldDelegate) =>
      oldDelegate.image != image ||
      oldDelegate.title != title ||
      oldDelegate.status != status ||
      oldDelegate.style != style;
}
