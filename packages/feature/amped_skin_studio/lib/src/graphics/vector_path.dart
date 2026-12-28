import "dart:math";
import "dart:typed_data";

import "package:flutter/foundation.dart";
import "package:flutter/painting.dart" show Offset;

import "selection.dart";

/// A point of a path. Its handles are places in the picture, not offsets from
/// it; without them the path turns a corner there.
@immutable
class PathPoint {
  const PathPoint(this.at, {this.into, this.out});

  final Offset at;

  /// Pulls the curve arriving here.
  final Offset? into;

  /// Pulls the curve leaving here.
  final Offset? out;

  PathPoint mapped(Offset Function(Offset) map) => PathPoint(
    map(at),
    into: into == null ? null : map(into!),
    out: out == null ? null : map(out!),
  );
}

/// One run of points, joined up or left open.
@immutable
class SubPath {
  const SubPath(this.points, {this.closed = false});

  final List<PathPoint> points;
  final bool closed;

  /// The stretches between neighboring points: each a Bezier curve's four
  /// points. [close] joins the ends even where the path is open.
  Iterable<(Offset, Offset, Offset, Offset)> segments({
    bool close = false,
  }) sync* {
    final count = closed || close ? points.length : points.length - 1;
    for (var i = 0; i < count; i++) {
      final from = points[i], to = points[(i + 1) % points.length];
      yield (from.at, from.out ?? from.at, to.into ?? to.at, to.at);
    }
  }

  /// The curve as straight pieces, fine enough to look and fill as curved.
  List<Offset> flattened({bool close = false}) {
    if (points.isEmpty) return const [];
    final out = [points.first.at];
    for (final segment in segments(close: close)) {
      final (a, b, c, d) = segment;
      final straight = a == b && c == d;
      final length = (b - a).distance + (c - b).distance + (d - c).distance;
      final steps = straight ? 1 : length.ceil().clamp(4, 200);
      for (var i = 1; i <= steps; i++) {
        out.add(bezierAt(segment, i / steps));
      }
    }
    return out;
  }
}

/// Where the Bezier curve of [segment] is at [t], from 0 to 1.
Offset bezierAt((Offset, Offset, Offset, Offset) segment, double t) {
  final (a, b, c, d) = segment;
  final s = 1 - t;
  return a * (s * s * s) +
      b * (3 * s * s * t) +
      c * (3 * s * t * t) +
      d * (t * t * t);
}

/// A drawing of lines and curves, in a picture's pixels, not of pixels itself.
@immutable
class VectorPath {
  const VectorPath(this.subpaths);

  final List<SubPath> subpaths;

  bool get isEmpty => subpaths.every((sub) => sub.points.isEmpty);

  VectorPath mapped(Offset Function(Offset) map) => VectorPath([
    for (final sub in subpaths)
      SubPath(
        [for (final point in sub.points) point.mapped(map)],
        closed: sub.closed,
      ),
  ]);

  // How many rows and columns of a pixel are sampled, so an edge is smooth.
  static const int _samples = 4;

  /// How much of each pixel of a picture [width] by [height] is inside, from 0
  /// to 255. Open runs are filled as if joined up; where runs overlap, the
  /// overlap is outside.
  Uint8List coverage(int width, int height) {
    final edges = <(Offset, Offset)>[];
    for (final sub in subpaths) {
      final line = sub.flattened(close: true);
      for (var i = 1; i < line.length; i++) {
        edges.add((line[i - 1], line[i]));
      }
    }
    final counts = Uint16List(width * height);
    for (var row = 0; row < height * _samples; row++) {
      final y = (row + 0.5) / _samples;
      final crossings = [
        for (final (a, b) in edges)
          if ((a.dy > y) != (b.dy > y))
            a.dx + (y - a.dy) / (b.dy - a.dy) * (b.dx - a.dx),
      ]..sort();
      final line = row ~/ _samples * width;
      for (var i = 0; i + 1 < crossings.length; i += 2) {
        final from = max(0, (crossings[i] * _samples - 0.5).ceil());
        final to = min(
          width * _samples,
          (crossings[i + 1] * _samples - 0.5).ceil(),
        );
        for (var column = from; column < to; column++) {
          counts[line + column ~/ _samples]++;
        }
      }
    }
    return _scaled(counts);
  }

