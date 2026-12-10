import "package:amped/src/platform/tray_mode.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  test("defaults to the tray with the Dock icon kept", () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(TrayMode.load(prefs), TrayMode.keepDock);
  });

  test("remembers a saved mode", () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await TrayMode.off.save(prefs);
    expect(TrayMode.load(prefs), TrayMode.off);
  });

  test("an unknown mode falls back to the default", () async {
    SharedPreferences.setMockInitialValues({"amped.tray_mode": "nonsense"});
    final prefs = await SharedPreferences.getInstance();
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
