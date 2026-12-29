import "dart:convert";
import "dart:math";
import "dart:typed_data";
import "dart:ui" show Offset, Rect;

import "package:flutter/foundation.dart";

import "paint_state.dart";
import "selection.dart";

/// What a layer is drawn from, kept so that it can be changed afterwards.
/// Positions are in pixels of the picture, a pixel's middle being at its
/// half.
@immutable
sealed class LayerArt {
  const LayerArt();

  /// The art [json] holds, as [toJson] wrote it, on a picture of [width] by
  /// [height]; null when it is none.
  static LayerArt? fromJson(
    Map<String, Object?> json,
    int width,
    int height,
  ) {
    try {
      Offset point(Object? value) {
        final [x, y] = (value! as List).cast<num>();
        return Offset(x.toDouble(), y.toDouble());
      }

      if (json["type"] == "shape") {
        final points = [for (final p in json["points"]! as List) point(p)];
        final radii = [
          for (final r in (json["radii"]! as List).cast<num>()) r.toDouble(),
        ];
        if (points.length < 3 || radii.length != points.length) return null;
        return ShapeArt(
          kind: ShapeKind.values.byName(json["kind"]! as String),
          points: points,
          radii: radii,
          stroke: json["stroke"]! as int,
          fill: json["fill"]! as int,
          width: json["width"]! as int,
          angle: (json["angle"] as num?)?.toDouble() ?? 0,
        );
      }
      if (json["type"] == "gradient") {
        // "cover" holds how far each pixel is picked; "within" whether it is.
        final cover = json["cover"] as String?;
        final within = json["within"] as String?;
        final mask = cover != null
            ? base64Decode(cover)
            : within == null
            ? null
            : Uint8List.fromList([
                for (final v in base64Decode(within)) v == 0 ? 0 : 255,
              ]);
        if (mask != null && mask.length != width * height) return null;
        return GradientArt(
          from: point(json["from"]),
          to: point(json["to"]),
          start: json["start"]! as int,
          end: json["end"]! as int,
          radial: json["radial"]! as bool,
          within: mask == null
              ? null
              : PixelSelection.masked(width, height, mask),
        );
      }
    } on Object {
      // A hand-edited project file makes the casts throw.
    }
    return null;
  }

  Map<String, Object?> toJson();

  /// The points that can be dragged one by one.
  List<Offset> get points;

  /// This with the point at [index] at [to].
  LayerArt withPoint(int index, Offset to);

  /// This moved by [by].
  LayerArt moved(Offset by);

  /// The pixels this draws on a picture of [width] by [height]; 0 where it
  /// draws nothing.
  Uint32List render(int width, int height);
}

/// A shape with an outline and, unless [fill] is 0, its inside filled.
class ShapeArt extends LayerArt {
  const ShapeArt({
    required this.kind,
    required this.points,
    required this.radii,
    required this.stroke,
    this.fill = 0,
    this.width = 1,
    this.angle = 0,
  });

  /// The [kind] of shape that fills [box].
  factory ShapeArt.box(
    ShapeKind kind,
    Rect box, {
    required int stroke,
    int fill = 0,
    int width = 1,
  }) {
    final Rect(:left, :top, :right, :bottom) = box;
    final middle = box.center;
    final points = switch (kind) {
      ShapeKind.triangle => [
        Offset(middle.dx, top),
        box.bottomRight,
        box.bottomLeft,
      ],
      ShapeKind.hexagon => [
        Offset(left + box.width / 4, top),
        Offset(right - box.width / 4, top),
        Offset(right, middle.dy),
        Offset(right - box.width / 4, bottom),
        Offset(left + box.width / 4, bottom),
        Offset(left, middle.dy),
      ],
      _ => [box.topLeft, box.topRight, box.bottomRight, box.bottomLeft],
    };
    final radius = kind == ShapeKind.roundedRectangle
        ? min(box.width, box.height) / 4
        : 0.0;
    return ShapeArt(
      kind: kind,
      points: points,
      radii: List.filled(points.length, radius),
      stroke: stroke,
      fill: fill,
      width: width,
    );
  }

  final ShapeKind kind;

  /// The corners; of an ellipse, those of the box it fills.
  @override
  final List<Offset> points;

  /// How far each corner is rounded.
  final List<double> radii;

  final int stroke;
  final int fill;

  /// How many pixels wide the outline is.
  final int width;

  /// How far it has been turned, in radians.
  final double angle;

  /// The middle it turns around.
  Offset get center => _turn(_level.center, angle);

  // The rectangle around the corners as they were before turning, in the frame
  // turned with the shape.
  Rect get _level => _around([for (final p in points) _turn(p, -angle)]);

  static Offset _turn(Offset p, double by) {
    if (by == 0) return p;
    final c = cos(by), s = sin(by);
    return Offset(p.dx * c - p.dy * s, p.dx * s + p.dy * c);
  }

