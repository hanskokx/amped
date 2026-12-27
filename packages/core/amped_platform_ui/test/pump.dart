import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

/// Draws [child] in [look], on a screen with room for it.
Future<void> pump(WidgetTester tester, PlatformLook look, Widget child) async {
  tester.view
    ..physicalSize = const Size(900, 1400)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, app) => PlatformLookScope(look: look, child: app!),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
  await settle(tester);
}

/// A few frames: a ring that spins never settles.
Future<void> settle(WidgetTester tester) async {
  for (var frame = 0; frame < 8; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> press(WidgetTester tester, Finder finder) async {
  await tester.tap(finder.first, warnIfMissed: false);
  await settle(tester);
}
