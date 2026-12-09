import "package:material_ui/material_ui.dart";

import "../player/equalizer.dart";

/// A small picture of an equalizer curve: the ten bands' gains, left to
/// right, joined by a smooth line over a faint line at 0 dB.
class EqPreview extends StatelessWidget {
  const EqPreview({
    required this.bands,
    this.width = 96,
    this.height = 36,
    super.key,
  });

  /// The bands' slider values, 0..63 (see [Equalizer]).
  final List<int> bands;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: CustomPaint(
        key: const ValueKey("eq-preview"),
        size: Size(width, height),
        painter: EqPreviewPainter(
          bands: bands,
          curve: scheme.primary,
          baseline: scheme.onSurfaceVariant.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}

/// Draws an [EqPreview].
class EqPreviewPainter extends CustomPainter {
  const EqPreviewPainter({
    required this.bands,
    required this.curve,
    required this.baseline,
  });

  final List<int> bands;
  final Color curve;
  final Color baseline;

  /// The curve's points in a box of [size], one per band, as far from the
  /// top as the band is below +12 dB.
  List<Offset> points(Size size) {
    if (bands.isEmpty) return const [];
    const margin = 3.0;
    final span = size.height - margin * 2;
    return [
      for (var i = 0; i < bands.length; i++)
        Offset(
          bands.length == 1
              ? size.width / 2
              : size.width * i / (bands.length - 1),
          margin +
              span *
                  (0.5 -
                      Equalizer.bandDb(bands[i].clamp(0, 63)) / (2 * _maxDb)),
        ),
    ];
  }

  static const double _maxDb = 12;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      Paint()
        ..color = baseline
        ..strokeWidth = 1,
    );
    final spots = points(size);
    if (spots.length < 2) return;
    final path = Path()..moveTo(spots.first.dx, spots.first.dy);
    for (var i = 1; i < spots.length; i++) {
      final from = spots[i - 1];
      final to = spots[i];
      final middle = (from.dx + to.dx) / 2;
      path.cubicTo(middle, from.dy, middle, to.dy, to.dx, to.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = curve
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(EqPreviewPainter old) =>
      old.curve != curve ||
      old.baseline != baseline ||
      old.bands.length != bands.length ||
      !_same(old.bands);

  bool _same(List<int> other) {
    for (var i = 0; i < bands.length; i++) {
      if (other[i] != bands[i]) return false;
    }
    return true;
  }
}
