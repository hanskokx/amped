import "package:amped_skin_studio/src/graphics/pen_tool.dart";
import "package:amped_skin_studio/src/graphics/vector_path.dart";
import "package:flutter_test/flutter_test.dart";

/// An open run through [points], straight between them.
VectorPath _run(List<Offset> points, {bool closed = false}) => VectorPath([
  SubPath([for (final at in points) PathPoint(at)], closed: closed),
]);

void main() {
  const a = Offset(10, 10);
  const b = Offset(30, 10);
  const c = Offset(30, 30);

  late Pen pen;
  setUp(() => pen = Pen());

  /// A first point at [a] pulled into a curve toward [to], and let go.
  VectorPath curve(Offset to) {
    var path = pen.press(const VectorPath([]), a, reach: 2);
    path = pen.drag(path, to);
    pen.release();
    return path;
  }

  test("dragging a new point pulls out both handles", () {
    final point = curve(const Offset(15, 10)).subpaths.single.points.single;
    expect(point.out, const Offset(15, 10));
    expect(point.into, const Offset(5, 10));
  });

  test("a drag that barely moves leaves a corner", () {
    final point = curve(a).subpaths.single.points.single;
    expect(point.out, isNull);
    expect(point.into, isNull);
  });

  test("moving a handle keeps its partner in line, at its own length", () {
    var path = curve(const Offset(20, 10));
    expect(pen.press(path, const Offset(20, 10), reach: 2, move: true), path);
    path = pen.drag(path, const Offset(10, 15));
    final point = path.subpaths.single.points.single;
    expect(point.out, const Offset(10, 15));
    expect(point.into, const Offset(10, 0));
  });

  test("converting a handle leaves its partner where it is", () {
    var path = curve(const Offset(20, 10));
    pen.press(path, const Offset(0, 10), reach: 2, convert: true);
    path = pen.drag(path, const Offset(10, 20));
    final point = path.subpaths.single.points.single;
    expect(point.into, const Offset(10, 20));
    expect(point.out, const Offset(20, 10));
  });

  test("converting a curve makes a corner, and a corner pulls a curve", () {
    var path = pen.press(
      curve(const Offset(20, 10)),
      a,
      reach: 2,
      convert: true,
    );
    expect(path.subpaths.single.points.single.out, isNull);
    pen.release();
    path = pen.press(path, a, reach: 2, convert: true);
    path = pen.drag(path, const Offset(10, 20));
    expect(path.subpaths.single.points.single.out, const Offset(10, 20));
  });

  test("moving a point takes it along, to steps of 45 degrees when held", () {
    var path = _run([a, b]);
    pen.press(path, b, reach: 2, move: true);
    path = pen.drag(path, const Offset(40, 12), constrain: true);
    expect(path.subpaths.single.points.last.at, const Offset(40, 10));
  });

  test("pressing the first point of the run being drawn closes it", () {
    final open = _run([a, b, c]);
    pen.resume(open);
    expect(pen.closing(open, a, reach: 2), a);
    expect(pen.closing(open, b, reach: 2), isNull);
    final path = pen.press(open, a, reach: 2);
    expect(path.subpaths.single.closed, isTrue);
    expect(pen.drawing, isNull);
    expect(pen.closing(path, a, reach: 2), isNull);
  });

  test("another point of the run being drawn is dragged, not removed", () {
    var path = _run([a, b, c]);
    pen.resume(path);
    pen.press(path, b, reach: 2);
    path = pen.drag(path, const Offset(32, 8));
    expect(path.subpaths.single.points[1].at, const Offset(32, 8));
  });

  test("the start of an open run takes it up again from that end", () {
    final path = pen.press(_run([a, b]), a, reach: 2);
    expect(pen.drawing, 0);
    expect(path.subpaths.single.points.last.at, a);
  });

  test("a point of a closed path is taken out, and the last one its run", () {
    var path = pen.press(_run([a, b, c], closed: true), b, reach: 2);
    expect(path.subpaths.single.points, hasLength(2));
    expect(path.subpaths.single.closed, isFalse);
    path = pen.press(_run([a], closed: true), a, reach: 2);
    expect(path.subpaths, isEmpty);
  });

  test("pressing a straight stretch adds a corner there", () {
    final path = pen.press(
      _run([a, b, c], closed: true),
      const Offset(20, 10),
      reach: 1,
    );
    final points = path.subpaths.single.points;
    expect(points, hasLength(4));
    expect((points[1].at - const Offset(20, 10)).distance, lessThan(1));
    expect(points[1].out, isNull);
  });

  test("pressing a curve adds a point that keeps its shape", () {
    const path = VectorPath([
      SubPath([
        PathPoint(Offset.zero, out: Offset(0, 20)),
        PathPoint(Offset(40, 0), into: Offset(40, 20)),
      ]),
    ]);
    final cut = pen.press(path, const Offset(20, 15), reach: 1);
    final points = cut.subpaths.single.points;
    expect(points, hasLength(3));
    expect((points[1].at - const Offset(20, 15)).distance, lessThan(1));
    expect(points[0].out, isNot(const Offset(0, 20)));
    expect(points[2].into, isNot(const Offset(40, 20)));
  });

  test("back takes the last point of the run, then the run", () {
    pen.resume(_run([a, b]));
    var path = pen.back(_run([a, b]));
    expect(path.subpaths.single.points, hasLength(1));
    path = pen.back(path);
    expect(path.subpaths, isEmpty);
    expect(pen.back(path), path);
  });

  test("a finished run is not gone on with, and a drag then does nothing", () {
    final path = _run([a, b]);
    pen.resume(path);
    pen.finish();
    expect(pen.drawing, isNull);
    expect(pen.holds, isFalse);
    expect(pen.drag(path, c), path);
  });
}
