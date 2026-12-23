import "dart:convert";
import "dart:io";

import "package:amped_preset/src/preset.dart";
import "package:amped_preset/src/preset_expression.dart";
import "package:test/test.dart";

/// The VS Code extension colors the names the language has.
void main() {
  final grammar =
      jsonDecode(
            File(
              "../../../editors/vscode-maki/syntaxes/"
              "amped-preset.tmLanguage.json",
            ).readAsStringSync(),
          )
          as Map<String, Object?>;

  Set<String> listed(String rule) {
    final match =
        ((grammar["repository"]! as Map)[rule] as Map)["match"] as String;
    return RegExp(r"\(\?:([^)]*)\)").firstMatch(match)![1]!.split("|").toSet();
  }

  test("its functions are the language's", () {
    expect(listed("functions"), PresetExpressionCompiler.functions);
  });

  test("its built-in names are the language's", () {
    expect(listed("builtins"), {
      ...PresetSlots.inputs,
      ...PresetSlots.shapeInputs,
      ...PresetSlots.warpInputs,
      ...PresetSlots.frameOutputs,
      ...PresetSlots.warpOutputs,
      ...PresetSlots.shapeOutputs,
    });
  });
}
