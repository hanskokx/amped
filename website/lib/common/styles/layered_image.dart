import "package:jaspr/dom.dart";

/// Several background images stacked, the first on top.
class LayeredImageStyle implements ImageStyle {
  const LayeredImageStyle(this.layers);

  final List<ImageStyle> layers;

  @override
  String get value => [for (final layer in layers) layer.value].join(", ");
}
