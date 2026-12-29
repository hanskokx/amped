import "dart:convert";
import "dart:typed_data";

import "package:amped_backup/amped_backup.dart";
import "package:archive/archive.dart";
import "package:flutter_test/flutter_test.dart";

final manifest = BackupManifest(
  appVersion: "1.2.3",
  platform: "macos",
  createdAt: DateTime.utc(2026, 12, 29, 10),
);

Uint8List zip(Map<String, String> entries) {
  final archive = Archive();
  for (final MapEntry(:key, :value) in entries.entries) {
    archive.addFile(ArchiveFile.bytes(key, utf8.encode(value)));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

String manifestJson({int version = 1}) => jsonEncode({
  "formatVersion": version,
  "appVersion": "1.0.0",
  "platform": "linux",
  "createdAt": "2026-12-29T00:00:00.000Z",
});

BackupFailure failureOf(Uint8List data, {int? maxBytes}) =>
    (maxBytes == null
            ? BackupReader.open(data)
            : BackupReader.open(data, maxBytes: maxBytes))
        .error;

final Uint8List _noise = Uint8List.fromList([9, 8, 7, 6, 5, 4, 3, 2, 1, 42]);

int _indexOf(Uint8List data, Uint8List part) {
  for (var at = 0; at + part.length <= data.length; at++) {
    var found = true;
    for (var i = 0; i < part.length && found; i++) {
      found = data[at + i] == part[i];
    }
    if (found) return at;
  }
  throw StateError("not there");
}

void main() {
  test("round trip keeps manifest, json and bytes", () {
    final writer = BackupWriter()
      ..json("settings.json", {"a": 1})
      ..bytes("files/skins/x.wsz", Uint8List.fromList([1, 2, 3]));

    final reader = BackupReader.open(writer.encode(manifest)).value;

    expect(reader.manifest.formatVersion, backupFormatVersion);
    expect(reader.manifest.appVersion, "1.2.3");
    expect(reader.manifest.platform, "macos");
    expect(reader.manifest.createdAt, DateTime.utc(2026, 12, 29, 10));
    expect(reader.json("settings.json"), {"a": 1});
    expect(reader.bytes("files/skins/x.wsz"), [1, 2, 3]);
    expect(reader.names("files/skins/"), ["files/skins/x.wsz"]);
    expect(reader.json("missing.json"), isNull);
    expect(reader.bytes("missing"), isNull);
  });

  test("garbage bytes are damaged", () {
    expect(failureOf(Uint8List.fromList([1, 2, 3, 4])), BackupFailure.damaged);
    expect(failureOf(Uint8List(0)), BackupFailure.damaged);
  });

  test("a zip without manifest.json is damaged", () {
    expect(failureOf(zip({"a.txt": "x"})), BackupFailure.damaged);
  });

  test("an entry that points outside is damaged", () {
    for (final name in ["../x", "/x", r"C:\x", "a/../../x", r"a\..\x"]) {
      expect(
        failureOf(zip({"manifest.json": manifestJson(), name: "x"})),
        BackupFailure.damaged,
        reason: name,
      );
    }
  });

  test("contents that don't match their checksum are damaged", () {
    // Stored as it is, so this changes what the entry unpacks to.
    final archive = Archive()
      ..addFile(ArchiveFile.bytes("manifest.json", utf8.encode(manifestJson())))
      ..addFile(
        ArchiveFile.noCompress("files/skins/a.wsz", _noise.length, _noise),
      );
    final stored = Uint8List.fromList(ZipEncoder().encode(archive));
    expect(BackupReader.open(stored).isSuccess, isTrue);
    final at = _indexOf(stored, _noise);
    stored[at] ^= 0xff;

    expect(failureOf(stored), BackupFailure.damaged);
  });

  test("contents over maxBytes are tooLarge", () {
    expect(
      failureOf(zip({"manifest.json": manifestJson()}), maxBytes: 10),
      BackupFailure.tooLarge,
    );
  });

  test("a newer format version is refused", () {
    expect(
      failureOf(zip({"manifest.json": manifestJson(version: 2)})),
      BackupFailure.newerRelease,
    );
  });

  test("a manifest missing its fields is damaged", () {
    expect(
      failureOf(zip({"manifest.json": '{"formatVersion": 1}'})),
      BackupFailure.damaged,
    );
  });

  test("json that does not parse is damaged", () {
    expect(
      failureOf(
        zip({"manifest.json": manifestJson(), "settings.json": "{oops"}),
      ),
      BackupFailure.damaged,
    );
  });
}
