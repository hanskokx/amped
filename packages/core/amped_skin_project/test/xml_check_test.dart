import "dart:io";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:test/test.dart";

List<(XmlFaultKind, int, String?)> faults(
  String source, {
  bool oneRoot = false,
}) => [
  for (final f in checkXml(source, oneRoot: oneRoot)) (f.kind, f.line, f.name),
];

void main() {
  test("the modern skin that ships has nothing wrong", () {
    final opened =
        SkinProject.openArchive(
              File(
                "../amped_wasabi/assets/skins/Amped-Modern.wal",
              ).readAsBytesSync(),
            )
            as SkinOpened;
    expect([
      for (final issue in opened.project.validate())
        if (issue.code.name.startsWith("xml")) "$issue",
    ], isEmpty);
  });

  const declaration = '<?xml version="1.0"?>';
  const skin = "$declaration\n<WasabiXML>\n  <skininfo/>\n</WasabiXML>\n";

  test("a whole skin.xml has nothing wrong", () {
    expect(faults(skin, oneRoot: true), isEmpty);
    expect(faults("﻿\n$skin", oneRoot: true), isEmpty);
  });

  test("a file pasted twice is told apart", () {
    expect(faults("$skin$skin", oneRoot: true), [
      (XmlFaultKind.declarationNotFirst, 5, null),
      (XmlFaultKind.secondRoot, 6, "WasabiXML"),
    ]);
  });

  test("an included file may hold several elements", () {
    expect(faults('<groupdef id="a"/>\n<groupdef id="b"/>'), isEmpty);
  });

  test("tags that do not pair up", () {
    expect(faults("<a>\n<b>\n</a>"), [(XmlFaultKind.unclosed, 2, "b")]);
    expect(faults("<a>\n</b>\n</a>"), [(XmlFaultKind.unopened, 2, "b")]);
    expect(faults("<a>\n<b/>"), [(XmlFaultKind.unclosed, 1, "a")]);
    // As the player reads names, whatever their case.
    expect(faults("<Layer></layer>"), isEmpty);
  });

  test("markup that never ends", () {
    for (final source in [
      "<a>\n<!-- text",
      '<a x="1>\n',
      "<a\n",
      "<a/>\n<?pi ",
      "<a/>\n<![CDATA[ x",
    ]) {
      expect(
        faults(source).map((f) => f.$1),
        contains(XmlFaultKind.unterminated),
        reason: source,
      );
    }
  });

  test("what skins get away with is let be", () {
    expect(
      faults(
        '<a tip="x > y & z">1 < 2 &nbsp;<!-- - -- --><![CDATA[<b>]]></a> '
        "<!DOCTYPE a>",
      ),
      isEmpty,
    );
  });
}
