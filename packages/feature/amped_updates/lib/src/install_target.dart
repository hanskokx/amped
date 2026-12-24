import "dart:ffi" show Abi;
import "dart:io";

import "update_info.dart";

/// How the running app was installed, which says what updates it.
enum InstallKind {
  macDiskImage,
  windowsSetup,
  deb,
  rpm,
  appImage,
  flatpak,
  androidApk,
}

/// The running app's way of being installed and its processor: which of a
/// release's files updates it.
class InstallTarget {
  const InstallTarget(this.kind, {required this.arm});

  final InstallKind kind;

  /// Whether the app is an arm64 build, else an x64 one.
  final bool arm;

  /// How the running app was installed; null when none of a release's files
  /// would update it (built from source, unpacked by hand, another packager's
  /// build, an iPhone). Whether a store looks after the app is for the caller
  /// to know, before asking.
  static Future<InstallTarget?> detect({
    Abi? abi,
    String? executable,
    Map<String, String>? environment,
    bool Function(String path)? exists,
    Future<bool> Function(String command, List<String> arguments)? succeeds,
  }) async {
    final machine = abi ?? Abi.current();
    // The release's one APK runs on every processor.
    if (machine == Abi.androidArm64 ||
        machine == Abi.androidArm ||
        machine == Abi.androidX64 ||
        machine == Abi.androidIA32) {
      return const InstallTarget(InstallKind.androidApk, arm: true);
    }
    final arm =
        machine == Abi.macosArm64 ||
        machine == Abi.windowsArm64 ||
        machine == Abi.linuxArm64;
    if (!arm &&
        machine != Abi.macosX64 &&
        machine != Abi.windowsX64 &&
        machine != Abi.linuxX64) {
      return null;
    }
    final path = executable ?? Platform.resolvedExecutable;
    final variables = environment ?? Platform.environment;
    final has = exists ?? (String file) => File(file).existsSync();
    InstallTarget target(InstallKind kind) => InstallTarget(kind, arm: arm);

    if (machine == Abi.macosArm64 || machine == Abi.macosX64) {
      return path.contains(".app/Contents/MacOS/")
          ? target(InstallKind.macDiskImage)
          : null;
    }
    if (machine == Abi.windowsArm64 || machine == Abi.windowsX64) {
      // The installer leaves its uninstaller beside the app.
      final folder = path.substring(0, path.lastIndexOf(r"\") + 1);
      return has("${folder}unins000.exe")
          ? target(InstallKind.windowsSetup)
          : null;
    }
    if (variables["FLATPAK_ID"] == "com.ampedplayer.amped") {
      return target(InstallKind.flatpak);
    }
    // These are inherited by whatever an AppImage starts, so the app has to
    // be inside the one they name.
    final appDir = variables["APPDIR"];
    if (variables["APPIMAGE"] != null &&
        appDir != null &&
        appDir.isNotEmpty &&
        path.startsWith("$appDir/")) {
      return target(InstallKind.appImage);
    }
    // Where the .deb and the .rpm put it. Which of them did, the package
    // database says; neither, and it is someone else's package.
    if (!path.startsWith("/opt/amped/")) return null;
    if (has("/var/lib/dpkg/info/amped.list")) return target(InstallKind.deb);
    if (await (succeeds ?? _succeeds)("rpm", ["-qf", path])) {
      return target(InstallKind.rpm);
    }
    return null;
  }

  static Future<bool> _succeeds(String command, List<String> arguments) async {
    try {
      return (await Process.run(command, arguments)).exitCode == 0;
    } on ProcessException {
      return false;
    }
  }

  /// The file of [release] that updates this install; null when it has none.
  /// The names are those the release workflow gives them.
  UpdateAsset? assetFor(UpdateInfo release) {
    final version = RegExp.escape(release.version);
    final x86 = arm ? "aarch64" : "x86_64";
    final name = RegExp(switch (kind) {
      // Intel Macs take the universal image: there is no x64-only one.
      InstallKind.macDiskImage =>
        "^Amped-$version-macos-${arm ? "arm64" : "universal"}\\.dmg\$",
      InstallKind.windowsSetup =>
        "^Amped-$version-windows-${arm ? "arm64" : "x64"}-setup\\.exe\$",
      InstallKind.deb =>
        "^amped_$version-\\d+_${arm ? "arm64" : "amd64"}\\.deb\$",
      InstallKind.rpm => "^amped-$version-\\d+\\.$x86\\.rpm\$",
      InstallKind.appImage => "^Amped-$version-$x86\\.AppImage\$",
      InstallKind.flatpak => "^Amped-$version-$x86\\.flatpak\$",
      InstallKind.androidApk => "^Amped-$version-android-universal\\.apk\$",
    });
    for (final asset in release.assets) {
      if (name.hasMatch(asset.name)) return asset;
    }
    return null;
  }
}
