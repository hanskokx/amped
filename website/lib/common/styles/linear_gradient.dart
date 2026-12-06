import 'package:jaspr/dom.dart';

class LinearGradientStyle implements ImageStyle {
  final Angle? angle;
  final List<Color> stops;

  /// Where each of [stops] sits along the gradient, in the same order. Left
  /// out, the stops are spread evenly.
  final List<Unit>? positions;

  const LinearGradientStyle({
    this.angle,
    required this.stops,
    this.positions,
  }) : assert(positions == null || positions.length == stops.length);

  @override
  String get value {
    final parts = [
      if (angle case final a?) a.value,
      for (final (i, stop) in stops.indexed)
        if (positions case final p?) '${stop.value} ${p[i].value}' else stop.value,
    ];
    return 'linear-gradient(${parts.join(', ')})';
  }
}
