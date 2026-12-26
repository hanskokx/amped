import "dart:io";

import "package:flutter_test/flutter_test.dart";

void main() {
  String read(String path) => File(path).readAsStringSync();

  test(".avz and .aviz are not file types", () {
    for (final path in [
      "macos/Runner/Info.plist",
      "macos/Runner.xcodeproj/project.pbxproj",
      "ios/Runner/Info.plist",
      "ios/Runner.xcodeproj/project.pbxproj",
      "android/app/src/main/AndroidManifest.xml",
      "windows/runner/Runner.rc",
    ]) {
      expect(read(path), isNot(contains(RegExp("avz|aviz"))), reason: path);
    }
  });

  test("the dialogs offer .ampvis alone", () {
    for (final path in [
      "lib/src/app/vis_studio.dart",
      "lib/src/vis/studio/app_studio.dart",
      "packages/core/amped_l10n/lib/l10n/app_en.arb",
      "packages/feature/amped_vis_studio/lib/src/model/backend.dart",
      "website/studio_app/lib/web_backend.dart",
    ]) {
      expect(read(path), isNot(contains(RegExp("avz|aviz"))), reason: path);
    }
    expect(
      read("lib/src/app/vis_studio.dart"),
      isNot(contains("Preset.extensions")),
    );
  });

  for (final extension in ["ampvis"]) {
    test(".$extension has its own file type and icons where they show", () {
      final plist = read("macos/Runner/Info.plist");
      expect(plist, contains("<string>$extension</string>"));
      expect(
        plist,
        contains("com.ampedplayer.amped.preset.$extension</string>"),
      );
      final icon = "AmpedPreset-$extension";
      expect(plist, contains("<string>$icon</string>"));
      expect(
        read("macos/Runner.xcodeproj/project.pbxproj"),
        contains("$icon.icns in Resources"),
      );

      final id = "IDI_PRESET_${extension.toUpperCase()}";
      final number = RegExp(
        "#define $id +([0-9]+)",
      ).firstMatch(read("windows/runner/resource.h"))![1]!;
      expect(
        read("windows/runner/Runner.rc"),
        contains(RegExp("$id +ICON .*preset_$extension\\.ico")),
      );
      // The registry names the icon by that number.
      expect(
        read("lib/src/platform/file_types.dart"),
        contains(
          RegExp('"$extension": \\("[^"]+", $number\\)'),
        ),
      );

      final ios = read("ios/Runner/Info.plist");
      expect(ios, contains("CFBundleTypeIconFiles"));
      expect(ios, contains("UTTypeIconFiles"));
      for (final size in ["64", "320"]) {
        for (final scale in ["", "@2x"]) {
          final png = "$icon-$size$scale.png";
          expect(File("ios/Runner/DocumentIcons/$png").existsSync(), isTrue);
          expect(
            read("ios/Runner.xcodeproj/project.pbxproj"),
            contains("$png in Resources"),
          );
        }
        // Named once for the document type, and once for the type itself.
        expect(
          "<string>$icon-$size.png</string>".allMatches(ios),
          hasLength(2),
        );
      }

      for (final file in [
        "macos/Runner/$icon.icns",
        "windows/runner/resources/preset_$extension.ico",
        "assets/icons/preset_${extension}_48.png",
        "assets/icons/preset_${extension}_256.png",
      ]) {
        expect(File(file).existsSync(), isTrue, reason: file);
      }
    });
  }

  test("playlists have their icon on iOS", () {
    final ios = read("ios/Runner/Info.plist");
    expect(ios, contains("<string>public.m3u-playlist</string>"));
    expect(ios, contains("<string>public.pls-playlist</string>"));
    for (final size in ["64", "320"]) {
      expect(ios, contains("<string>AmpedPlaylist-$size.png</string>"));
      for (final scale in ["", "@2x"]) {
        final png = "AmpedPlaylist-$size$scale.png";
        expect(File("ios/Runner/DocumentIcons/$png").existsSync(), isTrue);
        expect(
          read("ios/Runner.xcodeproj/project.pbxproj"),
          contains("$png in Resources"),
        );
      }
    }
  });
}
