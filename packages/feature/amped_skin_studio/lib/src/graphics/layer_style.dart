import "dart:math";
import "dart:typed_data";

import "package:flutter/foundation.dart";

import "bitmap_document.dart";
import "selection.dart";

/// The effects a layer can have, in the order they are listed, the topmost
/// first.
enum EffectKind {
  bevel,
  stroke,
  innerShadow,
  innerGlow,
  satin,
  colorOverlay,
  gradientOverlay,
  outerGlow,
  dropShadow,
}

/// Where a stroke lies on the edge it follows.
enum StrokePosition { outside, inside, center }

/// The settings of one effect; which of them matter depends on its [kind].
@immutable
class LayerEffect {
  const LayerEffect({
    required this.kind,
    this.enabled = true,
    this.color = 0xFF000000,
    this.color2 = 0xFFFFFFFF,
    this.blend = LayerBlend.normal,
    this.opacity = 1,
    this.angle = 120,
    this.distance = 0,
    this.size = 0,
    this.spread = 0,
    this.position = StrokePosition.outside,
  });

  /// An effect of [kind] as it starts out, at the sizes of a skin's bitmaps.
  factory LayerEffect.of(EffectKind kind) => switch (kind) {
    EffectKind.dropShadow => const LayerEffect(
      kind: EffectKind.dropShadow,
      blend: LayerBlend.multiply,
      opacity: 0.75,
      distance: 3,
      size: 3,
    ),
    EffectKind.innerShadow => const LayerEffect(
      kind: EffectKind.innerShadow,
      blend: LayerBlend.multiply,
      opacity: 0.75,
      distance: 2,
      size: 2,
    ),
    EffectKind.outerGlow => const LayerEffect(
      kind: EffectKind.outerGlow,
      color: 0xFFFFFFBE,
      blend: LayerBlend.screen,
      opacity: 0.75,
      size: 3,
    ),
    EffectKind.innerGlow => const LayerEffect(
      kind: EffectKind.innerGlow,
      color: 0xFFFFFFBE,
      blend: LayerBlend.screen,
      opacity: 0.75,
      size: 3,
    ),
    EffectKind.bevel => const LayerEffect(
      kind: EffectKind.bevel,
      color: 0xFFFFFFFF,
      color2: 0xFF000000,
      opacity: 0.75,
      size: 3,
    ),
    EffectKind.satin => const LayerEffect(
      kind: EffectKind.satin,
      blend: LayerBlend.multiply,
      opacity: 0.5,
      angle: 19,
      distance: 4,
      size: 4,
    ),
    EffectKind.colorOverlay => const LayerEffect(
      kind: EffectKind.colorOverlay,
      color: 0xFFFF0000,
    ),
    EffectKind.gradientOverlay => const LayerEffect(
      kind: EffectKind.gradientOverlay,
      color: 0xFF000000,
      angle: 90,
    ),
    EffectKind.stroke => const LayerEffect(
      kind: EffectKind.stroke,
      color: 0xFF000000,
      size: 1,
    ),
  };

  /// The most a shadow can fall, or an effect spread, in pixels.
  static const double maxReach = 100;

  final EffectKind kind;
  final bool enabled;

  /// Its color; the start of a gradient and the light of a bevel.
  final int color;

  /// The end of a gradient and the shade of a bevel.
  final int color2;
  final LayerBlend blend;
  final double opacity;

  /// Where the light or the gradient comes from, in degrees anticlockwise from
  /// the right.
  final double angle;

  /// How far a shadow falls, in pixels.
  final double distance;

  /// How far it spreads or how thick it is, in pixels.
  final double size;

  /// From 0 to 1, how much of [size] is solid rather than fading.
  final double spread;
  final StrokePosition position;

  LayerEffect copyWith({
    bool? enabled,
    int? color,
    int? color2,
    LayerBlend? blend,
    double? opacity,
    double? angle,
    double? distance,
    double? size,
    double? spread,
    StrokePosition? position,
  }) => LayerEffect(
    kind: kind,
    enabled: enabled ?? this.enabled,
    color: color ?? this.color,
    color2: color2 ?? this.color2,
    blend: blend ?? this.blend,
    opacity: opacity ?? this.opacity,
    angle: angle ?? this.angle,
    distance: distance ?? this.distance,
    size: size ?? this.size,
    spread: spread ?? this.spread,
    position: position ?? this.position,
  );

