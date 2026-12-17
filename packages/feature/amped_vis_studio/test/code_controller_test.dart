import "package:amped_vis_studio/src/editor/code_controller.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TextEditingValue at(String text, [int? offset]) => TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: offset ?? text.length),
  );

  test("indents a new line, further after a block's start", () {
    expect(PresetCodeController.newLine(at("  a = 1")).text, "  a = 1\n  ");
    expect(PresetCodeController.newLine(at("repeat 3")).text, "repeat 3\n  ");
  });

  test("indents and outdents the selected lines", () {
    final shifted = PresetCodeController.tab(
      const TextEditingValue(
        text: "a\nb",
        selection: TextSelection(baseOffset: 0, extentOffset: 3),
      ),
    );
    expect(shifted.text, "  a\n  b");
    expect(PresetCodeController.tab(shifted, back: true).text, "a\nb");
  });
}
