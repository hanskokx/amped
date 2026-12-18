import "dart:async";

import "package:flutter_test/flutter_test.dart";

/// Runs every test with hit-test misses fatal.
///
/// A tap whose point would not reach the widget the finder names fails the
/// test instead of warning, so a widget hidden behind another, scrolled out
/// of sight, or covered by an overlay cannot pass silently. A test that
/// means to tap through a widget passes `warnIfMissed: false`.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  WidgetController.hitTestWarningShouldBeFatal = true;
  await testMain();
}
