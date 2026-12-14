import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

import "synthetic_skin.dart";

void main() {
  testWidgets("built-in controls load as the objects Wasabi draws itself", (
    tester,
  ) async {
    final skin = await loadSyntheticSkin(tester, """
<container id="main"><layout id="normal" w="200" h="100">
  <Wasabi:Text id="wt" x="0" y="0" w="50" h="12" text="hello"/>
  <Wasabi:Button id="wbtn" x="0" y="14" w="50" h="12" text="go"/>
  <Wasabi:CheckBox id="wcb" x="0" y="28" text="Check"/>
  <Wasabi:RadioGroup id="wrg" x="0" y="42" w="50" h="12"/>
  <Wasabi:HSlider id="whs" x="0" y="56" w="50" h="12"/>
  <Wasabi:VSlider id="wvs" x="60" y="56" w="12" h="40"/>
  <Wasabi:DropDownList id="wdd" x="60" y="0" w="50" h="12"/>
</layout></container>""");
    final root = skin.container("main")!.layout("normal")!.root;
    final byId = {for (final c in root.children) c.id: c};
    expect(byId["wt"]!.tag, "text");
    expect(byId["wt"]!["valign"], "top");
    expect(byId["wbtn"]!.tag, "wasabibutton");
    expect(byId["wcb"]!.tag, "checkbox");
    expect(byId["wcb"]!["w"], "${24 + "Check".length * 7}");
    expect(byId["wcb"]!["h"], "14");
    expect(byId["wrg"]!.tag, "radiogroup");
    expect(byId["whs"]!.tag, "slider");
    expect(byId["whs"]!["orientation"], "horizontal");
    expect(byId["wvs"]!["orientation"], "vertical");
    expect(byId["wvs"]!["#builtin"], "1");
    expect(byId["wdd"]!.tag, "dropdownlist");
    expect(byId["wdd"]!.children.single.id, "dropdownlist.text");
  });

  testWidgets("a title box draws its own frame, or the skin's pieces", (
    tester,
  ) async {
    const common = """
<groupdef id="inside"><text id="in" x="0" y="0" w="20" h="10" text="x"/></groupdef>
<container id="main"><layout id="normal" w="200" h="100">
  <Wasabi:TitleBox id="tb" x="0" y="0" w="100" h="50" title="Options" content="inside"/>
  <Wasabi:TitleBox id="untitled" x="0" y="60" w="100" h="30"/>
</layout></container>""";
    final plain = await loadSyntheticSkin(tester, common);
    var root = plain.container("main")!.layout("normal")!.root;
    final plainBox = root.children.firstWhere((c) => c.id == "tb");
    expect(plainBox.children.map((c) => c.tag), contains("boxframe"));
    expect(
      plainBox.children.firstWhere((c) => c.tag == "text")["default"],
      "Options",
    );
    expect(plainBox.children.any((c) => c.tag == "group"), isTrue);
    final untitled = root.children.firstWhere((c) => c.id == "untitled");
    expect(untitled.children.any((c) => c.tag == "text"), isFalse);

    final pieces = {
      for (final name in [
        "top",
        "top.left",
        "top.right",
        "bottom",
        "bottom.left",
        "bottom.right",
        "left",
        "right",
      ])
        "wasabi.groupbox.$name",
    };
    final themed = await loadSyntheticSkin(
      tester,
      """
<elements>
${pieces.map((id) => '<bitmap id="$id" file="p.png"/>').join()}
</elements>
$common""",
      images: {"p.png": (3, 3)},
    );
    root = themed.container("main")!.layout("normal")!.root;
    final themedBox = root.children.firstWhere((c) => c.id == "tb");
    expect(
      themedBox.children.map((c) => c.id),
      containsAll(["groupbox.top", "groupbox.left", "groupbox.bottom.right"]),
    );
    expect(themedBox.children.any((c) => c.tag == "boxframe"), isFalse);
  });

  testWidgets("frames, inherited groups and standard frame scripts", (
    tester,
  ) async {
    final skin = await loadSyntheticSkin(tester, """
<groupdef id="base" background="none"><text id="from_base" x="0" y="0" w="10" h="10" text="b"/></groupdef>
<groupdef id="child" inherit_group="base"><text id="own" x="0" y="12" w="10" h="10" text="c"/></groupdef>
<groupdef id="wasabi.standardframe.static" inherit_content="scripts"><text id="t" x="0" y="0" w="5" h="5" text="s"/></groupdef>
<groupdef id="left"><text id="l" x="0" y="0" w="10" h="10" text="l"/></groupdef>
<groupdef id="right"><text id="r" x="0" y="0" w="10" h="10" text="r"/></groupdef>
<container id="main"><layout id="normal" w="200" h="100">
  <group id="child" instanceid="use_child" x="0" y="0" w="50" h="30"/>
  <group id="wasabi.standardframe.static" instanceid="use_static" x="0" y="30" w="50" h="30" fitparent="1"/>
  <Wasabi:Frame id="fv" x="0" y="0" w="200" h="100" left="left" right="right" width="60"/>
  <Wasabi:Frame id="fh" x="0" y="0" w="200" h="100" top="left" bottom="right" orientation="h" from="b" height="30" resizable="0" vbitmap="empty" minheight="10" maxheight="50"/>
</layout></container>""");
    final root = skin.container("main")!.layout("normal")!.root;
    final byId = {for (final c in root.children) c.id: c};
    final child = byId["use_child"]!;
    expect(child.children.map((c) => c.id), containsAll(["from_base", "own"]));
    final static = byId["use_static"]!;
    expect(
      static.children.any((c) => c.tag == "script" && c["param"] != null),
      isTrue,
    );
    final vertical = byId["fv"]!;
    expect(vertical["#frame"], "1");
    expect(vertical["#frame.stacked"], "0");
    expect(vertical.children.map((c) => c["#frame.role"]), [
      "sized",
      "rest",
      "divider",
    ]);
    final horizontal = byId["fh"]!;
    expect(horizontal["#frame.stacked"], "1");
    expect(horizontal["#frame.fromend"], "1");
    expect(horizontal["#frame.min"], "10");
    expect(horizontal["#frame.max"], "50");
    expect(
      horizontal.children.firstWhere((c) => c.tag == "framedivider")["#fixed"],
      "1",
    );
  });

  test("loading a folder with no skin.xml fails", () async {
    final dir = Directory.systemTemp.createTempSync("no_skin");
    addTearDown(() => dir.deleteSync(recursive: true));
    await expectLater(
      WasabiSkinData.load(dir),
      throwsA(isA<FileSystemException>()),
    );
  });
}