  Map<String, Object?> _toJson() => {
    "enabled": enabled,
    "color": color,
    "color2": color2,
    "blend": blend.name,
    "opacity": opacity,
    "angle": angle,
    "distance": distance,
    "size": size,
    "spread": spread,
    "position": position.name,
  };

  factory LayerEffect._fromJson(EffectKind kind, Map<String, Object?> json) {
    final start = LayerEffect.of(kind);
    double number(String key, double other) =>
        (json[key] as num?)?.toDouble() ?? other;
    return LayerEffect(
      kind: kind,
      enabled: json["enabled"] != false,
      color: json["color"] as int? ?? start.color,
      color2: json["color2"] as int? ?? start.color2,
      blend: LayerBlend.values.asNameMap()[json["blend"]] ?? start.blend,
      opacity: number("opacity", start.opacity).clamp(0, 1),
      angle: number("angle", start.angle),
      // A file can say anything; these decide how much work drawing is.
      distance: number("distance", start.distance).clamp(0, maxReach),
      size: number("size", start.size).clamp(0, maxReach),
      spread: number("spread", start.spread).clamp(0, 1),
      position:
          StrokePosition.values.asNameMap()[json["position"]] ?? start.position,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LayerEffect &&
      other.kind == kind &&
      mapEquals(other._toJson(), _toJson());

  @override
  int get hashCode => Object.hashAll([kind, ..._toJson().values]);
}

/// A layer's effects. They are drawn from the layer each time it is shown, and
/// never change its pixels.
@immutable
class LayerStyle {
  const LayerStyle(this.effects, {this.visible = true});

  /// The style copied last, to be pasted on another layer.
  static LayerStyle? copied;

  final Map<EffectKind, LayerEffect> effects;

  /// Whether any of them show.
  final bool visible;

  /// The effects that are drawn.
  Iterable<LayerEffect> get shown =>
      visible ? effects.values.where((effect) => effect.enabled) : const [];

  LayerStyle copyWith({
    Map<EffectKind, LayerEffect>? effects,
    bool? visible,
  }) => LayerStyle(
    effects ?? this.effects,
    visible: visible ?? this.visible,
  );

  /// With [effect] in place of the one of its kind, if any.
  LayerStyle withEffect(LayerEffect effect) =>
      copyWith(effects: {...effects, effect.kind: effect});

  /// Without the effect of [kind]; null when none is left.
  LayerStyle? without(EffectKind kind) {
    final left = {...effects}..remove(kind);
    return left.isEmpty ? null : copyWith(effects: left);
  }

  Map<String, Object?> toJson() => {
    if (!visible) "visible": false,
    "effects": {
      // In one order, so that the same style is always written the same.
      for (final kind in EffectKind.values)
        if (effects[kind] case final effect?) kind.name: effect._toJson(),
    },
  };

  static LayerStyle? fromJson(Map<String, Object?> json) {
    final saved = json["effects"];
    if (saved is! Map<String, Object?>) return null;
    final effects = {
      for (final kind in EffectKind.values)
        if (saved[kind.name] case final Map<String, Object?> effect)
          kind: LayerEffect._fromJson(kind, effect),
    };
    return effects.isEmpty
        ? null
        : LayerStyle(effects, visible: json["visible"] != false);
  }

  @override
  bool operator ==(Object other) =>
      other is LayerStyle &&
      other.visible == visible &&
      mapEquals(other.effects, effects);

  @override
  int get hashCode => Object.hash(visible, Object.hashAll(effects.values));
}

/// One thing to lay over what is below, in the drawing of a styled layer.
typedef StylePass = ({Uint32List pixels, LayerBlend blend});

/// A styled layer as it is drawn: what goes behind it, itself with what is
/// drawn inside it, and what goes over it.
typedef StyledLayer = ({
  List<StylePass> behind,
  Uint32List content,
  List<StylePass> over,
});

/// Draws [style] on [pixels], of which [mask] shows a part; null for all.
///
/// Only the part of the picture the effects can reach is worked on, so that
/// the cost goes with what the layer covers.
StyledLayer drawStyle(
  LayerStyle style,
  Uint32List pixels,
  Uint8List? mask,
  int width,
  int height,
) {
  var left = width, top = height, right = 0, bottom = 0;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final i = y * width + x;
      if (pixels[i] >>> 24 == 0 || mask?[i] == 0) continue;
      left = min(left, x);
      right = max(right, x + 1);
      top = min(top, y);
      bottom = max(bottom, y + 1);
    }
  }
  final reach = style.shown.fold<int>(
    0,
    (most, e) => max(most, (e.size * 2 + e.distance).ceil() + 4),
  );
  left = max(0, left - reach);
  top = max(0, top - reach);
  right = min(width, right + reach);
  bottom = min(height, bottom + reach);
  final across = right - left, down = bottom - top;
  // Nothing covered, or too much of the picture to gain anything.
  if (across <= 0 || down <= 0 || across * down >= width * height) {
    return drawStyleWhole(style, pixels, mask, width, height);
  }
  Uint32List cut(Uint32List from) => Uint32List.fromList([
    for (var y = top; y < bottom; y++)
      ...Uint32List.sublistView(from, y * width + left, y * width + right),
  ]);
  Uint32List put(Uint32List part, Uint32List onto) {
    for (var y = 0; y < down; y++) {
      final start = (y + top) * width + left;
      onto.setRange(start, start + across, part, y * across);
    }
    return onto;
  }

