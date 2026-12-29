import "dart:io";

import "package:amped/src/app/backup_actions.dart";
import "package:amped/src/app/backup_parts.dart";
import "package:amped_backup/amped_backup.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Directory temp;
  late MemoryKeyValueStore store;
  late List<RestoreNotice> notices;
  late List<String> asked;
  late List<String> shared;
  late AppLocalizations localizations;
  var answer = true;

  setUp(() async {
    temp = Directory.systemTemp.createTempSync("actions");
    store = MemoryKeyValueStore({"amped.themeMode": "dark"});
    notices = [];
    asked = [];
    shared = [];
    answer = true;
    localizations = await AppLocalizations.delegate.load(const Locale("en"));
    // As the app does, which is what reads the names of months in.
    for (final delegate in AppLocalizations.localizationsDelegates) {
      await delegate.load(const Locale("en"));
    }
  });
  tearDown(() => temp.deleteSync(recursive: true));

  BackupService service() => backupService(
    store: store,
    support: temp.path,
    appVersion: "2.0",
  );

  BackupActions actions({
    String? picked,
    bool phone = false,
    bool cancelSave = false,
    bool? canQuit,
    Future<void> Function()? save,
  }) => BackupActions(
    save: save ?? () async {},
    service: () async => service(),
    localizations: localizations,
    pickFile: () async => picked,
    savePath: (name) async => cancelSave ? null : "${temp.path}/$name",
    share: phone ? (path) async => shared.add(path) : null,
    canQuit: canQuit,
    confirm: (details) async {
      asked.add(details);
      return answer;
    },
    notify: (notice) async => notices.add(notice),
    now: () => DateTime(2026, 12, 29),
  );

  String backup() => "${temp.path}/Amped backup 2026-12-29.ampcfg";

  test("backUp saves on a desktop and shares on a phone", () async {
    await actions().backUp();
    expect(File(backup()).existsSync(), isTrue);
    expect(shared, isEmpty);

    await actions(phone: true).backUp();
    expect(shared, [backup()]);
    expect(notices, isEmpty);
  });

  test("what is playing now is saved before it is backed up", () async {
    await actions(
      save: () => store.setString("amped.themeMode", "light"),
    ).backUp();

    store = MemoryKeyValueStore();
    await actions().restore(backup());
    await restoreAtStartup(store, const [], support: temp.path);

    expect(store.getString("amped.themeMode"), "light");
  });

  test("a cancelled save does nothing", () async {
    await actions(cancelSave: true, phone: true).backUp();

    expect(shared, isEmpty);
    expect(notices, isEmpty);
  });

  test("restore stages nothing until confirmed", () async {
    await actions().backUp();
    answer = false;

    await actions(picked: backup()).restore();

    final lines = asked.single.split("\n");
    expect(lines.first, "Amped backup 2026-12-29.ampcfg");
    // The day it was made, in words, with the time.
    expect(
      lines.last,
      matches(r"^Backup from \w{3} \d{1,2}, \d{4}, \d{1,2}:\d\d\s[AP]M · "),
    );
    expect(lines.last, contains("Amped 2.0 on "));
    expect(service().isPending, isFalse);
    expect(notices, isEmpty);
  });

  test("a confirmed restore is staged and asks to reopen", () async {
    await actions().backUp();

    await actions().restore(backup());

    expect(service().isPending, isTrue);
    expect(notices.single.title, "Restart to finish restoring");
    expect(notices.single.kind, NoticeKind.restart);
    expect(
      notices.single.lines,
      [localizations.restoreRestartDesktop],
    );
  });

  test("a phone that can quit is offered to, as music keeps it", () async {
    await actions().backUp();

    await actions(phone: true, canQuit: true).restore(backup());
    await actions(phone: true).restore(backup());

    expect(
      notices.map((notice) => (notice.offersQuit, notice.lines.single)),
      [
        (true, localizations.restoreRestartDesktop),
        (false, localizations.restoreRestartMobile),
      ],
    );
  });

  test("a newer or damaged file is named and asks nothing", () async {
    final file = File("${temp.path}/bad.ampcfg")..writeAsStringSync("no");

    await actions().restore(file.path);
    store = MemoryKeyValueStore({"amped.settings_version.skins": 9});
    await actions().backUp();
    store = MemoryKeyValueStore();
    await actions().restore(backup());

    expect(asked, isEmpty);
    expect(notices.map((notice) => (notice.title, notice.kind)), [
      ("Couldn’t restore", NoticeKind.failed),
      ("Couldn’t restore", NoticeKind.failed),
    ]);
    expect(notices.map((notice) => notice.lines.single), [
      localizations.backupDamaged,
      localizations.backupNewer,
    ]);
  });

  test("a picked file that was cancelled does nothing", () async {
    await actions().restore();

    expect(asked, isEmpty);
    expect(notices, isEmpty);
  });

  test("the outcome lists missing folders, videos and sign-in", () async {
    store = MemoryKeyValueStore({
      "amped.watch_folders": ["${temp.path}/gone/music"],
      "amped.video_folders": ["id\nMovies"],
    });
    await actions().backUp();
    await actions().restore(backup());
    await restoreAtStartup(store, const [], support: temp.path);
    notices.clear();

    await actions().showOutcome();

    expect(notices.single.kind, NoticeKind.done);
    final lines = notices.single.lines;
    expect(lines, contains("${temp.path}/gone (1)"));
    expect(lines, contains("Movies"));
    expect(lines.last, localizations.restoreSignIn);
  });

  test("a setup that could not be put back says where its copy is", () async {
    File("${temp.path}/amped/restore/outcome.json")
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '{"outcome":"failed","missing":[],"videoFolders":[],'
        '"safetyFolder":"/copy"}',
      );

    await actions().showOutcome();

    expect(notices.single.lines, [localizations.restoreNotPutBack, "/copy"]);
  });

  test("a rolled back restore says so", () async {
    final report = File("${temp.path}/amped/restore/outcome.json")
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '{"outcome":"rolledBack","missing":[],"videoFolders":[]}',
      );

    await actions().showOutcome();

    expect(notices.single.title, "Couldn’t restore");
    expect(notices.single.lines, [localizations.restoreRolledBack]);
    expect(report.existsSync(), isFalse);
  });
}
