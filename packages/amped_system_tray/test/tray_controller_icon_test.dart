import "package:amped_storage/amped_storage.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:amped_tray/amped_tray.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

class _Host implements TrayControllerHost {
  final List<String> calls = [];

  @override
  List<NativeMenuItem> buildMenu() {
    calls.add("buildMenu");
    return [NativeMenuItem(label: "Menu ${calls.length}")];
  }

  @override
  List<NativeMenuItem> buildLiveItems() {
    calls.add("live");
    return const [NativeMenuItem(label: "0:01", live: true)];
  }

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

class _Icon implements TrayHost {
  _Icon({this.accepts = true});

  final bool accepts;
  final List<String> calls = [];
  VoidCallback? activate;

  @override
  bool get available => accepts;

  @override
  Future<bool> start({
    required String iconAsset,
    required String tooltip,
    required List<NativeMenuItem> items,
    VoidCallback? onActivate,
  }) async {
    calls.add("start");
    activate = onActivate;
    return accepts;
  }

  @override
  void setMenu(List<NativeMenuItem> items) => calls.add("setMenu");

  @override
  void update(List<NativeMenuItem> items, {bool partial = false}) =>
      calls.add(partial ? "updatePartial" : "update");

  @override
  void dispose() => calls.add("dispose");
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SystemTrayBloc bloc;
  late _Host host;
  late _Icon icon;
  late TrayController tray;
  final channelCalls = <MethodCall>[];
  var channelMissing = false;

  setUp(() {
    channelCalls.clear();
    channelMissing = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel("test/tray"), (
          call,
        ) async {
          channelCalls.add(call);
          if (channelMissing) throw MissingPluginException();
          return null;
        });
    bloc = SystemTrayBloc(
      SystemTrayApi(MemoryKeyValueStore({"amped.tray_mode": "keepDock"})),
    );
    host = _Host();
    icon = _Icon();
    tray = TrayController(
      bloc: bloc,
      host: host,
      channel: const MethodChannel("test/tray"),
      trayHost: icon,
    );
  });

  tearDown(() async {
    tray.dispose();
    await bloc.close();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel("test/tray"), null);
  });

  test(
    "with an icon the tray is active and hides and shows the windows",
    () async {
      await tray.initialize();
      // A second call, with the icon up, does nothing more.
      await tray.initialize();
      expect(icon.calls.where((c) => c == "start"), hasLength(1));
      expect(tray.active, isTrue);
      expect(tray.missing, isFalse);
      expect(host.calls, contains("changed"));

      host.calls.clear();
      tray.hideToTray();
      tray.hideToTray();
      expect(tray.hidden, isTrue);
      expect(host.calls, ["hide", "changed"]);

      host.calls.clear();
      tray.toggleWindows();
      expect(tray.hidden, isFalse);
      expect(host.calls, ["show", "main", "changed", "activate"]);
      tray.toggleWindows();
      expect(tray.hidden, isTrue);
      if (channelCalls.isNotEmpty) {
        expect(channelCalls.map((c) => c.method), contains("setHiddenToTray"));
      }
    },
  );

  test("a click on the icon asks the app for its popup", () async {
    await tray.initialize();
    icon.activate!();
    expect(host.calls, contains("popup"));
  });

  test(
    "the menu is rebuilt when what plays changes, and nudged each second",
    () async {
      await tray.initialize();
      icon.calls.clear();
      tray.follow(key: "a", elapsedSec: 0);
      tray.follow(key: "a", elapsedSec: 0);
      tray.follow(key: "a", elapsedSec: 1);
      tray.follow(key: "b", elapsedSec: 2);
      expect(icon.calls, ["setMenu", "updatePartial", "setMenu"]);
      tray.refresh();
      expect(icon.calls.last, anyOf("update", "setMenu"));
    },
  );

  test("an icon the system refused leaves the tray unused", () async {
    final refusing = _Icon(accepts: false);
    final other = TrayController(
      bloc: bloc,
      host: host,
      channel: const MethodChannel("test/tray"),
      trayHost: refusing,
    );
    addTearDown(other.dispose);
    await other.initialize();
    expect(other.active, isFalse);
    other.hideToTray();
    expect(other.hidden, isFalse);
  });

  test(
    "switching the mode off takes the icon away and shows the windows",
    () async {
      await tray.initialize();
      tray.hideToTray();
      host.calls.clear();
      await tray.setMode(TrayMode.off);
      expect(icon.calls, contains("dispose"));
      expect(tray.hidden, isFalse);
      expect(host.calls, contains("show"));
      expect(tray.active, isFalse);
      await tray.setMode(TrayMode.keepDock);
      expect(tray.active, isTrue);
      await tray.setMode(TrayMode.keepDock);
    },
  );

  test("the runner not listening yet is not an error", () async {
    channelMissing = true;
    await tray.initialize();
    tray.hideToTray();
    tray.showFromTray();
    await tray.setMode(TrayMode.off);
  });
}