  final drawn = drawStyleWhole(
    style,
    cut(pixels),
    mask == null
        ? null
        : Uint8List.fromList([
            for (var y = top; y < bottom; y++)
              ...Uint8List.sublistView(
                mask,
                y * width + left,
                y * width + right,
              ),
          ]),
    across,
    down,
  );
  List<StylePass> placed(List<StylePass> passes) => [
    for (final pass in passes)
      (pixels: put(pass.pixels, Uint32List(width * height)), blend: pass.blend),
  ];
  return (
    behind: placed(drawn.behind),
    content: put(drawn.content, Uint32List(width * height)),
    over: placed(drawn.over),
  );
}

/// [drawStyle], worked out over all of the picture.
@visibleForTesting
StyledLayer drawStyleWhole(
  LayerStyle style,
  Uint32List pixels,
  Uint8List? mask,
  int width,
  int height,
) {
  final alpha = Uint8List.fromList([
    for (var i = 0; i < pixels.length; i++)
      (pixels[i] >>> 24) * (mask?[i] ?? 255) ~/ 255,
  ]);
  final shape = _Shape(alpha, width, height);
  final content = Uint32List.fromList([
    for (var i = 0; i < pixels.length; i++)
      (pixels[i] & 0x00FFFFFF) | (alpha[i] << 24),
  ]);
  final behind = <StylePass>[];
  final over = <StylePass>[];
  final effects = {for (final effect in style.shown) effect.kind: effect};

  Uint32List colored(int color, int Function(int i) coverage) =>
      Uint32List.fromList([
        for (var i = 0; i < alpha.length; i++)
          (color & 0x00FFFFFF) | (coverage(i) << 24),
      ]);
  // Mixes a color into the layer, as far as [amount] says at each pixel.
  void tint(
    int Function(int i) color,
    LayerBlend blend,
    double opacity,
    int Function(int i) amount,
  ) {
    for (var i = 0; i < content.length; i++) {
      final part = amount(i) / 255 * opacity;
      if (part <= 0 || alpha[i] == 0) continue;
      var out = content[i] & 0xFF000000;
      for (final shift in const [16, 8, 0]) {
        final under = (content[i] >> shift) & 0xFF;
        final mixed = blend.mix((color(i) >> shift) & 0xFF, under);
        out |= (under + (mixed - under) * part).round() << shift;
      }
      content[i] = out;
    }
  }

  // From the bottom of the list up.
  for (final kind in [EffectKind.dropShadow, EffectKind.outerGlow]) {
    final effect = effects[kind];
    if (effect == null) continue;
    final cast = shape.cast(effect);
    behind.add((
      pixels: colored(
        effect.color,
        // The layer itself keeps the light off what is behind it.
        (i) => (cast[i] * (255 - alpha[i]) / 255 * effect.opacity).round(),
      ),
      blend: effect.blend,
    ));
  }
  if (effects[EffectKind.gradientOverlay] case final effect?) {
    final along = shape.along(effect.angle);
    int color(int i) {
      var out = 0xFF000000;
      for (final shift in const [16, 8, 0]) {
        final from = (effect.color >> shift) & 0xFF;
        final to = (effect.color2 >> shift) & 0xFF;
        out |= (from + (to - from) * along(i)).round() << shift;
      }
      return out;
    }

    tint(color, effect.blend, effect.opacity, (_) => 255);
  }
  if (effects[EffectKind.colorOverlay] case final effect?) {
    tint((_) => effect.color, effect.blend, effect.opacity, (_) => 255);
  }
  if (effects[EffectKind.satin] case final effect?) {
    final sheen = shape.satin(effect);
    tint((_) => effect.color, effect.blend, effect.opacity, (i) => sheen[i]);
  }
  for (final kind in [EffectKind.innerGlow, EffectKind.innerShadow]) {
    final effect = effects[kind];
    if (effect == null) continue;
    final cast = shape.inner(effect);
    tint((_) => effect.color, effect.blend, effect.opacity, (i) => cast[i]);
  }
  if (effects[EffectKind.bevel] case final effect?) {
    final light = shape.bevel(effect);
    tint(
      (i) => light[i] > 0 ? effect.color : effect.color2,
      effect.blend,
      effect.opacity,
      (i) => (light[i].abs() * 255).round(),
    );
  }
  if (effects[EffectKind.stroke] case final effect?) {
    final line = shape.stroke(effect);
    over.add((
      pixels: colored(
        effect.color,
        (i) => (line[i] * effect.opacity).round(),
      ),
      blend: effect.blend,
    ));
  }
  return (behind: behind, content: content, over: over);
}

