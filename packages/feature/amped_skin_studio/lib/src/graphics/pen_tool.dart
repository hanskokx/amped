import "package:flutter/painting.dart" show Offset;

import "vector_path.dart";

/// What a press with the pen took hold of, followed while it drags.
sealed class _Held {
  const _Held(this.sub, this.point);

  final int sub;
  final int point;
}

/// A new point, or a corner pulled into a curve: both its handles follow.
class _Pull extends _Held {
  const _Pull(super.sub, super.point);
}

/// A point dragged with its handles.
class _Anchor extends _Held {
  const _Anchor(super.sub, super.point, this.from, {Offset? start})
    : start = start ?? from;

  /// Where the drag was last, and where it began.
  final Offset from;
  final Offset start;
}

/// One handle; [broken], the other stays where it is.
class _Handle extends _Held {
  const _Handle(
    super.sub,
    super.point, {
    required this.out,
    required this.broken,
  });

  final bool out;
  final bool broken;
}

// [to], brought to the nearest step of 45 degrees from [from].
Offset _stepped(Offset from, Offset to) {
  final by = to - from;
  if (by.dx.abs() > by.dy.abs() * 2.414) return Offset(to.dx, from.dy);
  if (by.dy.abs() > by.dx.abs() * 2.414) return Offset(from.dx, to.dy);
  final side = (by.dx.abs() + by.dy.abs()).round() / 2;
  return from + Offset(side * by.dx.sign, side * by.dy.sign);
}

/// What the pen does to a path: each press and drag makes the next one.
class Pen {
  _Held? _held;

  /// The run being drawn, by its place; null when none is.
  int? drawing;

  bool get holds => _held != null;

  /// The first point of the run being drawn, where a press at [at] would close
  /// it; null where it would not.
  Offset? closing(VectorPath path, Offset at, {required double reach}) {
    final s = drawing;
    if (s == null || s >= path.subpaths.length) return null;
    final sub = path.subpaths[s];
    if (sub.closed || sub.points.length < 2) return null;
    final first = sub.points.first.at;
    return (first - at).distance <= reach ? first : null;
  }

  /// Presses at [at], in the picture's pixels, where points within [reach] are
  /// taken hold of. [move] drags points, [convert] turns a corner into a curve
  /// and back, and breaks a handle from its partner. [constrain] keeps a new
  /// point at a step of 45 degrees from the one before.
  VectorPath press(
    VectorPath path,
    Offset at, {
    required double reach,
    bool move = false,
    bool convert = false,
    bool constrain = false,
  }) {
    final subs = [...path.subpaths];
    if (drawing case final s? when s >= subs.length || subs[s].closed) {
      drawing = null;
    }

    // A handle of any point, drawn out from it: taken only with a modifier, so
    // that a click beside a point draws there.
    for (final (s, sub) in (move || convert ? subs : <SubPath>[]).indexed) {
      for (final (p, point) in sub.points.indexed) {
        for (final (handle, out) in [(point.out, true), (point.into, false)]) {
          if (handle != null &&
              (handle - at).distance <= reach &&
              (point.at - at).distance > reach) {
            _held = _Handle(s, p, out: out, broken: convert);
            return path;
          }
        }
      }
    }

    for (final (s, sub) in subs.indexed) {
      for (final (p, point) in sub.points.indexed) {
        if ((point.at - at).distance > reach) continue;
        // Back at the first point, the run being drawn closes.
        if (s == drawing && p == 0 && sub.points.length > 1 && !move) {
          subs[s] = SubPath(sub.points, closed: true);
          drawing = null;
          _held = null;
          return VectorPath(subs);
        }
        if (move) {
          _held = _Anchor(s, p, at);
          return path;
        }
        if (convert) {
          subs[s] = _with(sub, p, PathPoint(point.at));
          if (point.into == null && point.out == null) _held = _Pull(s, p);
          return VectorPath(subs);
        }
        if (drawing != null) {
          _held = _Anchor(s, p, at);
          return path;
        }
        // The end of a run left open takes it up again.
        if (!sub.closed && (p == 0 || p == sub.points.length - 1)) {
          if (p != sub.points.length - 1) subs[s] = _reversed(sub);
          drawing = s;
          return VectorPath(subs);
        }
        // Clicking a point of a finished path takes it out.
        final points = [...sub.points]..removeAt(p);
        if (points.isEmpty) {
          subs.removeAt(s);
        } else {
          subs[s] = SubPath(points, closed: sub.closed && points.length > 2);
        }
        return VectorPath(subs);
      }
    }

    if (drawing == null) {
      // On the line of a finished path, a point is added there.
      for (final (s, sub) in subs.indexed) {
        for (final (p, segment) in sub.segments().indexed) {
          for (var i = 1; i < 64; i++) {
            if ((bezierAt(segment, i / 64) - at).distance > reach) continue;
            subs[s] = _split(sub, p, i / 64);
            _held = _Anchor(s, p + 1, at);
            return VectorPath(subs);
          }
        }
      }
      subs.add(const SubPath([]));
      drawing = subs.length - 1;
    }
    final s = drawing!;
    final last = subs[s].points.lastOrNull;
    subs[s] = SubPath([
      ...subs[s].points,
      PathPoint(constrain && last != null ? _stepped(last.at, at) : at),
    ]);
    _held = _Pull(s, subs[s].points.length - 1);
    return VectorPath(subs);
  }

