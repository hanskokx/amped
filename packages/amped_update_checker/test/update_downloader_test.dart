import "dart:convert";
import "dart:io";

import "package:amped_update_checker/amped_update_checker.dart";
import "package:crypto/crypto.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  const source = "https://example.com/releases/download/";
  const content = "the installer";
  final bytes = utf8.encode(content);
  final asset = (
    name: "Amped.dmg",
    url: Uri.parse("${source}v1/Amped.dmg"),
    size: bytes.length,
    sha256: "${sha256.convert(bytes)}",
  );
  late Directory folder;
  var opened = 0;

  UpdateDownloader serving(String text) => UpdateDownloader(
    source: source,
    open: (_) async {
      opened++;
      return Stream.value(utf8.encode(text));
    },
  );

  List<String> files() => [
    for (final entry in folder.listSync()) entry.uri.pathSegments.last,
  ]..sort();

  setUp(() {
    opened = 0;
    folder = Directory.systemTemp.createTempSync("amped_update");
  });
  tearDown(() => folder.deleteSync(recursive: true));

  test("saves the file, then uses the one it saved", () async {
    final progress = <double>[];
    final file = await serving(
      content,
    ).download(asset, folder, onProgress: progress.add);
    await serving(content).download(asset, folder);

    expect(file.readAsStringSync(), content);
    expect(progress, [1.0]);
    expect(opened, 1);
    expect(files(), ["Amped.dmg"]);
  });

  test("leaves another file of the same name alone", () async {
    final mine = File("${folder.path}/Amped.dmg")..writeAsStringSync("mine");

    final file = await serving(content).download(asset, folder);

    expect(mine.readAsStringSync(), "mine");
    expect(file.readAsStringSync(), content);
    expect(file.path, endsWith("Amped (1).dmg"));
  });

  for (final (name, text) in [
    ("changed", "the installeR"),
    ("short", "the"),
    ("long", "the installer and more"),
  ]) {
    test("keeps nothing of a $name download", () async {
      await expectLater(
        serving(text).download(asset, folder),
        throwsFormatException,
      );
      expect(files(), isEmpty);
    });
  }

  test("fetches only from the releases' address", () async {
    for (final url in [
      "https://elsewhere.example/Amped.dmg",
      "$source../../other/Amped.dmg",
    ]) {
      await expectLater(
        serving(content).download((
          name: asset.name,
          url: Uri.parse(url),
          size: asset.size,
          sha256: asset.sha256,
        ), folder),
        throwsFormatException,
      );
    }
    expect(opened, 0);
  });
}