/// The coverage of a layer, and what effects make of it. It is worked on with
/// a clear border, so that the picture's edge is an edge of the layer too.
class _Shape {
  _Shape(this.alpha, this.width, this.height);

  final Uint8List alpha;
  final int width;
  final int height;

  // The coverage with a border of [pad] pixels round it, moved by [dx] and [dy].
  Uint8List _padded(int pad, {int dx = 0, int dy = 0, bool invert = false}) {
    final across = width + pad * 2;
    final out = Uint8List(across * (height + pad * 2));
    if (invert) out.fillRange(0, out.length, 255);
    for (var y = 0; y < height; y++) {
      final row = y + pad + dy;
      if (row < 0 || row >= height + pad * 2) continue;
      for (var x = 0; x < width; x++) {
        final column = x + pad + dx;
        if (column < 0 || column >= across) continue;
        final value = alpha[y * width + x];
        out[row * across + column] = invert ? 255 - value : value;
      }
    }
    return out;
  }

  Uint8List _cropped(Uint8List padded, int pad) {
    final across = width + pad * 2;
    return Uint8List.fromList([
      for (var y = 0; y < height; y++)
        for (var x = 0; x < width; x++) padded[(y + pad) * across + x + pad],
    ]);
  }

  (int, int) _offset(LayerEffect effect) {
    final angle = effect.angle * pi / 180;
    // Away from the light.
    return (
      (-cos(angle) * effect.distance).round(),
      (sin(angle) * effect.distance).round(),
    );
  }

  // [values] grown by the solid part of the effect's size and faded over the
  // rest of it.
  Uint8List _spread(Uint8List values, int across, LayerEffect effect) {
    final down = values.length ~/ across;
    final solid = effect.size * effect.spread;
    var out = values;
    if (solid > 0) {
      final far = _distances(values, across, down, (v) => v >= 128);
      out = Uint8List.fromList([
        for (var i = 0; i < values.length; i++)
          max(values[i], ((solid + 0.5 - far[i]).clamp(0, 1) * 255).round()),
      ]);
    }
    final soft = effect.size - solid;
    return soft > 0 ? featherValues(out, across, down, soft / 2) : out;
  }

  int _room(LayerEffect effect) =>
      (effect.size * 2 + effect.distance).ceil() + 2;

  /// What the layer casts around itself.
  Uint8List cast(LayerEffect effect) {
    final pad = _room(effect);
    final (dx, dy) = _offset(effect);
    final values = _padded(pad, dx: dx, dy: dy);
    return _cropped(_spread(values, width + pad * 2, effect), pad);
  }

  /// What the layer's edge casts into it.
  Uint8List inner(LayerEffect effect) {
    final pad = _room(effect);
    final (dx, dy) = _offset(effect);
    final values = _padded(pad, dx: dx, dy: dy, invert: true);
    return _cropped(_spread(values, width + pad * 2, effect), pad);
  }

  Uint8List satin(LayerEffect effect) {
    final pad = _room(effect);
    final (dx, dy) = _offset(effect);
    Uint8List soft(int sx, int sy) => featherValues(
      _padded(pad, dx: sx, dy: sy),
      width + pad * 2,
      height + pad * 2,
      effect.size / 2,
    );
    final one = soft(dx, dy), other = soft(-dx, -dy);
    // Inverted, as it starts out: strongest where the two agree.
    return _cropped(
      Uint8List.fromList([
        for (var i = 0; i < one.length; i++) 255 - (one[i] - other[i]).abs(),
      ]),
      pad,
    );
  }

