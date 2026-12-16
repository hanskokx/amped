import "package:amped_storage/amped_storage.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

/// Notes what the controller asked of the app.
class _Host implements TrayControllerHost {
  final List<String> calls = [];

  @override
  List<NativeMenuItem> buildMenu() => const [];
  @override
  List<NativeMenuItem> buildLiveItems() => const [];
  @override
  void openPopup() => calls.add("popup");
  @override
  void hideWindows() => calls.add("hide");
  @override
  void showWindows() => calls.add("show");
  @override
  void showMainWindow() => calls.add("main");
  @override
  void activateApplication() => calls.add("activate");
  @override
  void changed() => calls.add("changed");
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SystemTrayBloc bloc;
  late _Host host;
  late TrayController tray;

  setUp(() {
    bloc = SystemTrayBloc(SystemTrayApi(MemoryKeyValueStore()));
    host = _Host();
    tray = TrayController(
      bloc: bloc,
      host: host,
      channel: const MethodChannel("test"),
    );
  });

  tearDown(() async {
    tray.dispose();
    await bloc.close();
  });

  test("without an icon the tray is not in use and hides nothing", () {
    expect(tray.active, isFalse);

    tray.hideToTray();
    tray.toggleWindows();

    expect(tray.hidden, isFalse);
    expect(host.calls, isEmpty);
  });

  test("showing from the tray does nothing while the windows are shown", () {
    tray.showFromTray();

    expect(host.calls, isEmpty);
  });

  test(
    "a mode is saved, and turning the tray off leaves the windows alone",
    () async {
      var notified = 0;
      tray.addListener(() => notified++);

      await tray.setMode(TrayMode.off);

      expect(tray.mode, TrayMode.off);
      expect(tray.active, isFalse);
      expect(host.calls, ["changed"]);
      expect(notified, 1);
    },
  );

  test("the mini-player's choices are saved and tell listeners", () async {
    var notified = 0;
    tray.addListener(() => notified++);
    const choices = TrayMiniPlayerPrefs(artwork: false);

    await tray.setMiniPlayer(choices);

    expect(tray.miniPlayer, choices);
    expect(notified, 1);
  });

  test("following playback without a menu does nothing", () {
    tray.follow(key: "a", elapsedSec: 1);

    expect(host.calls, isEmpty);
  });
}
