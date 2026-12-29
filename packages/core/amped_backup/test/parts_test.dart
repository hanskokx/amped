import "dart:io";

import "package:amped_backup/amped_backup.dart";
import "package:flutter_test/flutter_test.dart";

BackupManifest manifest() => BackupManifest(
  appVersion: "1",
  platform: "macos",
  createdAt: DateTime.utc(2026),
);

Future<BackupReader> backupOf(List<BackupPart> parts) async {
  final writer = BackupWriter();
  for (final part in parts) {
    await part.export(writer);
  }
  return BackupReader.open(writer.encode(manifest())).value;
}

void main() {
  late Directory temp;
  late String oldSupport;
  late String newSupport;

  setUp(() {
    temp = Directory.systemTemp.createTempSync("parts");
    oldSupport = "${temp.path}/old";
    newSupport = "${temp.path}/new";
  });
  tearDown(() => temp.deleteSync(recursive: true));

  File write(String path, String text) => File(path)
    ..createSync(recursive: true)
    ..writeAsStringSync(text);

  FilesPart skins(String support) => FilesPart.folder(
    "files/skins",
    Directory("$support/amped/skins"),
  );

  FilesPart playlist(String support) => FilesPart.playlist(
    "playlist.m3u8",
    File("$support/amped/Amped.m3u8"),
    PortablePaths(support),
  );

  Future<void> restore(BackupPart part, BackupReader input) => part.restore(
    input,
    RestoreContext(samePlatform: true, paths: PortablePaths(newSupport)),
  );

  test("a folder round trips with subfolders and replaces", () async {
    write("$oldSupport/amped/skins/a.wsz", "a");
    write("$oldSupport/amped/skins/deep/manifest.json", "{not json");
    write("$newSupport/amped/skins/gone.wsz", "gone");

    await restore(skins(newSupport), await backupOf([skins(oldSupport)]));

    final folder = "$newSupport/amped/skins";
    expect(File("$folder/a.wsz").readAsStringSync(), "a");
    expect(File("$folder/deep/manifest.json").readAsStringSync(), "{not json");
    expect(File("$folder/gone.wsz").existsSync(), isFalse);
    expect(File("$folder/.present").existsSync(), isFalse);
  });

  test("an empty folder empties the current one", () async {
    write("$newSupport/amped/skins/gone.wsz", "gone");

    await restore(skins(newSupport), await backupOf([skins(oldSupport)]));

    expect(File("$newSupport/amped/skins/gone.wsz").existsSync(), isFalse);
  });

  test("a part missing from the backup leaves current data alone", () async {
    write("$newSupport/amped/skins/kept.wsz", "kept");
    write("$newSupport/amped/Amped.m3u8", "kept");
    var written = false;
    final records = RecordsPart(
      "discs.json",
      read: () => const [],
      write: (_) => written = true,
      paths: PortablePaths(newSupport),
    );
    final empty = await backupOf([]);

    await restore(skins(newSupport), empty);
    await restore(playlist(newSupport), empty);
    await restore(records, empty);

    expect(File("$newSupport/amped/skins/kept.wsz").existsSync(), isTrue);
    expect(File("$newSupport/amped/Amped.m3u8").readAsStringSync(), "kept");
    expect(written, isFalse);
  });

  test(
    "a phone's .pls list and a desktop's carry over to each other",
    () async {
      FilesPart phone(String support) => FilesPart.playlist(
        "playlist.m3u8",
        File("$support/amped/Amped.pls"),
        PortablePaths(support),
      );
      write(
        "$oldSupport/amped/Amped.pls",
        "[playlist]\r\nFile1=Music/b.mp3\r\nTitle1=Bee\r\nLength1=3\r\n"
            "File2=https://u:secret@host/a\r\nNumberOfEntries=2\r\n",
      );

      final fromPhone = await backupOf([phone(oldSupport)]);
      await restore(playlist(newSupport), fromPhone);

      final list = File("$newSupport/amped/Amped.m3u8").readAsStringSync();
      expect(list, contains("#EXTINF:3,Bee\n$newSupport/amped/Music/b.mp3\n"));
      expect(list, contains("https://host/a"));
      expect(list, isNot(contains("secret")));

      await restore(phone(newSupport), await backupOf([playlist(newSupport)]));

      final pls = File("$newSupport/amped/Amped.pls").readAsStringSync();
      expect(pls, startsWith("[playlist]\r\n"));
      // Below its own folder, so that the app's folder may move.
      expect(pls, contains("File1=Music/b.mp3\r\nTitle1=Bee\r\nLength1=3\r\n"));
      expect(pls, contains("File2=https://host/a\r\n"));
      expect(pls, contains("NumberOfEntries=2\r\nVersion=2\r\n"));
    },
  );

  test("records of the wrong shape are turned down before staging", () async {
    RecordsPart records({required bool tables}) => RecordsPart(
      "library.json",
      read: () => const {},
      write: (_) {},
      paths: PortablePaths(oldSupport),
      tables: tables,
    );
    Future<BackupReader> holding(Object value) async {
      final writer = BackupWriter()..json("library.json", value);
      return BackupReader.open(
        writer.encode(
          BackupManifest(
            appVersion: "1",
            platform: "macos",
            createdAt: DateTime.utc(2026),
          ),
        ),
      ).value;
    }

    final rows = [
      {"id": 1, "name": "a", "cover": null},
    ];
    for (final (tables, good) in [
      (true, {"playlists": rows}),
      (false, rows),
    ]) {
      final part = records(tables: tables);
      expect(part.check(await holding(good)), isNull);
      for (final bad in <Object>[
        "rows",
        [1],
        {"playlists": "rows"},
        {
          "playlists": [
            {"id": <Object>[]},
          ],
        },
        if (tables) rows else {"playlists": rows},
      ]) {
        expect(
          part.check(await holding(bad)),
          BackupFailure.damaged,
          reason: "$tables $bad",
        );
      }
    }
  });

  test("the playlist moves with the folder and loses credentials", () async {
    write(
      "$oldSupport/amped/Amped.m3u8",
      "#EXTM3U\n"
          "#EXTINF:1,https://u:secret@host/a\n"
          "https://u:secret@host/a\n"
          "$oldSupport/amped/Music/b.mp3\n"
          "/music/c.mp3\n",
    );

    final backup = await backupOf([playlist(oldSupport)]);
    await restore(playlist(newSupport), backup);

    final text = File("$newSupport/amped/Amped.m3u8").readAsStringSync();
    expect(text, isNot(contains("secret")));
    expect(text, contains("$newSupport/amped/Music/b.mp3\n"));
    expect(text, contains("/music/c.mp3\n"));
  });

  test("records have their paths moved", () async {
    Object? restored;
    RecordsPart records(String support, Object rows) => RecordsPart(
      "library.json",
      read: () => rows,
      write: (value) => restored = value,
      paths: PortablePaths(support),
    );
    final rows = {
      "library": [
        {"path": "$oldSupport/amped/Music/a.mp3", "added_at": 1},
      ],
    };

    final backup = await backupOf([records(oldSupport, rows)]);
    await restore(records(newSupport, {}), backup);

    expect(restored, {
      "library": [
        {"path": "$newSupport/amped/Music/a.mp3", "added_at": 1},
      ],
    });
  });

  test("library files and playlist entries are places to check", () async {
    write("$oldSupport/amped/Amped.m3u8", "#EXTM3U\n/m/p.mp3\r\n\n");
    final records = RecordsPart(
      "library.json",
      read: () => {
        "library": [
          {"path": "/m/l.mp3"},
        ],
        "playlist_items": [
          {"location": "/m/i.mp3"},
        ],
        "ratings": [
          {"location": "/m/r.mp3"},
        ],
      },
      write: (_) {},
      paths: PortablePaths(oldSupport),
      locationColumns: const {"library": "path", "playlist_items": "location"},
    );
    final backup = await backupOf([records, playlist(oldSupport)]);
    final context = RestoreContext(
      samePlatform: true,
      paths: PortablePaths(newSupport),
    );

    expect(records.locations(backup, context), ["/m/l.mp3", "/m/i.mp3"]);
    expect(playlist(newSupport).locations(backup, context), ["/m/p.mp3"]);
  });
}
