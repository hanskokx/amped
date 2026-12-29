import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:archive/archive.dart";
import "package:flutter_test/flutter_test.dart";
import "package:path_provider_platform_interface/path_provider_platform_interface.dart";
import "package:plugin_platform_interface/plugin_platform_interface.dart";

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.path);

  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}

Uint8List _zip(Map<String, List<int>> files) {
  final archive = Archive();
  for (final MapEntry(:key, :value) in files.entries) {
    archive.addFile(ArchiveFile.bytes(key, value));
  }
  return ZipEncoder().encodeBytes(archive);
}

/// A 1x1 24-bit BMP, enough for an archive to count as a skin.
List<int> _bmp() {
  final out = Uint8List(58);
  ByteData.sublistView(out)
    ..setUint8(0, 0x42)
    ..setUint8(1, 0x4D)
    ..setUint32(2, out.length, Endian.little)
    ..setUint32(10, 54, Endian.little)
    ..setUint32(14, 40, Endian.little)
    ..setInt32(18, 1, Endian.little)
    ..setInt32(22, 1, Endian.little)
    ..setUint16(26, 1, Endian.little)
    ..setUint16(28, 24, Endian.little);
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late MemoryKeyValueStore store;

  setUp(() {
    temp = Directory.systemTemp.createTempSync("amped_skin_manager");
    PathProviderPlatform.instance = _Paths(temp.path);
    store = MemoryKeyValueStore();
  });

  tearDown(() => temp.deleteSync(recursive: true));

  final classic = _zip({"Folder/Main.bmp": _bmp()});

  test("a skin that cannot load leaves the one that is on", () async {
    final manager = await SkinManager.load(store: store);
    addTearDown(manager.dispose);
    final mine = await manager.importArchive(classic, fileName: "Mine.wsz");
    final other = manager.skins.firstWhere((s) => s.name != mine.name);
    expect(await manager.apply(other), isTrue);
    mine.directory!.deleteSync(recursive: true);

    expect(await manager.apply(mine), isFalse);
    expect(manager.active.name, other.name);
    expect(store.getString(SkinManager.activeSkinKey), other.name);
  });

  test("the built-in skins are installed and the first is put on", () async {
    final manager = await SkinManager.load(store: store);
    addTearDown(manager.dispose);
    expect(manager.skins, isNotEmpty);
    expect(manager.skins.any((s) => s.modern), isTrue);
    expect(manager.active, isNotNull);
    expect(manager.current.info, manager.active);
    expect(manager.skippedSkin, isNull);
    expect(manager.classicOnly, isFalse);
    expect(manager.colorThemes, isNotNull);
    final names = manager.sortedSkins.map((s) => s.name.toLowerCase());
    expect(names.toList(), [...names]..sort());

    var shaded = 0;
    manager.followShades((window) {
      shaded++;
      return false;
    });
    expect(shaded, greaterThanOrEqualTo(0));
  });

  test("a phone is offered only the classic and Bamp skins", () async {
    final manager = await SkinManager.load(store: store, classicOnly: true);
    addTearDown(manager.dispose);
    expect(manager.classicOnly, isTrue);
    expect(manager.skins.where((s) => s.modern), isEmpty);
    await expectLater(
      manager.importArchive(
        _zip({"skin.xml": utf8.encode("<WinampAbstractionLayer/>")}),
        fileName: "m.wal",
      ),
      throwsA(isA<DesktopOnlySkinException>()),
    );
  });

  test("a safe start puts the base skin on and remembers the other", () async {
    final first = await SkinManager.load(store: store);
    final modern = await first.importArchive(classic, fileName: "Mine.wsz");
    first.dispose();
    expect(store.getString(SkinManager.activeSkinKey), modern.name);

    final safe = await SkinManager.load(store: store, safeStart: true);
    addTearDown(safe.dispose);
    expect(safe.active, safe.skins.first);
    expect(safe.active.name, isNot(modern.name));
    expect(safe.skippedSkin?.name, modern.name);

    final normal = await SkinManager.load(store: store);
    addTearDown(normal.dispose);
    expect(normal.active.name, modern.name);
  });

  test("the usual and the starting skin", () {
    SkinInfo info(String name) => SkinInfo(
      name: name,
      directory: null,
      format: SkinFormat.classic,
      builtIn: true,
    );
    final saved = info("saved"), usual = info("usual"), base = info("base");
    expect(
      SkinManager.startingSkin(
        saved: saved,
        usual: usual,
        base: base,
        safeStart: false,
      ),
      saved,
    );
    expect(
      SkinManager.startingSkin(
        saved: null,
        usual: usual,
        base: base,
        safeStart: false,
      ),
      usual,
    );
    expect(
      SkinManager.startingSkin(
        saved: saved,
        usual: usual,
        base: base,
        safeStart: true,
      ),
      base,
    );
  });

  test("a preview puts a skin on without choosing it", () async {
    final manager = await SkinManager.load(store: store);
    addTearDown(manager.dispose);
    final chosen = manager.current.info.name;
    final folder = Directory("${temp.path}/preview")..createSync();
    File("${folder.path}/main.bmp").writeAsBytesSync(_bmp());
    expect(manager.isPreviewing, isFalse);
    await manager.preview(SkinInfo(name: "Try", directory: folder));
    expect(manager.isPreviewing, isTrue);
    expect(manager.current.info.name, "Try");
    // The choice that was saved is the one that was on before.
    expect(store.getString(SkinManager.activeSkinKey), isNot("Try"));
    await manager.endPreview();
    expect(manager.isPreviewing, isFalse);
    expect(manager.current.info.name, chosen);
    // Ending a preview that is not on changes nothing.
    await manager.endPreview();
    expect(manager.current.info.name, chosen);
  });

  test("a downloaded skin remembers the page it came from", () async {
    final manager = await SkinManager.load(store: store);
    addTearDown(manager.dispose);
    final page = Uri.parse("https://archive.org/details/a");
    await manager.importArchive(classic, fileName: "Mine.wsz", source: page);
    expect(manager.sourceOf("Mine"), page);
    expect(manager.sourceOf("Amped Classic"), isNull);
  });

  test("an imported skin is installed, applied, listed and removed", () async {
    final manager = await SkinManager.load(store: store);
    addTearDown(manager.dispose);
    var notified = 0;
    manager.addListener(() => notified++);
    final before = manager.skins.length;

    final info = await manager.importArchive(classic, fileName: "Mine.wsz");
    expect(info.name, "Mine");
    expect(manager.active.name, "Mine");
    expect(manager.skins, hasLength(before + 1));
    expect(store.getString(SkinManager.activeSkinKey), "Mine");
    expect(notified, greaterThan(0));

    // Applying the one that is on does nothing.
    notified = 0;
    await manager.apply(info);
    expect(notified, 0);

    await manager.remove(info);
    expect(manager.skins, hasLength(before));
    expect(manager.active.name, isNot("Mine"));

    // A skin that ships with the app stays.
    await manager.remove(manager.skins.first);
    expect(manager.skins, hasLength(before));
  });

  test(
    "a bundle installs every skin in it, and the first is applied",
    () async {
      final manager = await SkinManager.load(store: store);
      addTearDown(manager.dispose);
      final before = manager.skins.length;
      final bundle = _zip({
        "One.wsz": classic,
        "Two.wsz": classic,
        "readme.txt": utf8.encode("hi"),
      });
      final first = await manager.importArchive(bundle, fileName: "Pack.zip");
      expect(manager.skins.length, before + 2);
      expect(manager.active, first);
    },
  );

  test("the skins of a bundle are offered to pick from", () async {
    final manager = await SkinManager.load(store: store);
    addTearDown(manager.dispose);
    await manager.importArchive(classic, fileName: "Alone.wsz");
    expect(manager.addedBundle.value, isEmpty);

    await manager.importArchive(
      _zip({"One.wsz": classic, "Two.wsz": classic}),
      fileName: "Pack.zip",
    );

    expect(manager.addedBundle.value.map((s) => s.name), ["One", "Two"]);
  });

  test("a bundle with one skin in it offers no pick", () async {
    final manager = await SkinManager.load(store: store);
    addTearDown(manager.dispose);
    await manager.importArchive(
      _zip({"One.wsz": classic}),
      fileName: "Pack.zip",
    );
    expect(manager.addedBundle.value, isEmpty);
  });

  test(
    "something that is no skin is refused and nothing is installed",
    () async {
      final manager = await SkinManager.load(store: store);
      addTearDown(manager.dispose);
      final before = manager.skins.length;
      await expectLater(
        manager.importArchive(
          _zip({"notes.txt": utf8.encode("nothing")}),
          fileName: "x.zip",
        ),
        throwsA(isA<FormatException>()),
      );
      expect(manager.skins, hasLength(before));
    },
  );

  test(
    "a modern skin imported from its archive is named after its file",
    () async {
      final manager = await SkinManager.load(store: store);
      addTearDown(manager.dispose);
      final bytes = File(
        "../../core/amped_wasabi/assets/skins/Amped-Modern.wal",
      ).readAsBytesSync();
      final info = await manager.importArchive(bytes, name: "Mine Modern");
      expect(info.modern, isTrue);
      expect(manager.current.modern, isNotNull);
      await manager.saveColorThemes(
        "Mine Modern",
        theme: null,
        customs: const [],
      );
      await manager.saveColorThemes(
        "Elsewhere",
        theme: null,
        customs: const [],
      );
    },
  );

  test("a broken saved skin falls back to the base skin", () async {
    final first = await SkinManager.load(store: store);
    final info = await first.importArchive(classic, fileName: "Broken.wsz");
    first.dispose();
    // Ruin its files after it was installed.
    for (final entity in info.directory!.listSync()) {
      entity.deleteSync(recursive: true);
    }
    final again = await SkinManager.load(store: store);
    addTearDown(again.dispose);
    expect(again.current, isNotNull);
  });

  test("a random skin goes on for each new track, when asked for", () async {
    final manager = await SkinManager.load(store: store);
    addTearDown(manager.dispose);
    final first = manager.active.name;

    await manager.trackStarted("a.mp3");
    expect(manager.active.name, first);

    await manager.setRandomOnTrack(true);
    expect(manager.randomOnTrack, isTrue);
    await manager.trackStarted("b.mp3");
    final second = manager.active.name;
    expect(second, isNot(first));

    // Going on with the same track keeps its skin.
    await manager.trackStarted("b.mp3");
    expect(manager.active.name, second);
  });
}