  /// How much each pixel is lit, above zero, or shaded, below it.
  Float64List bevel(LayerEffect effect) {
    final pad = _room(effect);
    final across = width + pad * 2;
    final tall = featherValues(
      _padded(pad),
      across,
      height + pad * 2,
      max(1, effect.size / 2),
    );
    final angle = effect.angle * pi / 180;
    final (lx, ly) = (cos(angle), -sin(angle));
    final out = Float64List(width * height);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final at = (y + pad) * across + x + pad;
        // The layer rises towards its middle, so a side that rises away from
        // the light faces it.
        final gx = tall[at + 1] - tall[at - 1];
        final gy = tall[at + across] - tall[at - across];
        out[y * width + x] = ((gx * lx + gy * ly) / -255 * effect.size / 2)
            .clamp(-1, 1)
            .toDouble();
      }
    }
    return out;
  }

  Uint8List stroke(LayerEffect effect) {
    final pad = _room(effect);
    final across = width + pad * 2;
    final down = height + pad * 2;
    final values = _padded(pad);
    final (outer, inner) = switch (effect.position) {
      StrokePosition.outside => (effect.size, 0.0),
      StrokePosition.inside => (0.0, effect.size),
      StrokePosition.center => (effect.size / 2, effect.size / 2),
    };
    final toShape = _distances(values, across, down, (v) => v >= 128);
    final toGap = _distances(values, across, down, (v) => v < 128);
    int part(double reach, double far) =>
        ((reach + 1 - far).clamp(0, 1) * 255).round();
    return _cropped(
      Uint8List.fromList([
        for (var i = 0; i < values.length; i++)
          values[i] < 128 ? part(outer, toShape[i]) : part(inner, toGap[i]),
      ]),
      pad,
    );
  }

  /// How far along a gradient at [degrees] each pixel is, from 0 to 1, over the
  /// box of what the layer covers.
  double Function(int i) along(double degrees) {
    final angle = degrees * pi / 180;
    final (ax, ay) = (cos(angle), -sin(angle));
    var low = double.infinity, high = -double.infinity;
    double at(int i) => (i % width) * ax + (i ~/ width) * ay;
    for (var i = 0; i < alpha.length; i++) {
      if (alpha[i] == 0) continue;
      final value = at(i);
      low = min(low, value);
      high = max(high, value);
    }
    final span = high - low;
    return (i) => span > 0 ? ((at(i) - low) / span).clamp(0, 1) : 0;
  }
}

// How far each pixel is from the nearest one [inside] takes, by the two passes
// of Felzenszwalb and Huttenlocher.
Float64List _distances(
  Uint8List values,
  int width,
  int height,
  bool Function(int value) inside,
) {
  const far = 1e12;
  final squared = Float64List.fromList([
    for (final value in values) inside(value) ? 0 : far,
  ]);
  final longest = max(width, height);
  final line = Float64List(longest);
  final spot = Int32List(longest);
  final edge = Float64List(longest + 1);
  void pass(int lines, int length, int step, int stride) {
    for (var l = 0; l < lines; l++) {
      final first = l * stride;
      for (var i = 0; i < length; i++) {
        line[i] = squared[first + i * step];
      }
      var k = 0;
      spot[0] = 0;
      edge[0] = -far;
      edge[1] = far;
      for (var q = 1; q < length; q++) {
        double meet() {
          final p = spot[k];
          return (line[q] + q * q - line[p] - p * p) / (2 * q - 2 * p);
        }

        var s = meet();
        while (s <= edge[k]) {
          k--;
          s = meet();
        }
        k++;
        spot[k] = q;
        edge[k] = s;
        edge[k + 1] = far;
      }
      k = 0;
      for (var q = 0; q < length; q++) {
        while (edge[k + 1] < q) {
          k++;
        }
        final p = spot[k];
        squared[first + q * step] = (q - p) * (q - p) + line[p];
      }
    }
  }

  pass(width, height, width, 1);
  pass(height, width, 1, width);
  for (var i = 0; i < squared.length; i++) {
    squared[i] = sqrt(squared[i]);
  }
  return squared;
}
