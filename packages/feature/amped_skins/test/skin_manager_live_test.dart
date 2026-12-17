import "dart:io";
import "dart:typed_data";

import "package:amped_skins/amped_skins.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:archive/archive.dart";
import "package:flutter_test/flutter_test.dart";

import "support/skins_host.dart";

Uint8List _zip(Map<String, List<int>> files) {
  final archive = Archive();
  for (final MapEntry(:key, :value) in files.entries) {
    archive.addFile(ArchiveFile.bytes(key, value));
  }
  return ZipEncoder().encodeBytes(archive);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late TestSkinsHost host;

  setUp(() async {
    temp = Directory.systemTemp.createTempSync("amped_skin_live");
    host = await TestSkinsHost.create(temp);
  });
  tearDown(() {
    host.skins.dispose();
    temp.deleteSync(recursive: true);
  });

  test("saved color themes go onto the modern skin that is on", () async {
    final themes = host.skins.current.wasabi!.colorThemes;
    final first = themes.names.first;
    final mine = WasabiGammaSet("Mine", custom: true);
    await host.skins.saveColorThemes(
      "Amped Modern",
      theme: first,
      customs: [mine],
    );
    expect(themes.names, contains("Mine"));
    expect(themes.current?.name, first);

    // Saving without it takes the user's theme off again.
    await host.skins.saveColorThemes(
      "Amped Modern",
      theme: first,
      customs: const [],
    );
    expect(themes.names, isNot(contains("Mine")));

    // What is kept is what the next start reads.
    final saved = await host.skins.colorThemes.savedTheme("Amped Modern");
    expect(saved, first);
  });

  test("saved themes of another skin leave the live one alone", () async {
    final themes = host.skins.current.wasabi!.colorThemes;
    final before = [...themes.names];
    await host.skins.saveColorThemes(
      "Some Other Skin",
      theme: null,
      customs: [WasabiGammaSet("Elsewhere", custom: true)],
    );
    expect(themes.names, before);
    expect(
      (await host.skins.colorThemes.savedCustomThemes(
        "Some Other Skin",
      )).map((s) => s.name),
      ["Elsewhere"],
    );
  });

  test("removing the skin that is on goes back to the first skin", () async {
    final bmp = Uint8List(58);
    ByteData.sublistView(bmp)
      ..setUint8(0, 0x42)
      ..setUint8(1, 0x4D)
      ..setUint32(2, 58, Endian.little)
      ..setUint32(10, 54, Endian.little)
      ..setUint32(14, 40, Endian.little)
      ..setInt32(18, 1, Endian.little)
      ..setInt32(22, 1, Endian.little)
      ..setUint16(26, 1, Endian.little)
      ..setUint16(28, 24, Endian.little);
    final mine = await host.skins.importArchive(
      _zip({"Skin/Main.bmp": bmp}),
      fileName: "Gone.wsz",
    );
    expect(host.skins.active.name, mine.name);

    await host.skins.remove(mine);
    expect(host.skins.skins.map((s) => s.name), isNot(contains(mine.name)));
    expect(host.skins.active.name, isNot(mine.name));

    // A skin that ships with the app is not removed.
    final bundled = host.skins.skins.firstWhere((s) => s.isBundled);
    await host.skins.remove(bundled);
    expect(host.skins.skins, contains(bundled));
  });

  test("a modern skin named like a built-in one gets another name", () async {
    // The shipped one is installed again as a copy under a free name.
    final bytes = File(
      "../../core/amped_wasabi/assets/skins/Amped-Modern.wal",
    ).readAsBytesSync();
    final copy = await host.skins.importArchive(
      bytes,
      fileName: "Amped-Modern.wal",
    );
    expect(copy.name, isNot("Amped Modern"));
    expect(copy.modern, isTrue);
    expect(copy.isBundled, isFalse);
  });

  test("a second start finds the skins already installed", () async {
    final again = await TestSkinsHost.create(temp);
    addTearDown(again.skins.dispose);
    expect(
      again.skins.skins.map((s) => s.name),
      containsAll(host.skins.skins.map((s) => s.name)),
    );
    expect(again.skins.active.name, "Amped Modern");
  });
}
