import "dart:io";

import "package:amped_backup/amped_backup.dart";
import "package:flutter_test/flutter_test.dart";

class TextPart extends BackupPart {
  TextPart(
    this.name,
    this.value, {
    this.failOn,
    this.failRevert = false,
    this.failSnapshot = false,
  });

  final String name;
  String value;

  /// Restoring this value throws.
  final String? failOn;

  /// Putting the value back throws.
  final bool failRevert;

  /// Copying the value first throws.
  final bool failSnapshot;

  @override
  Future<void> snapshot(Directory into) async {
    if (failSnapshot) throw const FileSystemException("disk full");
    File("${into.path}/$name").writeAsStringSync(value);
  }

  @override
  Future<void> revert(Directory from) async {
    if (failRevert) throw const FileSystemException("locked");
    value = File("${from.path}/$name").readAsStringSync();
  }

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
  _Places(this.found, this.videos);

  final List<String> found;
  final List<String> videos;

  @override
  Iterable<String> locations(BackupReader input, RestoreContext context) =>
      found;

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

  test("stage keeps the file and changes nothing", () async {
    await saveThenChange();

    expect((await service().stage(file)).isSuccess, isTrue);

    expect(service().isPending, isTrue);
    expect(one.value, "now1");
  });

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

  test(
    "a part that throws puts back the setup as it was at the start",
    () async {
      await saveThenChange();
      two = TextPart("two.json", "now2", failOn: "saved2");
      await service().stage(file);
      // Changed after staging, before the restart.
      one.value = "later1";

      expect(await service().applyPending(), RestoreOutcome.rolledBack);

      expect([one.value, two.value], ["later1", "now2"]);
      expect(service().isPending, isFalse);
    },
  );

  test("a failed rollback is reported and not tried forever", () async {
    await saveThenChange();
    one = TextPart("one.json", "now1", failRevert: true);
    two = TextPart("two.json", "now2", failOn: "saved2");
    await service().stage(file);

    expect(await service().applyPending(), RestoreOutcome.failed);

    expect(service().isPending, isFalse);
    expect(await service().applyPending(), isNull);
    // The other parts are still put back, and the copy is kept.
    final report = (await service().takeOutcome())!;
    expect(report.outcome, RestoreOutcome.failed);
    expect(File("${report.safetyFolder}/1/two.json").existsSync(), isTrue);
  });

  test("an apply cut short keeps the copy it took first", () async {
    await saveThenChange();
    two = TextPart("two.json", "now2", failOn: "saved2");
    await service().stage(file);
    // As a start that was ended half way through would leave it.
    final copy = Directory("$support/amped/restore/before")
      ..createSync(recursive: true);
    File("${copy.path}/0/one.json")
      ..createSync(recursive: true)
      ..writeAsStringSync("original1");
    File("${copy.path}/1/two.json")
      ..createSync(recursive: true)
      ..writeAsStringSync("original2");
    File("${copy.path}/complete").createSync();
    one.value = "half";

    expect(await service().applyPending(), RestoreOutcome.rolledBack);

    expect([one.value, two.value], ["original1", "original2"]);
  });

  test("a setup that can't be copied first is left untouched", () async {
    await saveThenChange();
    await service().stage(file);
    two = TextPart("two.json", "now2", failSnapshot: true);

    expect(await service().applyPending(), RestoreOutcome.rolledBack);

    expect([one.value, two.value], ["now1", "now2"]);
    expect(service().isPending, isFalse);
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

  test("a setup too large to restore is not backed up", () async {
    final small = BackupService(
      support: support,
      parts: [one, two],
      appVersion: "1.0",
      maxBytes: 10,
    );

    final result = await small.create(file);

    expect(result.error, BackupFailure.tooLarge);
    expect(File(file).existsSync(), isFalse);
  });

  test("a file that can't be written is writeFailed", () async {
    final result = await service().create("${temp.path}/none/\u0000/x");

    expect(result.error, BackupFailure.writeFailed);
  });
}
