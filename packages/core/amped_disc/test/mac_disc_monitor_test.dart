import "dart:io";

import "package:amped_disc/amped_disc.dart";
import "package:flutter_test/flutter_test.dart";
import "package:path/path.dart" as p;

String _plist({bool dataTrack = false}) =>
    '''
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Sessions</key>
  <array>
    <dict>
      <key>First Track</key><integer>1</integer>
      <key>Last Track</key><integer>2</integer>
      <key>Leadout Block</key><integer>30150</integer>
      <key>Session Number</key><integer>1</integer>
      <key>Track Array</key>
      <array>
        <dict>
          <key>Data</key><false/>
          <key>Point</key><integer>1</integer>
          <key>Start Block</key><integer>150</integer>
        </dict>
        <dict>
          <key>Data</key><false/>
          <key>Point</key><integer>2</integer>
          <key>Start Block</key><integer>15150</integer>
        </dict>
        ${dataTrack ? """
        <dict>
          <key>Data</key><true/>
          <key>Point</key><integer>3</integer>
          <key>Start Block</key><integer>30150</integer>
        </dict>""" : ""}
      </array>
    </dict>
  </array>
</dict>
</plist>
''';

void main() {
  late Directory volumes;

  setUp(() => volumes = Directory.systemTemp.createTempSync("volumes"));
  tearDown(() => volumes.deleteSync(recursive: true));

  test("the table of contents counts from the start of the audio", () {
    final toc = MacDiscMonitor.parseToc(_plist(dataTrack: true))!;
    expect([for (final t in toc.tracks) t.number], [1, 2]);
    expect(toc.tracks[0].startFrame, 0);
    expect(toc.tracks[1].startFrame, 15000);
    expect(toc.leadOutFrame, 30000);
    expect(toc.framesOf(2), 15000);
  });

  test("a file that is no table of contents is no disc", () {
    expect(MacDiscMonitor.parseToc("not xml"), isNull);
    expect(MacDiscMonitor.parseToc("<plist><dict/></plist>"), isNull);
  });

  test("a volume with a table of contents is an audio disc", () async {
    final cd = Directory(p.join(volumes.path, "Kind of Blue"))..createSync();
    File(p.join(cd.path, MacDiscMonitor.tocFile)).writeAsStringSync(_plist());
    Directory(p.join(volumes.path, "Macintosh HD")).createSync();
    final monitor = MacDiscMonitor(volumes: volumes.path);
    addTearDown(monitor.dispose);
    var changes = 0;
    monitor.addListener(() => changes++);

    await monitor.refresh();

    expect(monitor.value, hasLength(1));
    expect(monitor.value.single.volumeName, "Kind of Blue");
    expect(monitor.value.single.audio!.tracks, hasLength(2));
    expect(changes, 1);
    await monitor.refresh();
    expect(changes, 1, reason: "nothing changed");

    cd.deleteSync(recursive: true);
    await monitor.refresh();
    expect(monitor.value, isEmpty);
    expect(changes, 2);
  });

  test("no volumes folder is no discs", () async {
    final monitor = MacDiscMonitor(volumes: p.join(volumes.path, "none"));
    addTearDown(monitor.dispose);
    await monitor.refresh();
    expect(monitor.value, isEmpty);
  });
}
