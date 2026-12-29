import "dart:io";

import "package:amped_backup/amped_backup.dart";
import "package:flutter_test/flutter_test.dart";

class _Files extends BackupPart {
  _Files(this.files);

  @override
  final List<String> files;

  @override
  Future<void> export(BackupWriter out) async {}

  @override
  Future<void> restore(BackupReader input, RestoreContext context) async {}
}

void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync("snapshot"));
  tearDown(() => temp.deleteSync(recursive: true));

  test("reverting puts files and folders back byte for byte", () async {
    final database = File("${temp.path}/tags.sqlite")
      ..writeAsStringSync("rows");
    final wal = File("${temp.path}/tags.sqlite-wal");
    final skins = Directory("${temp.path}/skins/a")
      ..createSync(recursive: true);
    File("${skins.path}/skin.xml").writeAsStringSync("skin");
    Link("${temp.path}/skins/linked").createSync(skins.path);
    final part = _Files([database.path, wal.path, "${temp.path}/skins"]);
    final copy = Directory("${temp.path}/copy")..createSync();

    await part.snapshot(copy);
    database.writeAsStringSync("other");
    wal.writeAsStringSync("new");
    Directory("${temp.path}/skins").deleteSync(recursive: true);
    await part.revert(copy);

    expect(database.readAsStringSync(), "rows");
    expect(wal.existsSync(), isFalse, reason: "it was not there");
    expect(File("${skins.path}/skin.xml").readAsStringSync(), "skin");
    expect(Link("${temp.path}/skins/linked").targetSync(), skins.path);
  });
}