  /// How much of each pixel a line [thickness] pixels wide along the path
  /// covers, its ends and corners round.
  Uint8List strokeCoverage(int width, int height, double thickness) {
    // A bit for each sample of a pixel.
    final hit = Uint16List(width * height);
    final radius = thickness / 2;
    // Farther than this from a pixel's middle, none or all of it is in reach.
    const corner = 0.75;
    for (final sub in subpaths) {
      final line = sub.flattened();
      for (var i = 0; i < line.length; i++) {
        final a = line[i], b = line[min(i + 1, line.length - 1)];
        final top = max(0, (min(a.dy, b.dy) - radius).floor());
        final bottom = min(height - 1, (max(a.dy, b.dy) + radius).floor());
        final left = max(0, (min(a.dx, b.dx) - radius).floor());
        final right = min(width - 1, (max(a.dx, b.dx) + radius).floor());
        for (var y = top; y <= bottom; y++) {
          for (var x = left; x <= right; x++) {
            final at = y * width + x;
            if (hit[at] == 0xFFFF) continue;
            final away = distanceToLine(Offset(x + 0.5, y + 0.5), a, b);
            if (away > radius + corner) continue;
            if (away <= radius - corner) {
              hit[at] = 0xFFFF;
              continue;
            }
            for (var s = 0; s < _samples * _samples; s++) {
              final sample = Offset(
                x + (s % _samples + 0.5) / _samples,
                y + (s ~/ _samples + 0.5) / _samples,
              );
              if (distanceToLine(sample, a, b) <= radius) hit[at] |= 1 << s;
            }
          }
        }
      }
    }
    return _scaled(
      Uint16List.fromList([
        for (var bits in hit)
          () {
            var count = 0;
            for (; bits != 0; bits &= bits - 1) {
              count++;
            }
            return count;
          }(),
      ]),
    );
  }

  static Uint8List _scaled(Uint16List counts) => Uint8List.fromList([
    for (final count in counts) (count * 255 / (_samples * _samples)).round(),
  ]);

  Map<String, Object?> toJson() => {
    "subpaths": [
      for (final sub in subpaths)
        {
          "closed": sub.closed,
          "points": [
            for (final point in sub.points)
              {
                "at": [point.at.dx, point.at.dy],
                if (point.into case final p?) "into": [p.dx, p.dy],
                if (point.out case final p?) "out": [p.dx, p.dy],
              },
          ],
        },
    ],
  };

  /// The path [json] holds; null where it holds none that makes sense.
  static VectorPath? fromJson(Map<String, Object?> json) {
    try {
      Offset place(Object? value) {
        final list = (value! as List).cast<num>();
        return Offset(list[0].toDouble(), list[1].toDouble());
      }

      return VectorPath([
        for (final sub
            in (json["subpaths"]! as List).cast<Map<String, Object?>>())
          SubPath(
            [
              for (final point
                  in (sub["points"]! as List).cast<Map<String, Object?>>())
                PathPoint(
                  place(point["at"]),
                  into: point["into"] == null ? null : place(point["into"]),
                  out: point["out"] == null ? null : place(point["out"]),
                ),
            ],
            closed: sub["closed"] == true,
          ),
      ]);
    } on Object {
      // A hand-edited project file makes the casts throw.
      return null;
    }
  }
}

/// How far [point] is from the straight piece from [a] to [b].
double distanceToLine(Offset point, Offset a, Offset b) {
  final line = b - a;
  final length = line.distanceSquared;
  final t = length == 0
      ? 0.0
      : (((point - a).dx * line.dx + (point - a).dy * line.dy) / length).clamp(
          0.0,
          1.0,
        );
  return (point - a - line * t).distance;
}

/// A path that hides what is outside it, and how it is used; see `LayerMask`.
@immutable
class VectorMask {
  const VectorMask(
    this.path, {
    this.enabled = true,
    this.linked = true,
    this.density = 1,
    this.feather = 0,
    this.hides = false,
  });

  final VectorPath path;
  final bool enabled;
  final bool linked;
  final double density;
  final double feather;

  /// Whether, with nothing drawn yet, all is hidden rather than shown.
  final bool hides;

  /// Whether nothing is drawn that could enclose anything.
  bool get blank => path.subpaths.every((sub) => sub.points.length < 2);

  VectorMask copyWith({
    VectorPath? path,
    bool? enabled,
    bool? linked,
    double? density,
    double? feather,
  }) => VectorMask(
    path ?? this.path,
    enabled: enabled ?? this.enabled,
    linked: linked ?? this.linked,
    density: density ?? this.density,
    feather: feather ?? this.feather,
    hides: hides,
  );

  VectorMask moved(Offset by) => copyWith(path: path.mapped((p) => p + by));

  /// How much shows at each pixel of a picture [width] by [height], from 0 to
  /// 255; null when the mask is off.
  Uint8List? shows(int width, int height) {
    if (!enabled || (blank && !hides)) return null;
    var values = blank
        ? Uint8List(width * height)
        : path.coverage(width, height);
    if (feather > 0) values = featherValues(values, width, height, feather);
    if (density < 1) {
      for (var i = 0; i < values.length; i++) {
        values[i] = 255 - ((255 - values[i]) * density).round();
      }
    }
    return values;
  }
}
