import "dart:io";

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

  test("the About panel's coffee button opens the page", () async {
    final launched = <MethodCall>[];
    const urlLauncher = MethodChannel("plugins.flutter.io/url_launcher");
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(urlLauncher, (call) async {
          launched.add(call);
          return true;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(urlLauncher, null);
    });
    await call("buyMeACoffee");
    await pumpEventQueue();
    expect(launched, hasLength(1));
    expect(
      (launched.single.arguments as Map)["url"],
      "https://buymeacoffee.com/amped.player",
    );
  });

  test("the About panel's Licenses button opens the list", () async {
    await call("licenses");
    await pumpEventQueue();
    expect(h.shell.dialogManager.windows, contains(AmpedDialog.licenses));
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

  test(
    "the studios are listed for the Window menu and opened from it",
    () async {
      await h.shell.menuBar.sync();
      final studios = sent
          .firstWhere((c) => c.method == "setStudios")
          .arguments;
      expect(
        [for (final studio in studios as List) (studio as Map)["key"]],
        contains("vis"),
      );
      await h.shell.menuBar.handleCall(const MethodCall("openStudio", "vis"));
      expect(h.shell.studio, isNotNull);
    },
  );

  test("the About panel's button labels go with them", () async {
    await h.shell.menuBar.sync();
    final call = sent.firstWhere((c) => c.method == "setNativeMenuLabels");
    final labels = (call.arguments as Map)["labels"] as Map;
    expect(labels, containsPair("buyMeACoffee", isNotEmpty));
    expect(labels, containsPair("aboutReportBug", isNotEmpty));
    expect(labels, containsPair("aboutLicenses", isNotEmpty));
  }, skip: Platform.isMacOS ? false : "labels are only sent on macOS");
}
