import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("Amped's colors cover every kind a language gives", () {
    const sources = {
      CodeLanguage.maki: '/** d */ int a = b(c.d) + E_F; // x\n#include "a"',
      CodeLanguage.xml: '<!-- c --><a b="c"/>',
      CodeLanguage.preset: "amped-preset 1\nname: x\n[init]\na = sin(#000000)",
      CodeLanguage.ini: "[a]\nb=c\nd=#000000",
      CodeLanguage.visColors: "1,2,3",
    };
    for (final palette in [AmpedPalette.site, AmpedPalette.light]) {
      for (final MapEntry(:key, :value) in sources.entries) {
        for (final span in key.highlight(value)) {
          expect(palette.syntax, contains(span.kind));
        }
      }
    }
  });

  test("comments follow the language", () {
    const value = TextEditingValue(
      text: "  <a/>",
      selection: TextSelection.collapsed(offset: 2),
    );
    final commented = toggleComment(value, CodeLanguage.xml.comments);
    expect(commented.text, "  <!-- <a/> -->");
    expect(
      toggleComment(commented, CodeLanguage.xml.comments).text,
      value.text,
    );
    expect(toggleComment(value, CodeLanguage.plain.comments).text, value.text);
    final block = toggleBlockComment(
      const TextEditingValue(
        text: "a b c",
        selection: TextSelection(baseOffset: 2, extentOffset: 3),
      ),
      CodeLanguage.maki.comments,
    );
    expect(block.text, "a /* b */ c");
    expect(
      toggleBlockComment(block, CodeLanguage.maki.comments).text,
      "a b c",
    );
  });
}
