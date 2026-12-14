import "package:flutter_test/flutter_test.dart";

import "synthetic_skin.dart";

void main() {
  testWidgets("an animated layer plays, pauses and replays from a script", (
    tester,
  ) async {
    final run = await runMaki(
      tester,
      images: {"strip.png": (40, 10)},
      skinBody: '<elements><bitmap id="strip" file="strip.png"/></elements>',
      declarations: r'''
Global AnimatedLayer an;
Global Int frames;
an.onFrame(int f) { frames = frames + 1; }
an.onPlay() { note("playing"); }
an.onStop() { note("stopped"); }
an.onPause() { note("paused"); }
''',
      layoutBody:
          '<animatedlayer id="an" image="strip" x="0" y="20" w="10" h="10" speed="50"/>',
      onLoaded: r'''
  an = lay.findObject("an");
  note("len:" + integertostring(an.getLength()) + " cur:" + integertostring(an.getCurFrame()));
  note("range:" + integertostring(an.getStartFrame()) + "-" + integertostring(an.getEndFrame()));
  note("replay:" + integertostring(an.getAutoReplay()));
  an.setSpeed(70);
  an.setStartFrame(1);
  an.setEndFrame(2);
  an.setAutoReplay(0);
  note("range:" + integertostring(an.getStartFrame()) + "-" + integertostring(an.getEndFrame()));
  an.gotoFrame(3);
  note("cur:" + integertostring(an.getCurFrame()));
  note("state:" + integertostring(an.isStopped()) + integertostring(an.isPlaying()) + integertostring(an.isPaused()));
  an.play();
  note("state:" + integertostring(an.isStopped()) + integertostring(an.isPlaying()) + integertostring(an.isPaused()));
  an.setSpeed(30);
  an.pause();
  note("state:" + integertostring(an.isStopped()) + integertostring(an.isPlaying()) + integertostring(an.isPaused()));
  an.pause();
  note("state:" + integertostring(an.isStopped()) + integertostring(an.isPlaying()) + integertostring(an.isPaused()));
''',
    );
    final text = run.log;
    expect(text, contains("len:4 cur:0;"));
    expect(text, contains("range:0-3;"));
    expect(text, contains("replay:1;"));
    expect(text, contains("range:1-2;"));
    expect(text, contains("cur:3;"));
    expect(
      text,
      contains("state:100;playing;state:010;paused;state:001;state:010;"),
    );

    // Stepping walks the frames, then stops at the end without a replay.
    final node = run.layout.root.children.firstWhere((c) => c.id == "an");
    final animation = run.runtime.animationOf(node)!;
    expect(animation.isPlaying, isTrue);
    expect(animation.frame, 1);
    animation.step();
    expect(animation.frame, 2);
    animation.step();
    expect(animation.isPlaying, isFalse);
    expect(
      run.runtime.find(run.layout.root, "log")!["#text"],
      contains("stopped;"),
    );
  });

  testWidgets("a looping animation starts over and one that counts down", (
    tester,
  ) async {
    final run = await runMaki(
      tester,
      images: {"strip.png": (40, 10)},
      skinBody: '<elements><bitmap id="strip" file="strip.png"/></elements>',
      layoutBody:
          '<animatedlayer id="an" image="strip" x="0" y="20" w="10" h="10" autoplay="1"/>'
          ' <animatedlayer id="plain" image="strip" x="0" y="40" w="10" h="10"/>',
      onLoaded: "",
    );
    final node = run.layout.root.children.firstWhere((c) => c.id == "an");
    final animation = run.runtime.animationOf(node)!;
    expect(animation.isPlaying, isTrue);
    expect(animation.startFrame, 0);
    expect(animation.endFrame, 3);
    for (var i = 0; i < 3; i++) {
      animation.step();
    }
    expect(animation.frame, 3);
    animation.step();
    expect(animation.frame, 0);
    animation.stop();
    animation.dispose();
    final plain = run.layout.root.children.firstWhere((c) => c.id == "plain");
    expect(run.runtime.animationOf(plain)!.isPlaying, isFalse);
  });

  testWidgets("a layer effect asks the script where each point comes from", (
    tester,
  ) async {
    final run = await runMaki(
      tester,
      images: {"strip.png": (40, 10)},
      skinBody: '<elements><bitmap id="strip" file="strip.png"/></elements>',
      declarations: r'''
Global Layer fxl;
Global Int calls;
fxl.fx_onInit() { note("init"); }
fxl.fx_onGetPixelR(Double r, Double d, Double x, Double y) { calls = calls + 1; return r + 1.0; }
fxl.fx_onGetPixelD(Double r, Double d, Double x, Double y) { return d * 0.5; }
fxl.fx_onGetPixelX(Double r, Double d, Double x, Double y) { return x * 0.5; }
fxl.fx_onGetPixelA(Double r, Double d, Double x, Double y) { return 0.5; }
''',
      layoutBody: '<layer id="fxl" image="strip" x="0" y="20" w="40" h="10"/>',
      onLoaded: r'''
  fxl = lay.findObject("fxl");
  fxl.fx_setGridSize(4, 2);
  fxl.fx_setEnabled(1);
  note("en:" + integertostring(fxl.fx_getEnabled()));
  fxl.fx_setWrap(1);
  fxl.fx_setBilinear(0);
  fxl.fx_setRealtime(1);
  fxl.fx_setSpeed(20);
  fxl.fx_setAlphaMode(1);
  fxl.fx_setBgFx(1);
  fxl.fx_setClear(0);
  fxl.fx_setLocalized(0);
  note("flags:" + integertostring(fxl.fx_getWrap()) + integertostring(fxl.fx_getBilinear()) + integertostring(fxl.fx_getRealtime()) + integertostring(fxl.fx_getAlphaMode()) + integertostring(fxl.fx_getBgFx()) + integertostring(fxl.fx_getClear()) + integertostring(fxl.fx_getLocalized()) + " speed:" + integertostring(fxl.fx_getSpeed()));
  fxl.fx_setRect(1);
  note("rect:" + integertostring(fxl.fx_getRect()));
  fxl.fx_update();
  fxl.fx_restart();
  fxl.fx_setEnabled(0);
  note("off:" + integertostring(fxl.fx_getEnabled()));
''',
    );
    expect(run.log, contains("init;"));
    expect(run.log, contains("en:1;"));
    expect(run.log, contains("flags:1011100 speed:20;"));
    expect(run.log, contains("rect:1;"));
    expect(run.log, contains("off:0;"));
    expect(tester.takeException(), isNull);
  });
}
