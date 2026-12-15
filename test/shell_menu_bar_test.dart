import "package:amped/src/app/amped_shell.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped_skin/amped_skin.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "shell_harness.dart";

void main() {
  late ShellHarness h;
  late List<MethodCall> sent;

  setUpAll(enableFlutterWindowing);

  setUp(() async {
    h = await ShellHarness.start();
    sent = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ampedChannel, (call) async {
          sent.add(call);
          return null;
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ampedChannel, null);
    await h.stop();
  });

  Future<void> call(String method, [Object? arguments]) =>
      h.shell.menuBar.handleCall(MethodCall(method, arguments));

  test("a window is toggled from the menu bar", () async {
    await call("toggleWindow", "pl");
    await call("toggleWindow", "nonsense");
    await call("showMainWindow");
    expect(h.shell.windowOpenness.isOpen(SkinWindow.main), isTrue);
  });

  test("the player's settings are toggled from it", () async {
    final onTop = h.player.alwaysOnTop;
    await call("toggleAlwaysOnTop");
    expect(h.player.alwaysOnTop, !onTop);
    await call("toggleWindowShade");
    final scale = h.player.uiScale;
    await call("toggleUiScale");
    expect(h.player.uiScale, isNot(scale));
    expect(sent.map((c) => c.method), contains("setUiScale"));
    await call("setUiScale", {"scale": 1.0});
    expect(h.player.uiScale, 1.0);
  });

  test("files, commands and clicks come in from the system", () async {
    await call("openFiles", <String>[]);
    await call("notificationClicked", <String>["a"]);
    await call("remoteCommand", {"command": "pause", "position": null});
    await call("remoteCommand", {"command": "seek", "position": 3.0});
  });

  test("the skin pages and dialogs open from it", () async {
    await call("skinBrowser");
    await call("onlineSkinBrowser");
    await call("preferences");
    await call("about");
    expect(h.shell.dialogManager.windows, contains(AmpedDialog.preferences));
    await call("selectSkin", "Amped Modern");
    await call("selectSkin", "No such skin");
    await call("selectColorTheme", "x");
    await call("shareColorThemes");
  });

  test("what the menu bar shows is sent to it", () async {
    await h.shell.menuBar.sync();
    final methods = sent.map((c) => c.method).toList();
    expect(
      methods,
      containsAll([
        "setAlwaysOnTop",
        "setWindowShade",
        "setWindows",
        "setUiScale",
        "setSkins",
      ]),
    );
    final skins = sent.firstWhere((c) => c.method == "setSkins").arguments;
    expect((skins as Map)["names"], contains("Amped Classic"));
  });
}
