/// Snapping to guides. A guide is a pixel edge; a place is in picture pixels,
/// with its fraction, and `reach` is how close counts.
library;

/// The guide nearest [at], or null when none is within [reach].
int? guideNear(double at, List<int> guides, double reach) {
  int? found;
  var best = reach;
  for (final guide in guides) {
    final distance = (guide - at).abs();
    if (distance <= best) (found, best) = (guide, distance);
  }
  return found;
}

/// The pixel under [at], or the one touching a guide near it on the same side.
int guidePixel(double at, List<int> guides, double reach) {
  final guide = guideNear(at, guides, reach);
  if (guide == null) return at.floor();
  return at < guide ? guide - 1 : guide;
}

/// The first and last pixel of a drag, so that an end near a guide stops at
/// it: past it for the low end, before it for the high end.
(int, int) guideSpan(
  double from,
  double to,
  List<int> guides,
  double reach,
) {
  final a = guideNear(from, guides, reach);
  final b = guideNear(to, guides, reach);
  // Both at one guide: there is nothing between them to fill.
  if (a != null && a == b) {
    return (guidePixel(from, guides, reach), guidePixel(to, guides, reach));
  }
  final forward = to >= from;
  return (
    a == null ? from.floor() : (forward ? a : a - 1),
    b == null ? to.floor() : (forward ? b - 1 : b),
  );
}

/// How far to move something, so that the nearest of its [edges] lands on a
/// guide within [reach] of it.
double guidePull(List<double> edges, List<int> guides, double reach) {
  var pull = 0.0;
  var best = reach;
  for (final edge in edges) {
    final guide = guideNear(edge, guides, best);
    if (guide == null) continue;
    pull = guide - edge;
    best = pull.abs();
  }
  return pull;
}
