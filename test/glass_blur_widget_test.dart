import "package:amped/src/app/glass_blur.dart";
import "package:amped_skin/amped_skin.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "fake_windows.dart";
import "shell_harness.dart";

void main() {
  late ShellHarness h;

  setUpAll(enableFlutterWindowing);

  Future<void> start(WidgetTester tester) async {
    h = (await tester.runAsync(ShellHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
  }

  List<String> blurs() => [
    for (final call in (h.host.nativeOf(
      h.shell.windowState.controllers[SkinWindow.main]!,
    ) as FakeNativeWindow).calls)
      if (call == "setBlurMask") call,
  ];

  Future<void> show(WidgetTester tester, Color color, {bool? enabled}) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: GlassBlur(
          shell: h.shell,
          window: SkinWindow.main,
          enabled: enabled ?? true,
          child: SizedBox(
            width: 200,
            height: 100,
            child: ColoredBox(color: color),
          ),
        ),
      ),
    );
  }

  /// Lets the window be looked at: the timer, the picture and the pass over
  /// its pixels, which run off the test's clock.
  Future<void> look(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump();
  }

  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 40 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
  }

  testWidgets("glass is found and blurred behind", (tester) async {
    await start(tester);
    await show(tester, const Color(0x80808080));
    await look(tester);
    await until(tester, () => blurs().isNotEmpty);
    expect(blurs(), isNotEmpty);
    // Replaced by another window's: looked at again from the start.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets("a window with no glass is not blurred, and seldom looked at", (
    tester,
  ) async {
    await start(tester);
    await show(tester, const Color(0xFF808080));
    await look(tester);
    expect(blurs(), isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 40));
  });

  testWidgets("glass that goes away has its blur taken off", (tester) async {
    await start(tester);
    await show(tester, const Color(0x80808080));
    await look(tester);
    await until(tester, () => blurs().isNotEmpty);
    final before = blurs().length;
    await show(tester, const Color(0xFF808080));
    await tester.pump(const Duration(seconds: 5));
    await until(tester, () => blurs().length > before);
    expect(blurs().length, greaterThan(before));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 40));
  });

  testWidgets("it does nothing where the platform cannot blur", (
    tester,
  ) async {
    await start(tester);
    await show(tester, const Color(0x80808080), enabled: false);
    await tester.pump(const Duration(seconds: 10));
    expect(blurs(), isEmpty);
  });
}
