import "dart:ui";

import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

void main() {
  const target = Rect.fromLTWH(100, 100, 200, 100);

  group("snapToWindow", () {
    test("a window beside another lines up its top or bottom", () {
      expect(
        DockGeometry.snapToWindow(
          const Rect.fromLTWH(302, 104, 50, 50),
          target,
        ),
        const Rect.fromLTWH(300, 100, 50, 50),
      );
      expect(
        DockGeometry.snapToWindow(
          const Rect.fromLTWH(302, 147, 50, 50),
          target,
        ),
        const Rect.fromLTWH(300, 150, 50, 50),
      );
      expect(
        DockGeometry.snapToWindow(const Rect.fromLTWH(48, 147, 50, 50), target),
        const Rect.fromLTWH(50, 150, 50, 50),
      );
    });

    test("a window above or below lines up its right edge", () {
      expect(
        DockGeometry.snapToWindow(
          const Rect.fromLTWH(248, 202, 50, 50),
          target,
        ),
        const Rect.fromLTWH(250, 200, 50, 50),
      );
    });

    test("a window far away stays where it is", () {
      const far = Rect.fromLTWH(900, 900, 50, 50);
      expect(DockGeometry.snapToWindow(far, target), far);
    });
  });

  group("snapToScreen", () {
    const area = Rect.fromLTWH(0, 0, 1000, 800);
    test("each edge pulls the window in", () {
      expect(
        DockGeometry.snapToScreen(const Rect.fromLTWH(4, 5, 100, 100), area),
        const Rect.fromLTWH(0, 0, 100, 100),
      );
      expect(
        DockGeometry.snapToScreen(
          const Rect.fromLTWH(895, 695, 100, 100),
          area,
        ),
        const Rect.fromLTWH(900, 700, 100, 100),
      );
      expect(
        DockGeometry.snapToScreen(
          const Rect.fromLTWH(400, 400, 100, 100),
          area,
        ),
        const Rect.fromLTWH(400, 400, 100, 100),
      );
    });
  });

  group("snapResize", () {
    const area = Rect.fromLTWH(0, 0, 1000, 800);
    const other = Rect.fromLTWH(500, 100, 200, 200);

    test("the moving edges snap to the screen", () {
      expect(
        DockGeometry.snapResize(
          const Rect.fromLTRB(4, 5, 300, 300),
          workArea: area,
          left: true,
          top: true,
        ),
        const Rect.fromLTRB(0, 0, 300, 300),
      );
      expect(
        DockGeometry.snapResize(
          const Rect.fromLTRB(100, 100, 996, 796),
          workArea: area,
          right: true,
          bottom: true,
        ),
        const Rect.fromLTRB(100, 100, 1000, 800),
      );
    });

    test("they snap to a neighbor's facing and matching edges", () {
      expect(
        DockGeometry.snapResize(
          const Rect.fromLTRB(100, 100, 496, 300),
          others: [other],
          right: true,
        ),
        const Rect.fromLTRB(100, 100, 500, 300),
      );
      expect(
        DockGeometry.snapResize(
          const Rect.fromLTRB(704, 100, 900, 300),
          others: [other],
          left: true,
        ),
        const Rect.fromLTRB(700, 100, 900, 300),
      );
      expect(
        DockGeometry.snapResize(
          const Rect.fromLTRB(500, 296, 700, 500),
          others: [other],
          top: true,
        ),
        const Rect.fromLTRB(500, 300, 700, 500),
      );
      expect(
        DockGeometry.snapResize(
          const Rect.fromLTRB(500, 0, 700, 96),
          others: [other],
          bottom: true,
        ),
        const Rect.fromLTRB(500, 0, 700, 100),
      );
      expect(
        DockGeometry.snapResize(
          const Rect.fromLTRB(500, 0, 700, 296),
          others: [other],
          bottom: true,
        ),
        const Rect.fromLTRB(500, 0, 700, 300),
      );
      expect(
        DockGeometry.snapResize(
          const Rect.fromLTRB(500, 0, 696, 150),
          others: [other],
          right: true,
        ),
        const Rect.fromLTRB(500, 0, 700, 150),
      );
    });

    test("a snap that leaves it apart from the neighbor is undone", () {
      const away = Rect.fromLTRB(100, 500, 496, 600);
      expect(
        DockGeometry.snapResize(away, others: [other], right: true),
        away,
      );
    });
  });

  test("workAreaFor, attachment and docked edges", () {
    const areas = [
      Rect.fromLTWH(0, 0, 100, 100),
      Rect.fromLTWH(100, 0, 100, 100),
    ];
    expect(
      DockGeometry.workAreaFor(const Rect.fromLTWH(10, 10, 20, 20), areas),
      areas.first,
    );
    expect(
      DockGeometry.workAreaFor(const Rect.fromLTWH(150, 10, 20, 20), areas),
      areas.last,
    );
    expect(DockGeometry.workAreaFor(Rect.zero, const []), isNull);
    const a = Rect.fromLTWH(0, 0, 100, 100);
    expect(
      DockGeometry.isAttached(a, const Rect.fromLTWH(100, 20, 50, 50)),
      isTrue,
    );
    expect(
      DockGeometry.isAttached(a, const Rect.fromLTWH(300, 20, 50, 50)),
      isFalse,
    );
    expect(
      DockGeometry.isDockedToEdge(const Rect.fromLTWH(10, 100, 50, 50), a, 0),
      isTrue,
    );
    expect(
      DockGeometry.isDockedToEdge(const Rect.fromLTWH(100, 10, 50, 50), a, 1),
      isTrue,
    );
    expect(
      DockGeometry.isDockedToEdge(const Rect.fromLTWH(100, 150, 50, 50), a, 1),
      isFalse,
    );
    expect(
      DockGeometry.isDockedToEdge(const Rect.fromLTWH(90, 100, 50, 50), a, 0),
      isTrue,
    );
    expect(
      DockGeometry.isDockedToEdge(const Rect.fromLTWH(-30, 100, 50, 50), a, 0),
      isTrue,
    );
    expect(
      DockGeometry.isDockedToEdge(const Rect.fromLTWH(-30, 100, 200, 50), a, 0),
      isTrue,
    );
  });
}
