import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "shell_harness.dart";

void main() {
  setUpAll(enableFlutterWindowing);

  test("a real shell starts on fake windows", () async {
    final harness = await ShellHarness.start();
    expect(harness.host.windows, isNotEmpty);
    await harness.stop();
  });
}
