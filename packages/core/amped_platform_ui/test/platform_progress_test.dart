import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:cupertino_ui/cupertino_ui.dart"
    show CupertinoActivityIndicator, CupertinoLinearActivityIndicator;
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:flutter_test/flutter_test.dart";
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";
import "package:yaru/yaru.dart";

import "pump.dart";

void main() {
  Future<void> ring(WidgetTester tester, PlatformLook look, [double? value]) =>
      pump(tester, look, PlatformProgressRing(value: value));
  Future<void> bar(WidgetTester tester, PlatformLook look, [double? value]) =>
      pump(
        tester,
        look,
        SizedBox(width: 120, child: PlatformProgressBar(value: value)),
      );

  testWidgets("Apple's rings spin its spinner and fill a glass ring", (
    tester,
  ) async {
    await ring(tester, PlatformLook.drawnGlass);
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    await ring(tester, PlatformLook.drawnGlass, 0.5);
    expect(find.byType(GlassProgressIndicator), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets("Apple's bar is its own, or glass with no end, and fits", (
    tester,
  ) async {
    for (final value in [null, 0.5]) {
      await bar(tester, PlatformLook.drawnGlass, value);
      expect(
        find.byType(
          value == null
              ? GlassProgressIndicator
              : CupertinoLinearActivityIndicator,
        ),
        findsOneWidget,
      );
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(tester.getSize(find.byType(PlatformProgressBar)).width, 120);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets("Linux has Yaru's ring and bar", (tester) async {
    await ring(tester, PlatformLook.yaru, 0.5);
    expect(find.byType(YaruCircularProgressIndicator), findsOneWidget);
    await bar(tester, PlatformLook.yaru, 0.5);
    expect(find.byType(YaruLinearProgressIndicator), findsOneWidget);
  });

  testWidgets("Windows has Fluent's ring and bar", (tester) async {
    await ring(tester, PlatformLook.fluent, 0.5);
    expect(find.byType(fluent.ProgressRing), findsOneWidget);
    await bar(tester, PlatformLook.fluent, 0.5);
    expect(find.byType(fluent.ProgressBar), findsOneWidget);
  });

  testWidgets("Android has Material's newest ring and bar", (tester) async {
    await ring(tester, PlatformLook.material, 0.5);
    expect(
      tester
          .widget<CircularProgressIndicator>(
            find.byType(CircularProgressIndicator),
          )
          // ignore: deprecated_member_use
          .year2023,
      isFalse,
    );
    await bar(tester, PlatformLook.material, 0.5);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          // ignore: deprecated_member_use
          .year2023,
      isFalse,
    );
  });
}
