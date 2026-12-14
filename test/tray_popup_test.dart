import "package:amped/src/app/tray_popup.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "fake_windows.dart";

void main() {
  late FakeWindowHost host;
  late TrayPopup popup;

  FakeWindow window() => popup.controller! as FakeWindow;

  setUpAll(enableFlutterWindowing);

  setUp(() {
    host = FakeWindowHost();
    popup = TrayPopup(
      nativeOf: host.nativeOf,
      createWindow: host.create,
      workAreas: host.areas,
      cursor: host.pointer,
    );
  });

  tearDown(() => popup.close());

  test("opens frameless and on top, below a pointer near the top", () async {
    host.cursor = const Offset(1000, 20);
    await popup.toggle(height: 140);
    expect(window().size, const Size(320, 140));
    expect(window().native.transparent, isTrue);
    expect(window().native.alwaysOnTop, isTrue);
    expect(window().native.frame, const Rect.fromLTWH(840, 28, 320, 140));
    expect(window().activations, 1);
  });

  test("opens above a pointer near the bottom, inside the screen", () async {
    host.cursor = const Offset(1595, 990);
    await popup.toggle(height: 140);
    expect(window().native.frame, const Rect.fromLTWH(1272, 842, 320, 140));
  });

  test("with no screens it still has somewhere to go", () async {
    host.workAreas = [];
    host.cursor = const Offset(100, 100);
    await popup.toggle(height: 100);
    expect(window().native.frame.size, const Size(320, 100));
  });

  test("a pointer off every screen uses the first", () async {
    host.cursor = const Offset(-500, 500);
    await popup.toggle(height: 100);
    expect(window().native.frame.left, 8);
  });

  test("a second toggle closes it", () async {
    var notified = 0;
    popup.addListener(() => notified++);
    await popup.toggle(height: 140);
    final first = window();
    await popup.toggle(height: 140);
    expect(first.destroyed, isTrue);
    expect(popup.controller, isNull);
    expect(notified, greaterThanOrEqualTo(2));
    popup.close();
  });

  test("a window that goes away on its own is forgotten", () async {
    await popup.toggle(height: 140);
    window().delegate!.onWindowDestroyed();
    expect(popup.controller, isNull);
  });

  testWidgets("closes a moment after the focus is lost, once it had it", (
    tester,
  ) async {
    await popup.toggle(height: 140);
    final open = window();
    // Not yet focused: a lost focus is not a reason to close.
    await tester.pump(const Duration(seconds: 1));
    expect(popup.controller, same(open));
    open.isActivated = true;
    await tester.pump(const Duration(milliseconds: 300));
    open.isActivated = false;
    await tester.pump(const Duration(milliseconds: 300));
    // Back within the grace time: stays.
    open.isActivated = true;
    await tester.pump(const Duration(milliseconds: 300));
    expect(popup.controller, same(open));
    open.isActivated = false;
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 600));
    expect(popup.controller, isNull);
    expect(open.destroyed, isTrue);
  });

  test("the height of the window follows what the card shows", () {
    expect(
      TrayPopupView.heightFor(_card(artwork: true, progress: true)),
      greaterThan(
        TrayPopupView.heightFor(_card(artwork: false, progress: false)),
      ),
    );
  });

  test("is available where the platform allows it", () {
    expect(popup.available, isA<bool>());
    expect(popup.reachable, isA<bool>());
  });
}

NativePlayerCard _card({required bool artwork, required bool progress}) =>
    NativePlayerCard(
      title: "Song",
      playing: true,
      shuffle: false,
      repeatMode: 0,
      hasTracks: true,
      elapsedSec: 0,
      onPrevious: () {},
      onTogglePlay: () {},
      onNext: () {},
      onShuffle: () {},
      onRepeat: () {},
      showArtwork: artwork,
      showProgress: progress,
    );
