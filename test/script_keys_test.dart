import "package:amped/src/app/script_keys.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("keys are named as the skins' scripts write them", () {
    expect(ScriptKeys.nameOf(LogicalKeyboardKey.arrowUp), "up");
    expect(ScriptKeys.nameOf(LogicalKeyboardKey.enter), "return");
    expect(ScriptKeys.nameOf(LogicalKeyboardKey.escape), "esc");
    expect(ScriptKeys.nameOf(LogicalKeyboardKey.pageDown), "pagedown");
    expect(ScriptKeys.nameOf(LogicalKeyboardKey.controlRight), "ctrl");
    expect(ScriptKeys.nameOf(LogicalKeyboardKey.shiftLeft), "shift");
    expect(ScriptKeys.nameOf(LogicalKeyboardKey.keyA), "a");
    expect(ScriptKeys.nameOf(LogicalKeyboardKey.f5), "f5");
    expect(ScriptKeys.nameOf(LogicalKeyboardKey.f12), "f12");
  });

  test("a key with no name is not told to the scripts", () {
    expect(ScriptKeys.nameOf(LogicalKeyboardKey.audioVolumeUp), isNull);
  });
}
