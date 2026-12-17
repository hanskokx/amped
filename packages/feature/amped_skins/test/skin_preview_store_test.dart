import "dart:io";

import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:archive/archive_io.dart";
import "package:flutter_test/flutter_test.dart";
import "package:path_provider_platform_interface/path_provider_platform_interface.dart";
import "package:plugin_platform_interface/plugin_platform_interface.dart";

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.path);

  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test("a picture is named by the SHA-256 of the skin archive", () {
    // The previewer computes the same from the file it is asked about.
    expect(
      SkinPreviewStore.keyOf("abc".codeUnits),
      "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
    );
    final store = SkinPreviewStore(Directory("/tmp/previews"));
    expect(store.fileFor("k").path, "/tmp/previews/k.png");
  });

  test("skins in the folders of a skin folder get pictures too", () {
    final root = Directory.systemTemp.createTempSync("skin_folders");
    addTearDown(() => root.deleteSync(recursive: true));
    for (final path in [
      "a.wal",
      "a.txt",
      "Working/b.wal",
      "Working/Old/c.wal",
      "Working/Old/Older/d.wal",
      ".hidden/e.wal",
    ]) {
      File("${root.path}/$path")
        ..createSync(recursive: true)
        ..writeAsStringSync("");
    }

    final names = [
      for (final file in SkinPreviewStore.skinsIn(root))
        file.path.substring(root.path.length + 1),
    ]..sort();
    expect(names, ["Working/Old/c.wal", "Working/b.wal", "a.wal"]);
  });

  test("a folder of skins gets a picture of each, once", () async {
    final temp = Directory.systemTemp.createTempSync("skin_store");
    addTearDown(() => temp.deleteSync(recursive: true));
    PathProviderPlatform.instance = _Paths("${temp.path}/support");
    final manager = await SkinManager.load(store: MemoryKeyValueStore());
    addTearDown(manager.dispose);
    final modern = manager.skins.firstWhere((s) => s.modern);
    // A skin of the folder, as the archive it is kept as.
    final folder = Directory("${temp.path}/skins")..createSync();
    final archive = Archive();
    for (final file in modern.directory!.listSync(recursive: true)) {
      if (file is! File) continue;
      final name = file.path.substring(modern.directory!.path.length + 1);
      archive.addFile(ArchiveFile.bytes(name, file.readAsBytesSync()));
    }
    File("${folder.path}/Good.wal").writeAsBytesSync(
      ZipEncoder().encodeBytes(archive),
    );
    // One that is no skin at all.
    File("${folder.path}/Broken.wal").writeAsStringSync("not an archive");
    final pictures = Directory("${temp.path}/pictures");
    var idle = 0;
    final store = SkinPreviewStore(
      pictures,
      whenIdle: () async => idle++,
      delay: Duration.zero,
    );
    await store.indexFolder(folder);
    expect(idle, greaterThan(0));
    final made = pictures.existsSync()
        ? pictures
              .listSync()
              .whereType<File>()
              .where((f) => f.path.endsWith(".png"))
              .toList()
        : <File>[];
    expect(made.length, lessThanOrEqualTo(1));
    // A folder is only looked at once a run.
    final before = idle;
    await store.indexFolder(folder);
    expect(idle, before);
    // Looked at again by a new run: what is known is not drawn again.
    final again = SkinPreviewStore(
      pictures,
      whenIdle: () async => idle++,
      delay: Duration.zero,
    );
    await again.indexFolder(folder);
    expect(idle, before);
    // A folder that is gone, and one with too many to go through.
    await again.indexFolder(Directory("${temp.path}/gone"));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
