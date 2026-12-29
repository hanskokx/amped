import "dart:io";

import "package:amped/src/platform/file_types.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  String read(String path) => File(path).readAsStringSync();

  test("Linux opens backups with Amped", () {
    final types = linuxDesktopEntry("/opt/amped/amped")
        .split("\n")
        .firstWhere((line) => line.startsWith("MimeType="));

    expect(types, contains("application/x-amped-backup;"));
  });

  test("macOS and iOS declare the backup type", () {
    for (final path in ["macos/Runner/Info.plist", "ios/Runner/Info.plist"]) {
      final plist = read(path);
      expect(
        "<string>com.ampedplayer.amped.backup</string>".allMatches(plist),
        hasLength(2),
        reason: path,
      );
      expect(plist, contains("<string>ampcfg</string>"), reason: path);
    }
  });

  test("every iOS icon of the type is in the app", () {
    final project = read("ios/Runner.xcodeproj/project.pbxproj");
    for (final name in ["64", "64@2x", "320", "320@2x"]) {
      final file = "AmpedBackup-$name.png";
      expect(File("ios/Runner/DocumentIcons/$file").existsSync(), isTrue);
      expect(project, contains("$file in Resources"));
    }
  });

  test("Android opens backups, and copies one whole", () {
    expect(
      read("android/app/src/main/AndroidManifest.xml"),
      contains(r'android:pathPattern=".*\\.ampcfg"'),
    );
    expect(
      read(
        "android/app/src/main/kotlin/com/ampedplayer/amped/MainActivity.kt",
      ),
      contains('"ampcfg" -> MAX_BACKUP_BYTES'),
    );
  });
}
