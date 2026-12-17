import "package:amped_storage/amped_storage.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("defaults to the tray with the Dock icon kept", () async {
    final prefs = MemoryKeyValueStore();
    expect(TrayMode.load(prefs), TrayMode.keepDock);
  });

  test("remembers a saved mode", () async {
    final prefs = MemoryKeyValueStore();
    await TrayMode.off.save(prefs);
    expect(TrayMode.load(prefs), TrayMode.off);
  });

  test("an unknown mode falls back to the default", () async {
    final prefs = MemoryKeyValueStore({"amped.tray_mode": "nonsense"});
    expect(TrayMode.load(prefs), TrayMode.keepDock);
  });

  test("only the off mode goes without a tray icon", () {
    expect(TrayMode.keepDock.usesTray, isTrue);
    expect(TrayMode.hideDock.usesTray, isTrue);
    expect(TrayMode.off.usesTray, isFalse);
    expect(TrayMode.hideDock.hidesDock, isTrue);
    expect(TrayMode.keepDock.hidesDock, isFalse);
  });

  test("every mode can be picked", () {
    expect(TrayMode.available, TrayMode.values);
  });
}
