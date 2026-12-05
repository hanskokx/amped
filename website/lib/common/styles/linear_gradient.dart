import 'package:jaspr/dom.dart';

class LinearGradientStyle implements ImageStyle {
  final Angle? angle;
  final List<Color> stops;

  const LinearGradientStyle({
    this.angle,
    required this.stops,
  });

  @override
  String get value {
    final parts = [
      if (angle case final a?) a.value,
      ...stops.map((stop) => stop.value),
    ];
    return 'linear-gradient(${parts.join(', ')})';
  }
}