  static Rect _around(List<Offset> points) {
    final xs = points.map((p) => p.dx);
    final ys = points.map((p) => p.dy);
    return Rect.fromLTRB(
      xs.reduce(min),
      ys.reduce(min),
      xs.reduce(max),
      ys.reduce(max),
    );
  }

  /// The corners of its bounding box, turned with it, clockwise from what was
  /// the top left.
  List<Offset> get corners {
    final box = _level;
    return [
      for (final p in [
        box.topLeft,
        box.topRight,
        box.bottomRight,
        box.bottomLeft,
      ])
        _turn(p, angle),
    ];
  }

  /// Its bounding box as it was before turning, around [center].
  Rect get box {
    final level = _level;
    return Rect.fromCenter(
      center: center,
      width: level.width,
      height: level.height,
    );
  }

  /// Stretched and moved so that [box] is [to].
  ShapeArt boxed(Rect to) {
    final from = box;
    final sx = from.width == 0 ? 1.0 : to.width / from.width;
    final sy = from.height == 0 ? 1.0 : to.height / from.height;
    return copyWith(
      points: [
        for (final p in points)
          () {
            final flat = _turn(p - from.center, -angle);
            return to.center + _turn(Offset(flat.dx * sx, flat.dy * sy), angle);
          }(),
      ],
    );
  }

  /// Turned by [by] radians around its middle.
  ShapeArt rotated(double by) {
    final middle = center;
    return copyWith(
      points: [for (final p in points) middle + _turn(p - middle, by)],
      angle: angle + by,
    );
  }

  /// The upright rectangle around the corners.
  Rect get bounds => _around(points);

  /// Whether its corners can be rounded.
  bool get roundable =>
      kind == ShapeKind.rectangle || kind == ShapeKind.roundedRectangle;

  ShapeArt copyWith({
    List<Offset>? points,
    List<double>? radii,
    int? stroke,
    int? fill,
    int? width,
    double? angle,
  }) => ShapeArt(
    kind: kind,
    points: points ?? this.points,
    radii: radii ?? this.radii,
    stroke: stroke ?? this.stroke,
    fill: fill ?? this.fill,
    width: width ?? this.width,
    angle: angle ?? this.angle,
  );

  /// Stretched so that the corner [corner] of [corners] is at [to] and the
  /// one across from it stays.
  ShapeArt stretched(int corner, Offset to) {
    final box = _level;
    final level = [
      box.topLeft,
      box.topRight,
      box.bottomRight,
      box.bottomLeft,
    ];
    final from = level[corner];
    final held = level[(corner + 2) % 4];
    final target = _turn(to, -angle);
    double scale(double to, double from, double held) =>
        from == held ? 1 : (to - held) / (from - held);
    final sx = scale(target.dx, from.dx, held.dx);
    final sy = scale(target.dy, from.dy, held.dy);
    return copyWith(
      points: [
        for (final p in points)
          _turn(() {
            final flat = _turn(p, -angle);
            return Offset(
              held.dx + (flat.dx - held.dx) * sx,
              held.dy + (flat.dy - held.dy) * sy,
            );
          }(), angle),
      ],
    );
  }

  @override
  Map<String, Object?> toJson() => {
    "type": "shape",
    "kind": kind.name,
    "points": [
      for (final p in points) [p.dx, p.dy],
    ],
    "radii": radii,
    "stroke": stroke,
    "fill": fill,
    "width": width,
    if (angle != 0) "angle": angle,
  };

  @override
  ShapeArt withPoint(int index, Offset to) {
    // An ellipse fills its box, which a corner stretches.
    if (kind == ShapeKind.ellipse) return stretched(index, to);
    return copyWith(points: [...points]..[index] = to);
  }

  @override
  ShapeArt moved(Offset by) =>
      copyWith(points: [for (final p in points) p + by]);

