import 'package:jaspr/dom.dart';

class LinearGradientStyle implements ImageStyle {
  /// e.g., 'to bottom right' or '135deg'
  final String? directionOrAngle;

  /// e.g., ['#00c6ff 0%', '#0072ff 100%']
  final List<String> stops;

  const LinearGradientStyle({
    this.directionOrAngle,
    required this.stops,
  });

  @override
  String get value {
    final parts = [
      if (directionOrAngle != null && directionOrAngle!.isNotEmpty) directionOrAngle!,
      ...stops,
    ];
    return 'linear-gradient(${parts.join(', ')})';
  }
}
