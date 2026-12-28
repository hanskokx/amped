import "dart:io";

import "package:amped_maki/amped_maki.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:amped_wasabi/src/wasabi_path.dart";
import "package:flutter_test/flutter_test.dart";

import "wasabi_view_test.dart" show FakeHost;

/// Runs [body] as the script of a skin in [dir], and gives its host and what
/// it noted.
Future<(FakeHost, String)> _run(
  WidgetTester tester,
  Directory dir,
  String body,
) async {
  final source = File("${dir.path}/c.m")
    ..writeAsStringSync("""
#include <lib/std.mi>
#include <lib/pldir.mi>
#include <lib/fileio.mi>
#include "../lib/ClassicProFile.mi"
Global Text log;
Global XmlDoc doc;
Function note(String what);
note(String what) { log.setText(log.getText() + what + ";"); }
System.onScriptLoaded() {
  log = getContainer("main").getLayout("normal").findObject("log");
$body
}
doc.parser_onCallback(String path, String tag, List names, List values) {
  note("read:" + values.enumItem(0));
}
""");
  File("${dir.path}/c.maki").writeAsBytesSync(compileMaki(source.path));
  File("${dir.path}/skin.xml").writeAsStringSync("""
<WasabiXML version="1.2">
<scripts><script file="c.maki"/></scripts>
<container id="main"><layout id="normal" w="80" h="20"><text id="log" x="0" y="0" w="80" h="10"/></layout></container>
</WasabiXML>""");
  final skin = (await tester.runAsync(() => WasabiSkinData.load(dir)))!;
  final host = FakeHost();
  final runtime = WasabiScriptRuntime(skin: skin, host: host, log: (_) {})
    ..start();
  addTearDown(runtime.dispose);
  final root = skin.container("main")!.layout("normal")!.root;
  return (host, runtime.find(root, "log")!["#text"] ?? "");
}

void main() {
  late Directory top, dir;
  setUp(() {
    top = Directory.systemTemp.createTempSync("untrusted");
    dir = Directory("${top.path}/skin")..createSync();
  });
  tearDown(() => top.deleteSync(recursive: true));

  testWidgets("a script opens documents, never anything that runs", (
    tester,
  ) async {
    const refused = [
      "a.terminal", "a.hta", "a.desktop", "a.AppImage", "a.scpt", "a.workflow",
      "a.inetloc", "a.fileloc", "a.webloc", "a.url", "a.py", "a.tool", "a.msc",
      "a.exe.", "noextension", "a.html", "a.svg", //
    ];
    for (final name in [...refused, "ok.txt", "ok.MP3"]) {
      File("${dir.path}/$name").writeAsStringSync("x");
    }
    Directory("${dir.path}/Evil.app").createSync();
    Directory("${dir.path}/music").createSync();
    final (host, _) = await _run(tester, dir, """
${[for (final n in refused) '  ClassicProFile.openFile("${dir.path}/$n", "");'].join("\n")}
  ClassicProFile.openFile("${dir.path}/Evil.app/", "");
  ClassicProFile.openFile("${dir.path}/music", "");
  ClassicProFile.openFile("file://${dir.path}/a.terminal#.txt", "");
  ClassicProFile.openFile("evil-scheme://run/a.txt", "");
  ClassicProFile.openFile("${dir.path}/ok.txt", "");
  ClassicProFile.openFile("${dir.path}/ok.MP3", "");
  ClassicProFile.openFile("https://example.com/", "");
  ClassicProFile.exploreFolder("${dir.path}/Evil.app");
  ClassicProFile.exploreFolder("${dir.path}/a.terminal");
  ClassicProFile.exploreFolder("${dir.path}/music");
""");
    // The web link is not opened: nobody asked for it.
    expect(host.filesOpened, ["${dir.path}/ok.txt", "${dir.path}/ok.MP3"]);
    expect(host.foldersOpened, ["${dir.path}/music"]);
    // A folder that macOS would start is shown where it is instead.
    expect(host.revealed, ["${dir.path}/Evil.app"]);
  });

  testWidgets("a script reads the skin's own files and no others", (
    tester,
  ) async {
    File("${top.path}/secret.xml").writeAsStringSync('<a v="secret"/>');
    File("${dir.path}/own.xml").writeAsStringSync('<a v="own"/>');
    String read(String path) =>
        """
  doc = new XmlDoc;
  doc.load("$path");
  doc.parser_addCallback("*");
  doc.parser_start();
  delete doc;
""";
    final (_, log) = await _run(
      tester,
      dir,
      [
        read("own.xml"),
        read("${top.path}/secret.xml"),
        read("../secret.xml"),
        read("@SKINPATH@../secret.xml"),
        """
  note("size:" + integerToString(getFileSize("${top.path}/secret.xml")));
""",
      ].join(),
    );
    expect(log, contains("read:own;"));
    expect(log, isNot(contains("secret")));
    // How large the playing file is, a skin may show.
    expect(log, contains("size:15;"));
  });

  test("a skin includes nothing from outside its folder", () async {
    File(
      "${top.path}/out.xml",
    ).writeAsStringSync('<color id="out.color" value="1,2,3"/>');
    Directory("${dir.path}/xml").createSync();
    File("${dir.path}/xml/in.xml").writeAsStringSync(
      r'<include file="..\more.xml"/>',
    );
    File(
      "${dir.path}/more.xml",
    ).writeAsStringSync('<color id="in.color" value="1,2,3"/>');
    File("${dir.path}/skin.xml").writeAsStringSync("""
<WasabiXML version="1.2">
<include file="xml/in.xml"/>
<include file="../out.xml"/>
<include file="../o*.xml"/>
<include file="${top.path}/out.xml"/>
<container id="main"><layout id="normal" w="10" h="10"/></container>
</WasabiXML>""");
    final skin = await WasabiSkinData.load(dir);
    expect(skin.sourceColor("in.color"), isNotNull);
    expect(skin.sourceColor("out.color"), isNull);
  });

  test("knows the paths Windows reaches for over the network", () {
    String? host(String path) => wasabiNetworkHost(path, windows: true);
    expect(host(r"\\Evil\share\a.png"), "evil");
    expect(host("//evil/share"), "evil");
    expect(host(r"\/evil\share"), "evil");
    expect(host("file://evil/share/a.mp3"), "evil");
    expect(host("file:////evil/share/a.mp3"), "evil");
    expect(host(r"C:\music\a.mp3"), isNull);
    expect(host("file:///C:/music/a.mp3"), isNull);
    expect(host("https://example.com/a.mp3"), isNull);
    expect(wasabiNetworkHost("//Users/x", windows: false), isNull);
  });
}
