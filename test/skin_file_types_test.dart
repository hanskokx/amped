import "dart:io";

import "package:amped/src/platform/file_types.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  String read(String path) => File(path).readAsStringSync();

  const names = {"wsz": "Amped Classic Skin", "wal": "Amped Modern Skin"};

  test("macOS", () {
    final plist = read("macos/Runner/Info.plist");
    final preview = read("macos/SkinPreview/Info.plist");
    for (final (extension, id) in [
      ("wsz", "com.ampedplayer.amped.skin"),
      ("wal", "com.ampedplayer.amped.modernskin"),
    ]) {
      final declaration = RegExp(
        "<string>${RegExp.escape(id)}</string>\\s*"
        "<key>UTTypeDescription</key>\\s*<string>${names[extension]}</string>"
        "(?:(?!</dict>\\s*</dict>)[\\s\\S])*?<string>$extension</string>",
      );
      expect(plist, contains(declaration));
      expect(plist, contains("<string>${names[extension]}</string>"));
      expect(preview, contains("<string>$id</string>"));
    }
  });

  test("Finder draws the icon of both kinds of skin", () {
    final thumbnail = read("macos/SkinThumbnail/Info.plist");
    expect(thumbnail, contains("com.apple.quicklook.thumbnail"));
    expect(thumbnail, contains("com.ampedplayer.amped.skin</string>"));
    expect(thumbnail, contains("com.ampedplayer.amped.modernskin</string>"));
    expect(
      read("macos/Runner.xcodeproj/project.pbxproj"),
      contains("SkinThumbnail.appex in Embed Foundation Extensions"),
    );
  });

  test("Linux", () {
    final source = read("lib/src/platform/file_types.dart");
    for (final MapEntry(key: extension, value: name) in names.entries) {
      expect(
        source,
        contains(
          RegExp(
            "<comment>$name</comment>(?:(?!</mime-type>)[\\s\\S])*?"
            '<glob pattern="\\*\\.$extension"/>',
          ),
        ),
      );
    }
  });

  test("Windows names each kind of skin, under a type of its own", () {
    final windows = {
      for (final type in windowsSkinTypes) type.extension: type.name,
    };
    expect(windows, names);
    expect({for (final type in windowsSkinTypes) type.progId}, hasLength(2));
  });

  test("a type Amped claimed before is claimed again", () {
    // ".wal" was registered under the classic skin's type.
    expect(isOwnSkinProgId("Amped.Skin"), isTrue);
    expect(isOwnSkinProgId("Amped.ModernSkin"), isTrue);
    expect(isOwnSkinProgId("Other.Skin"), isFalse);
  });
}