  // The corners, each rounded one as the points of its arc.
  List<Offset> get _outline {
    final out = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final at = points[i];
      final before = points[(i - 1 + points.length) % points.length] - at;
      final after = points[(i + 1) % points.length] - at;
      final radius = radii[i];
      if (radius <= 0 || before.distance == 0 || after.distance == 0) {
        out.add(at);
        continue;
      }
      final a = before / before.distance;
      final b = after / after.distance;
      final angle = acos((a.dx * b.dx + a.dy * b.dy).clamp(-1.0, 1.0));
      final slope = tan(angle / 2);
      if (slope < 1e-6 || angle > pi - 1e-3) {
        out.add(at);
        continue;
      }
      // A corner takes no more than half of either side.
      final cut = min(
        radius / slope,
        min(before.distance, after.distance) / 2,
      );
      final fitted = cut * slope;
      final half = (a + b) / (a + b).distance;
      final center = at + half * (fitted / sin(angle / 2));
      final start = (at + a * cut - center).direction;
      var sweep = (at + b * cut - center).direction - start;
      if (sweep > pi) sweep -= 2 * pi;
      if (sweep < -pi) sweep += 2 * pi;
      for (var step = 0; step <= 8; step++) {
        out.add(
          center + Offset.fromDirection(start + sweep * step / 8, fitted),
        );
      }
    }
    return out;
  }

  @override
  Uint32List render(int width, int height) {
    final box = bounds;
    final outline = kind == ShapeKind.ellipse ? const <Offset>[] : _outline;
    final level = _level;
    final middle = center;
    bool inside(int x, int y) {
      final px = x + 0.5, py = y + 0.5;
      if (kind == ShapeKind.ellipse) {
        if (level.width == 0 || level.height == 0) return false;
        final at = _turn(Offset(px, py) - middle, -angle);
        final dx = at.dx / (level.width / 2);
        final dy = at.dy / (level.height / 2);
        return dx * dx + dy * dy <= 1;
      }
      var within = false;
      for (var i = 0, j = outline.length - 1; i < outline.length; j = i++) {
        final a = outline[i], b = outline[j];
        if ((a.dy > py) != (b.dy > py) &&
            px < (b.dx - a.dx) * (py - a.dy) / (b.dy - a.dy) + a.dx) {
          within = !within;
        }
      }
      return within;
    }

    final out = Uint32List(width * height);
    final top = max(0, box.top.floor()),
        bottom = min(height, box.bottom.ceil());
    final left = max(0, box.left.floor()), right = min(width, box.right.ceil());
    for (var y = top; y < bottom; y++) {
      for (var x = left; x < right; x++) {
        if (!inside(x, y)) continue;
        // The outline is the pixels this close to the outside.
        var edge = false;
        for (var d = 1; d <= this.width && !edge; d++) {
          edge =
              !inside(x - d, y) ||
              !inside(x + d, y) ||
              !inside(x, y - d) ||
              !inside(x, y + d);
        }
        out[y * width + x] = edge ? stroke : fill;
      }
    }
    return out;
  }
}

/// One color running into another from [from] to [to], along the line or,
/// [radial], in circles around [from].
class GradientArt extends LayerArt {
  const GradientArt({
    required this.from,
    required this.to,
    required this.start,
    required this.end,
    this.radial = false,
    this.within,
  });

  final Offset from;
  final Offset to;
  final int start;
  final int end;
  final bool radial;

  /// The pixels it covers; null for all of them.
  final PixelSelection? within;

  @override
  List<Offset> get points => [from, to];

  GradientArt copyWith({
    Offset? from,
    Offset? to,
    int? start,
    int? end,
    bool? radial,
  }) => GradientArt(
    from: from ?? this.from,
    to: to ?? this.to,
    start: start ?? this.start,
    end: end ?? this.end,
    radial: radial ?? this.radial,
    within: within,
  );

  @override
  Map<String, Object?> toJson() => {
    "type": "gradient",
    "from": [from.dx, from.dy],
    "to": [to.dx, to.dy],
    "start": start,
    "end": end,
    "radial": radial,
    if (within case final within?)
      if (within.mask.every((v) => v == 0 || v == 255))
        "within": base64Encode([for (final v in within.mask) v == 0 ? 0 : 1])
      else
        "cover": base64Encode(within.mask),
  };

  @override
  GradientArt withPoint(int index, Offset to) =>
      index == 0 ? copyWith(from: to) : copyWith(to: to);

  @override
  GradientArt moved(Offset by) => copyWith(from: from + by, to: to + by);

  @override
  Uint32List render(int width, int height) {
    final out = Uint32List(width * height);
    final line = to - from;
    final length = line.distance;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final coverage = within?.coverage(x, y) ?? 255;
        if (coverage == 0) continue;
        final at = Offset(x + 0.5, y + 0.5) - from;
        final t = length == 0
            ? 0.0
            : radial
            ? at.distance / length
            : (at.dx * line.dx + at.dy * line.dy) / (length * length);
        final color = _mix(t.clamp(0, 1));
        final alpha = ((color >>> 24) * coverage / 255).round();
        out[y * width + x] = (color & 0x00FFFFFF) | alpha << 24;
      }
    }
    return out;
  }

  // A color run into transparent keeps its hue on the way.
  int _mix(double t) {
    final a = start >>> 24, b = end >>> 24;
    final first = a == 0 ? end : start;
    final second = b == 0 ? start : end;
    int channel(int x, int y) => (x + (y - x) * t).round();
    return channel(a, b) << 24 |
        channel((first >> 16) & 0xFF, (second >> 16) & 0xFF) << 16 |
        channel((first >> 8) & 0xFF, (second >> 8) & 0xFF) << 8 |
        channel(first & 0xFF, second & 0xFF);
  }
}
