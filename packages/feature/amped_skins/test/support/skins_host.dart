import "dart:io";

import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";
import "package:path_provider_platform_interface/path_provider_platform_interface.dart";
import "package:plugin_platform_interface/plugin_platform_interface.dart";

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.path);

  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}

/// What the Preferences skin pages ask of the app, over a real
/// [SkinManager] with the built-in skins installed in a temporary folder.
class TestSkinsHost extends ChangeNotifier implements SkinsPreferencesHost {
  TestSkinsHost._(this.skins, this.previewer, this.store);

  /// Loads the manager; call inside `tester.runAsync`.
  static Future<TestSkinsHost> create(Directory temp) async {
    PathProviderPlatform.instance = _Paths(temp.path);
    final store = MemoryKeyValueStore();
    final manager = await SkinManager.load(store: store);
    final registry = await SkinRegistry.load(temp);
    return TestSkinsHost._(
      manager,
      SkinPreviewer(registry, SkinManager.defaultFormats),
      store,
    );
  }

  @override
  final SkinManager skins;

  @override
  final SkinPreviewer previewer;

  final MemoryKeyValueStore store;

  @override
  final WasabiHost wasabiStorage = WasabiPreviewHost(title: "Storage");

  @override
  WasabiScriptRuntime? scripts;

  final Set<SkinWindow> open = {};
  int closed = 0;

  @override
  Skin get skin => skins.current;

  @override
  bool isOpen(SkinWindow window) => open.contains(window);

  @override
  void setOpen(SkinWindow window, bool value) {
    if (value) {
      open.add(window);
    } else {
      open.remove(window);
    }
    notifyListeners();
  }

  @override
  String optionLabel(String label) => label;

  /// The skins reported broken.
  final List<(String, Uri?)> reports = [];

  @override
  void reportSkin(String name, {Uri? link}) => reports.add((name, link));

  @override
  void close() => closed++;
}

/// The built-in skin named [name].
SkinInfo skinNamed(TestSkinsHost host, String name) =>
    host.skins.skins.firstWhere((s) => s.name == name);
