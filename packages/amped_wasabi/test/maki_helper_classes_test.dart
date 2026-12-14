import "package:flutter_test/flutter_test.dart";

import "synthetic_skin.dart";

void main() {
  testWidgets("ColorMgr, GammaSet, GammaGroup and Color objects", (
    tester,
  ) async {
    final run = await runMaki(
      tester,
      images: {"b.png": (4, 4)},
      skinBody: """
<elements><bitmap id="b" file="b.png"/></elements>
<color id="my.red" value="200,10,20"/>
<gammaset id="Warm"><gammagroup id="General" value="100,-200,300" gray="1" boost="1"/><gammagroup id="Extra" value="5,6,7"/></gammaset>
<gammaset id="Cool"><gammagroup id="General" value="0,0,0"/></gammaset>
""",
      onLoaded: r"""
  ColorMgr cm = new ColorMgr;
  note("n:" + integertostring(cm.getNumGammaSets()) + " colors:" + integertostring(cm.getNumColors()));
  GammaSet warm = cm.getGammaSet("Warm");
  note("warm:" + warm.getId() + " groups:" + integertostring(warm.getNumGammaGroups()));
  GammaGroup gen = warm.getGeneralGroup();
  note("gen:" + gen.getId() + " " + integertostring(gen.getRed()) + "," + integertostring(gen.getGreen()) + "," + integertostring(gen.getBlue()) + " gray:" + integertostring(gen.getGray()) + " boost:" + integertostring(gen.getBoost()));
  gen.setRed(11); gen.setGreen(22); gen.setBlue(33); gen.setGray(2); gen.setBoost(0);
  note("gen:" + integertostring(gen.getRed()) + "," + integertostring(gen.getGreen()) + "," + integertostring(gen.getBlue()) + " gray:" + integertostring(gen.getGray()) + " boost:" + integertostring(gen.getBoost()));
  GammaGroup extra = warm.enumGammaGroup(0);
  note("extra:" + extra.getId() + " " + integertostring(extra.getRed()));
  extra.setRed(77);
  note("extra:" + integertostring(warm.getGammaGroup("Extra").getRed()) + " general:" + warm.getGammaGroup("general").getId());
  note("missing:" + integertostring(isobjectvalid(warm.getGammaGroup("nothing"))));
  note("enum:" + enumgammaset(cm, 0));
  note("miss:" + integertostring(isobjectvalid(cm.getGammaSet("Nope"))) + integertostring(isobjectvalid(cm.enumGammaSet(99))));
  note("cur:" + cm.getCurrentGammaSet().getId());
  GammaSet mine = cm.newGammaSet("Mine");
  note("mine:" + mine.getId() + " n:" + integertostring(cm.getNumGammaSets()));
  mine.update();
  mine.remove();
  Color c = cm.getColor("my.red");
  note("color:" + integertostring(c.getRed()) + "," + integertostring(c.getGreen()) + "," + integertostring(c.getBlue()) + "," + integertostring(c.getAlpha()));
  note("nocolor:" + integertostring(isobjectvalid(cm.getColor("none.such"))) + integertostring(isobjectvalid(cm.enumColor(0))));
""",
      declarations: r"""
Function String enumgammaset(ColorMgr cm, Int i);
String enumgammaset(ColorMgr cm, Int i) { return cm.enumGammaSet(i).getId(); }
""",
    );
    final log = run.log;
    expect(log, contains("n:3 colors:0;"));
    expect(log, contains("warm:Warm groups:1;"));
    expect(log, contains("gen:General 100,-200,300 gray:1 boost:1;"));
    expect(log, contains("gen:11,22,33 gray:2 boost:0;"));
    expect(log, contains("extra:Extra 5;"));
    expect(log, contains("extra:77 general:General;"));
    expect(log, contains("missing:0;"));
    expect(log, contains("enum:Warm;"));
    expect(log, contains("miss:00;"));
    expect(log, contains("mine:Mine n:4;"));
    // The color as the current theme shows it: Warm, gray mode 2.
    expect(log, contains("color:76,76,76,255;"));
    expect(log, contains("nocolor:00;"));
  });

  testWidgets("BitList, File, XmlDoc and list objects", (tester) async {
    final run = await runMaki(
      tester,
      files: {
        "data.xml":
            '<root><cfg name="a" value="1"/><cfg name="b" value="2"/><other x="3"/></root>',
      },
      declarations: r"""
Global XmlDoc doc;
Global String seen;
doc.parser_onCallback(String xmlpath, String xmltag, List paramname, List paramvalue) {
  seen = seen + xmltag + "=" + paramvalue.enumItem(0) + "/";
}
doc.parser_onCloseCallback(String xmlpath, String xmltag) { seen = seen + "x"; }
""",
      onLoaded: r"""
  BitList bits = new BitList;
  bits.setSize(4);
  bits.setItem(2, 1);
  bits.setItem(9, 1);
  note("bits:" + integertostring(bits.getSize()) + integertostring(bits.getItem(2)) + integertostring(bits.getItem(0)) + integertostring(bits.getItem(99)));
  bits.setSize(2);
  note("small:" + integertostring(bits.getSize()));

  File f = new File;
  note("noload:" + integertostring(f.exists()) + integertostring(f.getSize()));
  f.load("data.xml");
  note("file:" + integertostring(f.exists()) + integertostring(f.getSize() > 10));

  doc = new XmlDoc;
  doc.load("data.xml");
  doc.parser_addCallback("root/cfg");
  doc.parser_start();
  note("seen:" + seen);
  doc.parser_destroy();
  seen = "";
  doc.parser_start();
  note("after:" + seen);

  XmlDoc missing = new XmlDoc;
  missing.load("nothere.xml");
  missing.parser_start();

  List l = new List;
  l.addItem("a"); l.addItem("b"); l.addItem("c");
  note("list:" + integertostring(l.getNumItems()) + l.enumItem(1) + integertostring(l.findItem("c")));
  l.removeItem(0);
  note("after:" + l.enumItem(0));
  l.removeAll();
  note("empty:" + integertostring(l.getNumItems()));
""",
    );
    final log = run.log;
    expect(log, contains("bits:10100;"));
    expect(log, contains("small:2;"));
    expect(log, contains("noload:00;"));
    expect(log, contains("file:11;"));
    expect(log, contains("seen:cfg=a/xcfg=b/x;"));
    expect(log, contains("after:;"));
    expect(log, contains("list:3b2;"));
    expect(log, contains("after:b;"));
    expect(log, contains("empty:0;"));
  });

  testWidgets("container calls toggle and report on dynamic containers", (
    tester,
  ) async {
    final run = await runMaki(
      tester,
      onLoaded: r"""
  Container c = getContainer("main");
  c.toggle();
  note("dyn:" + integertostring(c.isDynamic()) + " name:" + c.getName());
  c.show(); c.hide();
  note("layouts:" + integertostring(c.getNumLayouts()) + c.enumLayout(0).getId() + integertostring(isobjectvalid(c.enumLayout(9))));
  note("cur:" + c.getCurLayout().getId());
  c.switchToLayout("normal");
""",
    );
    expect(run.log, contains("dyn:0 name:"));
    expect(run.log, contains("layouts:1normal0;"));
    expect(run.log, contains("cur:normal;"));
    expect(run.host.actions.map((a) => a.action), contains("SWITCH"));
  });
}
