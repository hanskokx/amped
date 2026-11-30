import "dart:io";

import "package:amped/src/platform/legacy_data.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Directory home;

  setUp(() async {
    home = await Directory.systemTemp.createTemp("amped_legacy");
  });
  tearDown(() => home.delete(recursive: true));

  Future<File> write(String path, String text) async {
    final file = File("${home.path}/$path");
    await file.parent.create(recursive: true);
    return file.writeAsString(text);
  }

  String read(String path) => File("${home.path}/$path").readAsStringSync();

  const old = ".local/share/org.hadak.amped";
  const current = ".local/share/com.ampedplayer.amped";

  Map<String, String> environment() => {"HOME": home.path};

  test("copies the old folder, and leaves it", () async {
    await write("$old/shared_preferences.json", "{}");
    await write("$old/amped/skins/My Skin #1/main.bmp", "bmp");
    await migrateLinuxData(environment());
    expect(read("$current/shared_preferences.json"), "{}");
    expect(read("$current/amped/skins/My Skin #1/main.bmp"), "bmp");
    expect(read("$old/shared_preferences.json"), "{}");
  });

  test("leaves a folder that is there already alone", () async {
    await write("$old/shared_preferences.json", "old");
    await write("$current/shared_preferences.json", "new");
    await migrateLinuxData(environment());
    expect(read("$current/shared_preferences.json"), "new");
  });

  test("starts over after a copy that was cut short", () async {
    await write("$old/shared_preferences.json", "{}");
    await write("$current.migrating/stale", "");
    await migrateLinuxData(environment());
    expect(read("$current/shared_preferences.json"), "{}");
    expect(File("${home.path}/$current/stale").existsSync(), isFalse);
  });

  test("creates nothing for a new user", () async {
    await migrateLinuxData(environment());
    expect(Directory("${home.path}/$current").existsSync(), isFalse);
  });

  test("honors XDG_DATA_HOME", () async {
    await write("data/org.hadak.amped/shared_preferences.json", "{}");
    await migrateLinuxData({
      ...environment(),
      "XDG_DATA_HOME": "${home.path}/data",
    });
    expect(read("data/com.ampedplayer.amped/shared_preferences.json"), "{}");
  });

  test("finds the old Flatpak's folder from the new one", () async {
    await write(
      ".var/app/org.hadak.amped/data/org.hadak.amped/shared_preferences.json",
      "{}",
    );
    const sandbox = ".var/app/com.ampedplayer.amped/data";
    await migrateLinuxData({
      ...environment(),
      "XDG_DATA_HOME": "${home.path}/$sandbox",
      "FLATPAK_ID": "com.ampedplayer.amped",
    });
    expect(
      read("$sandbox/com.ampedplayer.amped/shared_preferences.json"),
      "{}",
    );
  });
}
