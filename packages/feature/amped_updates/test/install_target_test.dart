import "dart:ffi" show Abi;

import "package:amped_updates/src/install_target.dart";
import "package:amped_updates/src/update_info.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  Future<InstallTarget?> detect(
    Abi abi,
    String executable, {
    Map<String, String> environment = const {},
    Set<String> files = const {},
    bool rpm = false,
  }) => InstallTarget.detect(
    abi: abi,
    executable: executable,
    environment: environment,
    exists: files.contains,
    succeeds: (_, _) async => rpm,
  );

  test("tells the ways of installing apart", () async {
    Future<InstallKind?> kind(Future<InstallTarget?> target) async =>
        (await target)?.kind;

    expect(
      await kind(
        detect(
          Abi.macosArm64,
          "/Applications/Amped.app/Contents/MacOS/amped",
        ),
      ),
      InstallKind.macDiskImage,
    );
    expect(
      await kind(
        detect(
          Abi.windowsX64,
          r"C:\Amped\amped.exe",
          files: {r"C:\Amped\unins000.exe"},
        ),
      ),
      InstallKind.windowsSetup,
    );
    expect(
      await kind(
        detect(
          Abi.linuxX64,
          "/app/amped/amped",
          environment: {"FLATPAK_ID": "com.ampedplayer.amped"},
        ),
      ),
      InstallKind.flatpak,
    );
    expect(
      await kind(
        detect(
          Abi.linuxX64,
          "/tmp/.mount_Amped/usr/bin/amped",
          environment: {
            "APPIMAGE": "/home/me/Amped.AppImage",
            "APPDIR": "/tmp/.mount_Amped",
          },
        ),
      ),
      InstallKind.appImage,
    );
    expect(
      await kind(
        detect(
          Abi.linuxX64,
          "/opt/amped/amped",
          files: {"/var/lib/dpkg/info/amped.list"},
          rpm: true,
        ),
      ),
      InstallKind.deb,
    );
    expect(
      await kind(detect(Abi.linuxArm64, "/opt/amped/amped", rpm: true)),
      InstallKind.rpm,
    );
  });

  test("knows no way to update other installs", () async {
    expect(await detect(Abi.windowsX64, r"C:\Amped\amped.exe"), isNull);
    expect(await detect(Abi.linuxX64, "/opt/amped/amped"), isNull);
    expect(await detect(Abi.linuxX64, "/usr/lib/amped/amped"), isNull);
    expect(await detect(Abi.iosArm64, "/Amped"), isNull);
    // Started from some other app's AppImage.
    expect(
      await detect(
        Abi.linuxX64,
        "/home/me/amped/amped",
        environment: {
          "APPIMAGE": "/home/me/Terminal.AppImage",
          "APPDIR": "/tmp/.mount_Terminal",
        },
      ),
      isNull,
    );
  });

  test("picks each install's file out of a release", () {
    final release = UpdateInfo(
      version: "0.1.5",
      assets: [
        for (final name in [
          "amped-0.1.5-1.aarch64.rpm",
          "amped-0.1.5-1.x86_64.rpm",
          "Amped-0.1.5-aarch64.AppImage",
          "Amped-0.1.5-aarch64.flatpak",
          "Amped-0.1.5-android-universal.apk",
          "Amped-0.1.5-macos-arm64.dmg",
          "Amped-0.1.5-macos-universal.dmg",
          "Amped-0.1.5-source.tar.gz",
          "Amped-0.1.5-windows-arm64-setup.exe",
          "Amped-0.1.5-windows-x64-setup.exe",
          "Amped-0.1.5-x86_64.AppImage",
          "Amped-0.1.5-x86_64.flatpak",
          "amped_0.1.5-1_amd64.deb",
          "amped_0.1.5-1_arm64.deb",
        ])
          (
            name: name,
            url: Uri.parse("https://example.com/$name"),
            size: 1,
            sha256: "",
          ),
      ],
    );
    String? pick(InstallKind kind, {required bool arm}) =>
        InstallTarget(kind, arm: arm).assetFor(release)?.name;

    expect(
      [
        for (final kind in InstallKind.values) pick(kind, arm: false),
      ],
      [
        "Amped-0.1.5-macos-universal.dmg",
        "Amped-0.1.5-windows-x64-setup.exe",
        "amped_0.1.5-1_amd64.deb",
        "amped-0.1.5-1.x86_64.rpm",
        "Amped-0.1.5-x86_64.AppImage",
        "Amped-0.1.5-x86_64.flatpak",
        "Amped-0.1.5-android-universal.apk",
      ],
    );
    expect(
      [
        for (final kind in InstallKind.values) pick(kind, arm: true),
      ],
      [
        "Amped-0.1.5-macos-arm64.dmg",
        "Amped-0.1.5-windows-arm64-setup.exe",
        "amped_0.1.5-1_arm64.deb",
        "amped-0.1.5-1.aarch64.rpm",
        "Amped-0.1.5-aarch64.AppImage",
        "Amped-0.1.5-aarch64.flatpak",
        "Amped-0.1.5-android-universal.apk",
      ],
    );
  });
}
