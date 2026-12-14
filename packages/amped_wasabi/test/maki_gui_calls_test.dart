import "package:flutter_test/flutter_test.dart";

import "synthetic_skin.dart";
import "wasabi_view_test.dart" show FakeHost;

void main() {
  testWidgets("GUI object members: edit, text, slider, check box, groups", (
    tester,
  ) async {
    final host = FakeHost();
    final run = await runMaki(
      tester,
      host: host,
      declarations: r'''
Global Edit ed;
Global Text tx;
Global Slider sl;
Global CheckBox cb;
Global Group grp;
Global GuiObject lyr;
Global Int moved;
sl.onSetPosition(int p) { moved = p; }
''',
      layoutBody: '''
    <edit id="ed" x="0" y="10" w="80" h="14" autoenter="0"/>
    <text id="tx" x="0" y="30" w="80" h="14" text="Hi" fontsize="12"/>
    <slider id="sl" x="0" y="50" w="80" h="14" low="0" high="100"/>
    <checkbox id="cb" x="0" y="70" w="80" h="14" text="Box"/>
    <group id="grp" x="0" y="90" w="80" h="20" myparam="found"><text id="inner" x="0" y="0" w="10" h="10"/></group>
    <layer id="lyr" x="90" y="10" w="10" h="10"/>
''',
      onLoaded: r'''
  ed = lay.findObject("ed");
  tx = lay.findObject("tx");
  sl = lay.findObject("sl");
  cb = lay.findObject("cb");
  grp = lay.findObject("grp");
  lyr = lay.findObject("lyr");

  note("ids:" + ed.getId() + "," + grp.getId() + "," + sl.getId());
  ed.selectAll();
  ed.setAutoEnter(1);
  ed.setIdleEnabled(0);
  note("edit:" + integertostring(ed.getAutoEnter()) + integertostring(ed.getIdleEnabled()));
  ed.setText("typed");
  ed.enter();

  note("id:" + tx.getId() + " param:" + grp.getXmlParam("myparam") + "|" + grp.getXmlParam("nothing"));
  note("text:" + tx.getText());
  tx.setAlternateText("alt");
  note("top:" + integertostring(tx.getTop()) + " auto:" + integertostring(tx.getAutoHeight()));

  tx.setEnabled(0);
  note("en:" + integertostring(tx.getEnabled()));
  tx.setEnabled(1);
  note("en:" + integertostring(tx.getEnabled()));

  sl.setPosition(500);
  note("slider:" + integertostring(sl.getPosition()));
  sl.setPosition(0 - 5);
  note("slider:" + integertostring(sl.getPosition()));

  cb.setActivated(1);
  note("cb:" + integertostring(cb.getActivated()));

  note("objs:" + integertostring(grp.getNumObjects()) + " first:" + grp.enumObject(0).getId() + " none:" + integertostring(isobjectvalid(grp.enumObject(5))));
  note("over:" + integertostring(lyr.isMouseOver(5, 5)) + integertostring(lyr.isMouseOverRect()));
  note("snap:" + integertostring(lyr.getSnapAdjustLeft()) + integertostring(lyr.getSnapAdjustTop()) + integertostring(lyr.getSnapAdjustRight()));
  lyr.bringToBack();
''',
    );
    expect(nodeById(run.layout.root, "ed")!["#selectall"], "1");
    expect(nodeById(run.layout.root, "ed")!["#text"], "typed");
    expect(run.log, contains("id:tx param:found|;"));
    expect(run.log, contains("text:Hi;"));
    expect(run.log, contains("top:30"));
    expect(run.log, contains("en:0;"));
    expect(run.log, contains("en:1;"));
    expect(run.log, contains("slider:100;"));
    expect(run.log, contains("slider:0;"));
    expect(run.log, contains("cb:1;"));
  });
}
