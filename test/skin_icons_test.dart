import "dart:io";

import "package:amped/src/platform/file_types.dart";
import "package:amped/src/platform/skin_icons.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Directory temp;

  setUp(() => temp = Directory.systemTemp.createTempSync("amped_icons"));
  tearDown(() => temp.deleteSync(recursive: true));

  test("icons are on until turned off, which is kept and applied", () async {
    final store = MemoryKeyValueStore();
    final applied = <bool>[];
    final icons = SkinIcons(store, apply: (on) async => applied.add(on));
    var changes = 0;
    icons.addListener(() => changes++);
    expect(icons.enabled, isTrue);

    await icons.setEnabled(false);

    expect(icons.enabled, isFalse);
    expect(SkinIcons(store).enabled, isFalse);
    expect(applied, [false]);
    expect(changes, 1);
  });

  test("Linux has a thumbnailer entry only while icons are on", () async {
    final entry = File("${temp.path}/thumbnailers/amped.thumbnailer");

    await writeLinuxThumbnailer(temp.path, "/opt/amped/thumb", enabled: true);
    expect(entry.readAsStringSync(), contains('Exec="/opt/amped/thumb" -s'));

    await writeLinuxThumbnailer(temp.path, "/opt/amped/thumb", enabled: false);
    expect(entry.existsSync(), isFalse);
  });

  test("macOS tells the extension with a file it can read", () async {
    final off = File("${temp.path}/amped/previews/no-icons");

    await writeMacSkinIconSetting(temp.path, enabled: false);
    expect(off.existsSync(), isTrue);
    await writeMacSkinIconSetting(temp.path, enabled: true);
    expect(off.existsSync(), isFalse);

    // The extension looks for that file.
    expect(
      File("macos/SkinPreviewShared/AmpedSkinImage.m").readAsStringSync(),
      contains("com.ampedplayer.amped/amped/previews/no-icons"),
    );
  });

  // Explorer running elevated (UAC off) does not see a per-user class, so the
  // installer registers the thumbnail provider too.
  test("the Windows installer registers the thumbnail provider", () {
    final app = File("lib/src/platform/file_types.dart").readAsStringSync();
    final clsid = RegExp(
      r'_thumbnailProvider = "\{([0-9A-F-]+)\}"',
    ).firstMatch(app)!.group(1)!;
    final installer = File("windows/installer/amped.iss").readAsStringSync();

    expect(
      installer,
      contains(
        'Subkey: "Software\\Classes\\CLSID\\{{$clsid}\\InprocServer32"; '
        'ValueType: string; ValueData: "{app}\\amped_skin_preview.dll"',
      ),
    );
  });
}
