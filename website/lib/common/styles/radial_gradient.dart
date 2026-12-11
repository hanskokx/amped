import "package:jaspr/dom.dart";

/// A gradient that spreads out from a point, which fades to its last stop at
/// the nearest edge of the box.
class RadialGradientStyle implements ImageStyle {
  const RadialGradientStyle({required this.stops, this.x = const Unit.percent(50), this.y = const Unit.percent(50)});

  final List<Color> stops;

  /// Where the gradient is centered.
  final Unit x;
  final Unit y;

  @override
  String get value =>
      'radial-gradient(closest-side at ${x.value} ${y.value}, ${[for (final s in stops) s.value].join(', ')})';
}
