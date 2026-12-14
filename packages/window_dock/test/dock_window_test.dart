import "dart:typed_data";
import "dart:ui";

import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

enum W { main, eq, pl }

const _screen = Rect.fromLTWH(0, 0, 1920, 1080);

class _Window implements NativeWindow {
  final List<String> calls = [];
  Rect _frame = Rect.zero;

  @override
  Rect get frame => _frame;

  @override
  void setFrame(Rect rect) {
    _frame = rect;
    calls.add("frame $rect");
  }

  @override
  void setPosition(Offset topLeft) => calls.add("position $topLeft");

  @override
  void show() => calls.add("show");

  @override
  void hide() => calls.add("hide");

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

DockManager<W> _manager({void Function(W, Rect)? onMove}) => DockManager<W>(
  primary: W.main,
  workAreas: () => const [_screen],
  onMove: onMove,
);

void main() {
  test("windows are registered, hidden, shown and forgotten", () {
    final moves = <String>[];
    final eq = _Window();
    final m = _manager(onMove: (id, rect) => moves.add("$id $rect"))
      ..register(W.main, rect: const Rect.fromLTWH(100, 100, 275, 116))
      ..register(
        W.eq,
        rect: const Rect.fromLTWH(100, 216, 275, 116),
        window: eq,
        visible: false,
      );
    expect(m.windows, [W.main, W.eq]);
    expect(m.rects.keys, [W.main, W.eq]);
    expect(m.isVisible(W.main), isTrue);
    expect(m.isVisible(W.eq), isFalse);
    expect(m.isVisible(W.pl), isFalse);
    expect(m.nativeWindowOf(W.eq), eq);
    expect(m.nativeWindowOf(W.main), isNull);
    expect(moves, hasLength(2));
    // A hidden window is not moved natively.
    expect(eq.calls, isEmpty);

    var notified = 0;
    m.addListener(() => notified++);
    m.setVisible(W.eq, true);
    m.setVisible(W.eq, true);
    expect(eq.calls, [
      "position Offset(100.0, 216.0)",
      "show",
      "frame Rect.fromLTRB(100.0, 216.0, 375.0, 332.0)",
    ]);
    m.setVisible(W.eq, false);
    expect(eq.calls.last, "hide");
    m.setVisible(W.pl, true);
    expect(notified, 2);

    m.setDockable(W.eq, false);
    m.setDockable(W.pl, false);
    m.setSnapPoints(W.eq, const []);
    m.setTransparentEdges(W.main, const EdgeInsets.only(top: 4));
    m.setTransparentEdges(W.main, EdgeInsets.zero);
    expect(m.attachedTo(W.main), isEmpty);
    expect(m.isDragging, isFalse);

    m.setRect(W.pl, const Rect.fromLTWH(0, 0, 1, 1));
    m.setRect(W.main, const Rect.fromLTWH(10, 10, 275, 116));
    expect(m.rectOf(W.main)!.topLeft, const Offset(10, 10));
    m.unregister(W.eq);
    expect(m.rectOf(W.eq), isNull);
  });

  test("resizes of a shown window are flushed one at a time", () async {
    final main = _Window(), eq = _Window();
    final m = _manager()
      ..register(
        W.main,
        rect: const Rect.fromLTWH(0, 0, 100, 100),
        window: main,
      )
      ..register(W.eq, rect: const Rect.fromLTWH(0, 100, 100, 100), window: eq);
    main.calls.clear();
    eq.calls.clear();
    m
      ..setRect(W.main, const Rect.fromLTWH(0, 0, 200, 200))
      ..setRect(W.eq, const Rect.fromLTWH(0, 200, 200, 200))
      // The same size moves the window straight away, or waits for a frame.
      ..setRect(W.eq, const Rect.fromLTWH(5, 200, 200, 200));
    expect(main.calls, isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(main.calls.single, startsWith("frame"));
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(eq.calls.single, startsWith("frame"));
    m.setRect(W.eq, const Rect.fromLTWH(9, 200, 200, 200));
    expect(eq.calls.last, "position Offset(9.0, 200.0)");
  });

  test("a dragged window docks to the windows it was left beside", () {
    final m = _manager()
      ..register(W.main, rect: const Rect.fromLTWH(100, 100, 275, 116))
      ..register(W.eq, rect: const Rect.fromLTWH(100, 216, 275, 116))
      ..register(W.pl, rect: const Rect.fromLTWH(800, 500, 275, 232));
    expect(m.attachedTo(W.main), {W.eq});
    // Dragging the main window takes the attached one along, and docks
    // them against the playlist, which was left behind.
    m
      ..beginDrag(W.main, const Offset(105, 105))
      ..updateDrag(const Offset(105 + 415, 105 + 280));
    expect(m.isDragging, isTrue);
    m.endDrag();
    expect(m.isDragging, isFalse);
    expect(m.rectOf(W.eq)!.top - m.rectOf(W.main)!.top, 116);
    // Snapping off, the windows stay where they were dropped.
    m.snapEnabled = false;
    m
      ..beginDrag(W.main, const Offset(105, 105))
      ..updateDrag(const Offset(105 + 3, 105 + 3))
      ..endDrag();
    // Docked to the screen edge too.
    m.snapEnabled = true;
    final at = m.rectOf(W.main)!.topLeft;
    m
      ..beginDrag(W.main, at + const Offset(5, 5))
      ..updateDrag(const Offset(12, 12))
      ..endDrag();
    expect(m.rectOf(W.main)!.topLeft, Offset.zero);
    m.keepOnScreen = false;
    m
      ..beginDrag(W.eq, const Offset(5, 5))
      ..updateDrag(const Offset(7, 7))
      ..endDrag();
  });

  test("snap points dock two windows by the place they name", () {
    final m = _manager()
      ..register(W.main, rect: const Rect.fromLTWH(100, 100, 275, 116))
      ..register(W.pl, rect: const Rect.fromLTWH(600, 600, 275, 232))
      ..setSnapPoints(W.main, const [
        DockSnapPoint("a", Offset(0, 116)),
      ])
      ..setSnapPoints(W.pl, const [
        DockSnapPoint("a", Offset.zero),
      ]);
    m
      ..beginDrag(W.pl, const Offset(605, 605))
      ..updateDrag(const Offset(605 - 497, 605 - 387))
      ..endDrag();
    expect(m.rectOf(W.pl)!.topLeft, const Offset(100, 216));
  });

  group("native menu items", () {
    test("encode nested items, with an id and a callback for each", () {
      final chosen = <String>[];
      final callbacks = <int, VoidCallback>{};
      final spec = NativeMenu.encode([
        NativeMenuItem(label: "A", onSelected: () => chosen.add("a")),
        const NativeMenuItem.separator(),
        const NativeMenuItem(
          label: "Off",
          checkable: true,
          mixed: true,
          shortcut: "Ctrl+O",
        ),
        NativeMenuItem(
          label: "Sub",
          children: [
            NativeMenuItem(
              label: "B",
              checked: true,
              mixed: true,
              onSelected: () => chosen.add("b"),
            ),
          ],
        ),
      ], callbacks);
      expect(spec[0], {
        "label": "A",
        "checked": false,
        "enabled": true,
        "id": 1,
      });
      expect(spec[1], {"separator": true});
      expect(spec[2]["enabled"], isFalse);
      expect(spec[2]["mixed"], isTrue);
      expect(spec[2]["shortcut"], "Ctrl+O");
      final sub = spec[3]["items"]! as List;
      expect((sub.single as Map).containsKey("mixed"), isFalse);
      expect(spec[3]["enabled"], isTrue);
      for (final c in callbacks.values) {
        c();
      }
      expect(chosen, ["a", "b"]);
      expect(NativeMenu.isSupported, isTrue);
    });

    test("a player card carries its state", () {
      var presses = 0;
      void press() => presses++;
      final card = NativePlayerCard(
        title: "T",
        playing: true,
        shuffle: false,
        repeatMode: -1,
        hasTracks: true,
        elapsedSec: 3,
        onPrevious: press,
        onTogglePlay: press,
        onNext: press,
        onShuffle: press,
        onRepeat: press,
        durationSec: 60,
      );
      card
        ..onPrevious()
        ..onNext();
      expect(presses, 2);
      expect(card.showProgress, isTrue);
      expect(NativeMenuItem.card(card).card, card);
    });
  });

  group("desktop scale", () {
    test("rects scale on every side", () {
      expect(
        DesktopScale.scaleRect(const Rect.fromLTWH(10, 20, 30, 40), 1.5),
        const Rect.fromLTRB(15, 30, 60, 90),
      );
      expect(DesktopScale.factor, 1);
    });

    testWidgets("a view is drawn at the pixel ratio times the scale", (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(1200, 900)
        ..devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final config = DesktopScale.viewConfiguration(tester.view, 1.5);
      expect(config.devicePixelRatio, 3);
      expect(config.logicalConstraints.maxWidth, 400);
    });

    test("pointer positions and distances divide by the scale", () {
      final packet = DesktopScale.scalePointers(
        const PointerDataPacket(
          data: [
            PointerData(
              physicalX: 300,
              physicalY: 150,
              physicalDeltaX: 30,
              physicalDeltaY: 15,
              scrollDeltaX: 3,
              scrollDeltaY: 6,
              panX: 30,
              panY: 60,
              panDeltaX: 3,
              panDeltaY: 6,
              radiusMajor: 30,
              radiusMinor: 15,
              radiusMin: 3,
              radiusMax: 60,
            ),
          ],
        ),
        3,
      );
      final data = packet.data.single;
      expect((data.physicalX, data.physicalY), (100, 50));
      expect((data.physicalDeltaX, data.physicalDeltaY), (10, 5));
      expect((data.scrollDeltaX, data.scrollDeltaY), (1, 2));
      expect((data.panX, data.panDeltaY), (10, 2));
      expect((data.radiusMajor, data.radiusMax), (10, 20));
      data.respond(allowPlatformDefault: true);
    });

    testWidgets("widgets are told the size and ratio they are drawn at", (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(1200, 900)
        ..devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      late MediaQueryData seen;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData.fromView(tester.view),
          child: DesktopScaledMedia(
            scale: 2,
            child: Builder(
              builder: (context) {
                seen = MediaQuery.of(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      expect(seen.size, const Size(300, 225));
      expect(seen.devicePixelRatio, 4);
    });
  });

  test("the unused window members are inert", () {
    final window = _Window();
    expect(window.frame, Rect.zero);
    window.setFrame(const Rect.fromLTWH(1, 2, 3, 4));
    expect(window.frame.width, 3);
    expect(Uint8List(0), isEmpty);
  });
}