  /// Drags what was pressed to [to]; [constrain] keeps to steps of 45
  /// degrees.
  VectorPath drag(VectorPath path, Offset pointer, {bool constrain = false}) {
    final held = _held;
    if (held == null || held.sub >= path.subpaths.length) return path;
    final sub = path.subpaths[held.sub];
    if (held.point >= sub.points.length) return path;
    final point = sub.points[held.point];
    final to = !constrain
        ? pointer
        : _stepped(
            held is _Anchor ? held.start : point.at,
            pointer,
          );
    final PathPoint next;
    switch (held) {
      case _Pull():
        next = (to - point.at).distance < 0.5
            ? PathPoint(point.at)
            : PathPoint(point.at, out: to, into: point.at * 2 - to);
      case _Anchor(:final from):
        next = point.mapped((p) => p + (to - from));
        _held = _Anchor(held.sub, held.point, to, start: held.start);
      case _Handle(:final out, :final broken):
        // The other handle stays in line, at its own length.
        Offset? partner(Offset? other) {
          if (broken || other == null) return other;
          final length = (other - point.at).distance;
          final away = point.at - to;
          return away.distance == 0
              ? other
              : point.at + away / away.distance * length;
        }
        next = PathPoint(
          point.at,
          out: out ? to : partner(point.out),
          into: out ? partner(point.into) : to,
        );
    }
    final subs = [...path.subpaths];
    subs[held.sub] = _with(sub, held.point, next);
    return VectorPath(subs);
  }

  void release() => _held = null;

  /// Goes on with the last run of [path], if it was left open.
  void resume(VectorPath? path) {
    final last = path?.subpaths.lastOrNull;
    drawing = last == null || last.closed ? null : path!.subpaths.length - 1;
    _held = null;
  }

  /// Ends the run being drawn, left open.
  void finish() {
    drawing = null;
    _held = null;
  }

  /// Takes back the last point of the run being drawn, or with none the last
  /// run.
  VectorPath back(VectorPath path) {
    final subs = [...path.subpaths];
    if (subs.isEmpty) return path;
    final s = drawing ?? subs.length - 1;
    final points = [...subs[s].points];
    if (drawing != null && points.length > 1) {
      subs[s] = SubPath(points..removeLast());
    } else {
      subs.removeAt(s);
      drawing = null;
    }
    return VectorPath(subs);
  }

  static SubPath _reversed(SubPath sub) => SubPath([
    for (final point in sub.points.reversed)
      PathPoint(point.at, into: point.out, out: point.into),
  ]);

  static SubPath _with(SubPath sub, int at, PathPoint point) =>
      SubPath([...sub.points]..[at] = point, closed: sub.closed);

  // Cuts the stretch after the point [at] in two at [t], without moving it.
  static SubPath _split(SubPath sub, int at, double t) {
    final points = [...sub.points];
    final next = (at + 1) % points.length;
    final from = points[at], to = points[next];
    Offset mix(Offset a, Offset b) => Offset.lerp(a, b, t)!;
    final a = from.at, b = from.out ?? from.at, c = to.into ?? to.at, d = to.at;
    final ab = mix(a, b), bc = mix(b, c), cd = mix(c, d);
    final abc = mix(ab, bc), bcd = mix(bc, cd);
    final straight = from.out == null && to.into == null;
    final PathPoint made = straight
        ? PathPoint(mix(a, d))
        : PathPoint(mix(abc, bcd), into: abc, out: bcd);
    if (!straight) {
      points[at] = PathPoint(from.at, into: from.into, out: ab);
      points[next] = PathPoint(to.at, into: cd, out: to.out);
    }
    points.insert(at + 1, made);
    return SubPath(points, closed: sub.closed);
  }
}
