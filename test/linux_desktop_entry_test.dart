import "dart:io";

import "package:amped/src/platform/file_types.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("the user's entry keeps what the packaged one is shown with", () {
    final entry = linuxDesktopEntry("/opt/amped/amped").split("\n");
    final packaged = File("linux/com.ampedplayer.amped.desktop")
        .readAsLinesSync();
    for (final key in ["Name=", "Icon=", "StartupWMClass="]) {
      expect(entry, contains(packaged.firstWhere((l) => l.startsWith(key))));
    }
    expect(entry, contains('Exec="/opt/amped/amped" %F'));
    final types = entry.firstWhere((l) => l.startsWith("MimeType="));
    expect(types, contains("application/x-amped-skin-project;"));
    for (final extension in Preset.extensions) {
      expect(types, contains("application/x-amped-preset-$extension;"));
    }
  });

  group("the path that starts Amped again", () {
    const mounted = "/tmp/.mount_AmpedXY/usr/bin/amped";
    const environment = {
      "APPIMAGE": "/home/me/Amped.AppImage",
      "APPDIR": "/tmp/.mount_AmpedXY",
    };

    test("is the AppImage file when running from it", () {
      expect(
        linuxLaunchPath(mounted, environment),
        "/home/me/Amped.AppImage",
      );
    });

    test("is the program itself under another AppImage", () {
      expect(
        linuxLaunchPath("/opt/amped/amped", environment),
        "/opt/amped/amped",
      );
    });

    test("is the program itself outside an AppImage", () {
      expect(linuxLaunchPath(mounted, const {}), mounted);
    });
  });
}
