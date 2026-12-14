import "dart:ui";

import "package:flutter_test/flutter_test.dart";

import "synthetic_skin.dart";
import "wasabi_view_test.dart" show FakeHost;

void main() {
  testWidgets("string, number and math calls", (tester) async {
    final run = await runMaki(
      tester,
      onLoaded: r'''
  note("len:" + integertostring(strlen("hello")));
  note("up:" + strupper("abc") + strlower("DEF"));
  note("left:" + strleft("hello", 2) + "|" + strleft("hi", 9));
  note("right:" + strright("hello", 3) + "|" + strright("hi", 9));
  note("mid:" + strmid("hello", 1, 3) + "|" + strmid("hello", 2, -1));
  note("search:" + integertostring(strsearch("hello", "ll")));
  note("token:" + gettoken("a,b,c", ",", 1) + "|" + gettoken("a,b", ",", 7));
  note("s2i:" + integertostring(stringtointeger(" 42abc")) + "," + integertostring(stringtointeger("x")));
  note("s2f:" + floattostring(stringtofloat("2.5"), 2) + "," + floattostring(stringtofloat("zz"), 1));
  note("time:" + integertotime(125000) + "," + integertotime(3725000) + "," + integertolongtime(65000));
  note("ext:" + getextension("a/b.mp3") + "|" + getextension(".hidden") + "|" + getextension("noext"));
  note("path:" + removepath("a/b/c.txt") + "|" + getpath("a/b/c.txt") + "|" + getpath("c.txt"));
  note("chr:" + chr(65));
  note("url:" + urlencode("a b&c") + "|" + urldecode("a%20b") + "|" + urldecode("%zz"));
  note("frac:" + floattostring(frac(3.25), 2));
  note("int:" + integertostring(integer(7.9)));
  note("tan:" + floattostring(tan(0.0), 1) + " asin:" + floattostring(asin(1.0), 2) + " acos:" + floattostring(acos(1.0), 1));
  note("atan:" + floattostring(atan(1.0), 2) + " atan2:" + floattostring(atan2(1.0, 1.0), 2));
  note("pow:" + floattostring(pow(2.0, 10.0), 0) + " sqr:" + floattostring(sqr(3.0), 0) + " sqrt:" + floattostring(sqrt(16.0), 0));
  note("log:" + floattostring(log10(1000.0), 1) + " ln:" + floattostring(ln(1.0), 1));
  note("sin:" + floattostring(sin(0.0), 1) + " cos:" + floattostring(cos(0.0), 1));
  note("rand:" + integertostring(random(1)) + integertostring(random(0)));
  note("tod:" + integertostring(gettimeofday() >= 0));
  note("date:" + integertostring(getdate() > 0));
''',
    );
    final log = run.log;
    expect(log, contains("len:5;"));
    expect(log, contains("up:ABCdef;"));
    expect(log, contains("left:he|hi;"));
    expect(log, contains("right:llo|hi;"));
    expect(log, contains("mid:ell|llo;"));
    expect(log, contains("search:2;"));
    expect(log, contains("token:b|;"));
    expect(log, contains("s2i:42,0;"));
    expect(log, contains("s2f:2.50,0.0;"));
    expect(log, contains("time:2:05,1:02:05,0:01:05;"));
    expect(log, contains("ext:mp3||;"));
    expect(log, contains("path:c.txt|a/b|;"));
    expect(log, contains("chr:A;"));
    expect(log, contains("url:a%20b%26c|a b|%zz;"));
    expect(log, contains("frac:0.25;"));
    expect(log, contains("int:7;"));
    expect(log, contains("tan:0.0 asin:1.57 acos:0.0;"));
    expect(log, contains("atan:0.79 atan2:0.79;"));
    expect(log, contains("pow:1024 sqr:9 sqrt:4;"));
    expect(log, contains("log:3.0 ln:0.0;"));
    expect(log, contains("sin:0.0 cos:1.0;"));
    expect(log, contains("rand:00;"));
    expect(log, contains("tod:1;"));
    expect(log, contains("date:1;"));
  });

  testWidgets("date calls format an epoch time", (tester) async {
    // 2021-03-04 05:06:07 in the machine's time zone.
    final epoch =
        DateTime(2021, 3, 4, 5, 6, 7).millisecondsSinceEpoch ~/ 1000;
    final run = await runMaki(
      tester,
      onLoaded:
          '''
  Int t = $epoch;
  note("y:" + integertostring(getdateyear(t)) + " m:" + integertostring(getdatemonth(t)) + " d:" + integertostring(getdateday(t)));
  note("dow:" + integertostring(getdatedow(t)) + " doy:" + integertostring(getdatedoy(t)));
  note("h:" + integertostring(getdatehour(t)) + " mi:" + integertostring(getdatemin(t)) + " s:" + integertostring(getdatesec(t)) + " dst:" + integertostring(getdatedst(t)));
  note("fd:" + formatdate(t) + "|" + formatlongdate(t));
  note("t:" + datetotime(t) + "|" + datetolongtime(t));
''',
    );
    final log = run.log;
    expect(log, contains("y:121 m:2 d:4;"));
    expect(log, contains("dow:4 doy:62;"));
    expect(log, contains("h:5 mi:6 s:7 dst:0;"));
    expect(log, contains("fd:3/4/2021|March 4, 2021;"));
    expect(log, contains("t:5:06|5:06:07;"));
  });

  testWidgets("settings calls read and write the host's private store", (
    tester,
  ) async {
    final host = FakeHost()..private["Maki Run/sec/key"] = "12";
    final run = await runMaki(
      tester,
      host: host,
      onLoaded: r'''
  note("pi:" + integertostring(getprivateint("sec", "key", 3)) + integertostring(getprivateint("sec", "nokey", 3)));
  setprivateint("sec", "n", 9);
  setprivatestring("sec", "s", "text");
  note("ps:" + getprivatestring("sec", "s", "d") + getprivatestring("sec", "zz", "d"));
  setpublicint("pubi", 4);
  setpublicstring("pubs", "yes");
  note("pub:" + integertostring(getpublicint("pubi", 0)) + integertostring(getpublicint("none", 8)) + getpublicstring("pubs", "n") + getpublicstring("none", "n"));
  messagebox("body", "title", 0, "");
  debugstring("dbg", 0);
  note("tr:" + translate("hello"));
  note("ver:" + getskinname());
''',
    );
    expect(run.log, contains("pi:123;"));
    expect(run.log, contains("ps:textd;"));
    expect(run.log, contains("pub:48yesn;"));
    expect(run.log, contains("tr:hello;"));
    expect(run.log, contains("ver:Maki Run;"));
    expect(host.private["Maki Run/sec/n"], "9");
    expect(host.private["Maki Run/sec/s"], "text");
    expect(host.private["public/pubi"], "4");
    expect(host.private["public/pubs"], "yes");
  });

  testWidgets("playback calls run the host's actions and read its state", (
    tester,
  ) async {
    final host = FakeHost()
      ..cursorPosition = const Offset(40, 70)
      ..viewport = const Rect.fromLTWH(10, 20, 800, 600)
      ..currentTrackRating = 2;
    final run = await runMaki(
      tester,
      host: host,
      files: {"data.bin": "12345"},
      onLoaded: r'''
  play(); stop(); pause(); next(); previous(); eject();
  seekto(4000);
  note("pos:" + integertostring(getposition()) + " len:" + integertostring(getplayitemlength()));
  note("title:" + getplayitemdisplaytitle());
  seteq(1);
  note("eq:" + integertostring(geteq()));
  seteqband(3, 50);
  note("band:" + integertostring(geteqband(3)));
  seteqpreamp(0 - 20);
  note("pre:" + integertostring(geteqpreamp()));
  note("valid:" + integertostring(isobjectvalid(lay)) + integertostring(isobjectvalid(enumcontainer(9))));
  note("nc:" + integertostring(getnumcontainers()) + " c0:" + enumcontainer(0).getId() + " c9:" + integertostring(isobjectvalid(enumcontainer(9))));
  note("mouse:" + integertostring(getmouseposx()) + "," + integertostring(getmouseposy()));
  note("rate:" + integertostring(getcurrenttrackrating()));
  setcurrenttrackrating(5);
  note("size:" + integertostring(getfilesize("data.bin")) + "," + integertostring(getfilesize("missing.bin")));
  playfile("/tmp/a.mp3");
  enqueuefile("/tmp/b.mp3");
  setclipboardtext("copied");
  minimizeapplication();
  note("app:" + integertostring(getcurappleft()) + "," + integertostring(getcurapptop()) + "," + integertostring(getcurappwidth()) + "," + integertostring(getcurappheight()));
''',
    );
    expect(host.actions.map((a) => a.action), [
      "PLAY",
      "STOP",
      "PAUSE",
      "NEXT",
      "PREV",
      "EJECT",
      "EQ_TOGGLE",
      "MINIMIZE",
    ]);
    final log = run.log;
    expect(log, contains("pos:61000 len:200000;"));
    expect(log, contains("title:Test Artist - Test Song;"));
    expect(log, contains("eq:0;"));
    expect(log, contains("band:50;"));
    expect(log, contains("pre:-20;"));
    expect(log, contains("valid:10;"));
    expect(log, contains("nc:1 c0:main c9:0;"));
    expect(log, contains("mouse:30,50;"));
    expect(log, contains("rate:2;"));
    expect(log, contains("size:5,0;"));
    expect(log, contains("app:10,20,300,150;"));
    expect(host.currentTrackRating, 5);
  });
}
