import "dart:io";

import "package:amped_backup/amped_backup.dart";
import "package:flutter_test/flutter_test.dart";

class TextPart extends BackupPart {
  TextPart(this.name, this.value, {this.failOn});

  final String name;
  String value;

  /// Restoring this value throws.
  final String? failOn;

  @override
  Future<void> export(BackupWriter out) async => out.json(name, [value]);

  @override
  Future<void> restore(BackupReader input, RestoreContext context) async {
    final next = (input.json(name)! as List).single as String;
    if (next == failOn) throw const FileSystemException("disk full");
    value = next;
  }
}

class _Places extends BackupPart {
  _Places(this.files, this.videos);

  final List<String> files;
  final List<String> videos;

  @override
  Iterable<String> locations(BackupReader input, RestoreContext context) =>
      files;

  @override
  Iterable<String> videoFolders(BackupReader input) => videos;

  @override
  Future<void> export(BackupWriter out) async {}

  @override
  Future<void> restore(BackupReader input, RestoreContext context) async {}
}

void main() {
  late Directory temp;
  late String support;
  late String file;
  late TextPart one;
  late TextPart two;

  BackupService service([List<BackupPart>? parts]) => BackupService(
    support: support,
    parts: parts ?? [one, two],
    appVersion: "1.0",
    platform: "macos",
  );

  setUp(() {
    temp = Directory.systemTemp.createTempSync("service");
    support = "${temp.path}/support";
    file = "${temp.path}/x.ampcfg";
    one = TextPart("one.json", "saved1");
    two = TextPart("two.json", "saved2");
  });
  tearDown(() => temp.deleteSync(recursive: true));

  Future<void> saveThenChange() async {
    expect((await service().create(file)).isSuccess, isTrue);
    one.value = "now1";
    two.value = "now2";
  }

  test("create and inspect", () async {
    await saveThenChange();

    final manifest = (await service().inspect(file)).value;

    expect(manifest.appVersion, "1.0");
    expect(manifest.platform, "macos");
  });

  test(
    "stage keeps the file and a safety backup and changes nothing",
    () async {
      await saveThenChange();

      expect((await service().stage(file)).isSuccess, isTrue);

      expect(service().isPending, isTrue);
      expect(
        File("$support/amped/restore/before-restore.ampcfg").existsSync(),
        isTrue,
      );
      expect(one.value, "now1");
    },
  );

  test("apply restores and removes the pending file", () async {
    await saveThenChange();
    await service().stage(file);

    expect(await service().applyPending(), RestoreOutcome.applied);

    expect([one.value, two.value], ["saved1", "saved2"]);
    expect(service().isPending, isFalse);
  });

  test("nothing pending applies nothing", () async {
    expect(await service().applyPending(), isNull);
  });

  test("a part that throws rolls every part back", () async {
    await saveThenChange();
    two = TextPart("two.json", "now2", failOn: "saved2");
    await service().stage(file);

    expect(await service().applyPending(), RestoreOutcome.rolledBack);

    expect([one.value, two.value], ["now1", "now2"]);
    expect(service().isPending, isFalse);
  });

  test("a failed rollback keeps the restore pending", () async {
    await saveThenChange();
    await service().stage(file);
    File("$support/amped/restore/before-restore.ampcfg").deleteSync();
    two = TextPart("two.json", "now2", failOn: "saved2");

    expect(await service().applyPending(), isNull);

    expect(service().isPending, isTrue);
  });

  test("a damaged file is not staged", () async {
    File(file).writeAsStringSync("nope");

    final result = await service().stage(file);

    expect(result.error, BackupFailure.damaged);
    expect(service().isPending, isFalse);
  });

  test("staging twice applies the newer file", () async {
    await saveThenChange();
    await service().stage(file);
    one.value = "newer1";
    final newer = "${temp.path}/y.ampcfg";
    await service().create(newer);
    one.value = "now1";

    await service().stage(newer);
    await service().applyPending();

    expect(one.value, "newer1");
  });

  test("an interrupted apply runs again", () async {
    await saveThenChange();
    await service().stage(file);
    one.value = "half";

    await service().applyPending();

    expect([one.value, two.value], ["saved1", "saved2"]);
  });

  test("takeOutcome answers once", () async {
    await saveThenChange();
    await service().stage(file);
    await service().applyPending();

    expect((await service().takeOutcome())!.outcome, RestoreOutcome.applied);
    expect(await service().takeOutcome(), isNull);
  });

  test("the report names what is missing and the video folders", () async {
    final paths = _Places(["${temp.path}/gone/a.mp3"], ["Movies"]);
    await service([paths]).create(file);
    await service([paths]).stage(file);
    await service([paths]).applyPending();

    final report = (await service([paths]).takeOutcome())!;

    expect(report.missing, [(folder: "${temp.path}/gone", count: 1)]);
    expect(report.videoFolders, ["Movies"]);
  });

  test("a file that can't be written is writeFailed", () async {
    final result = await service().create("${temp.path}/none/\u0000/x");

    expect(result.error, BackupFailure.writeFailed);
  });
}
