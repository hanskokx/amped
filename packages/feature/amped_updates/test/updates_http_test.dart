import "dart:convert";
import "dart:ffi" show Abi;
import "dart:io";

import "package:amped_updates/amped_updates.dart";
import "package:amped_updates/src/install_target.dart";
import "package:amped_updates/src/update_downloader.dart";
import "package:amped_updates/src/update_info.dart";
import "package:crypto/crypto.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late HttpServer http;
  late int status;
  late String body;

  setUp(() async {
    status = 200;
    body = "";
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) async {
      request.response
        ..statusCode = status
        ..write(body);
      await request.response.close();
    });
  });
  tearDown(() => http.close(force: true));

  Uri url() => Uri.parse("http://127.0.0.1:${http.port}/release.json");

  group("UpdateChecker over HTTP", () {
    test("announces a newer release from a server once", () async {
      body = jsonEncode({"version": "2.0.0", "buildNumber": 5, "notes": "N"});
      final checker = UpdateChecker(
        releaseUrl: url(),
        interval: const Duration(hours: 1),
        currentVersion: "1.0.0",
        platform: "linux",
      );
      addTearDown(checker.dispose);
      final seen = <UpdateInfo>[];
      checker.updates.listen(seen.add);
      await checker.check();
      await checker.check();
      await Future<void>.delayed(Duration.zero);
      expect(seen.single.version, "2.0.0");
    });

    test("a server error or a bad body is left for the next check", () async {
      final checker = UpdateChecker(
        releaseUrl: url(),
        interval: const Duration(hours: 1),
        currentVersion: "1.0.0",
        platform: "linux",
      );
      addTearDown(checker.dispose);
      final seen = <UpdateInfo>[];
      checker.updates.listen(seen.add);
      status = 500;
      await checker.check();
      status = 200;
      body = "not json";
      await checker.check();
      body = "[]";
      await checker.check();
      body = jsonEncode({"version": "1.0.0"});
      await checker.check();
      expect(seen, isEmpty);
    });

    test("start checks at once and every interval until stopped", () async {
      body = jsonEncode({"version": "3.0.0"});
      final checker = UpdateChecker(
        releaseUrl: url(),
        interval: const Duration(milliseconds: 30),
        currentVersion: "1.0.0",
        platform: "macos",
        fetch: (u) async => body,
      );
      final seen = <UpdateInfo>[];
      checker.updates.listen(seen.add);
      checker.start();
      checker.start();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      checker.stop();
      checker.stop();
      expect(seen, hasLength(1));
      checker.dispose();
      await checker.check();
    });
  });

  group("UpdateDownloader over HTTP", () {
    test("downloads the file from a server and checks it", () async {
      const content = "installer bytes";
      final bytes = utf8.encode(content);
      body = content;
      final folder = Directory.systemTemp.createTempSync("amped_dl");
      addTearDown(() => folder.deleteSync(recursive: true));
      final address = "http://127.0.0.1:${http.port}/";
      final asset = (
        name: "Amped.deb",
        url: Uri.parse("${address}Amped.deb"),
        size: bytes.length,
        sha256: "${sha256.convert(bytes)}",
      );
      final downloader = UpdateDownloader(source: address);
      final file = await downloader.download(asset, folder);
      expect(file.readAsStringSync(), content);
      status = 404;
      final other = Directory.systemTemp.createTempSync("amped_dl2");
      addTearDown(() => other.deleteSync(recursive: true));
      await expectLater(
        downloader.download(asset, other),
        throwsA(isA<HttpException>()),
      );
      expect(other.listSync(), isEmpty);
    });

    test(
      "a differing file under the name is kept and the copy numbered",
      () async {
        const content = "right";
        final bytes = utf8.encode(content);
        final folder = Directory.systemTemp.createTempSync("amped_dl3");
        addTearDown(() => folder.deleteSync(recursive: true));
        File("${folder.path}/a.dmg").writeAsStringSync("different");
        final asset = (
          name: "a.dmg",
          url: Uri.parse("https://x/a.dmg"),
          size: bytes.length,
          sha256: "${sha256.convert(bytes)}",
        );
        final file = await UpdateDownloader(
          source: "https://x/",
          open: (_) async => Stream.value(bytes),
        ).download(asset, folder);
        expect(file.path, endsWith("a (1).dmg"));
        expect(File("${folder.path}/a.dmg").readAsStringSync(), "different");
      },
    );
  });

  group("InstallTarget", () {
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
      succeeds: (c, a) async => rpm,
    );

    test("macOS and Windows installs are told by their layout", () async {
      expect(
        (await detect(
          Abi.macosArm64,
          "/Applications/Amped.app/Contents/MacOS/amped",
        ))!.kind,
        InstallKind.macDiskImage,
      );
      expect(await detect(Abi.macosX64, "/tmp/amped"), isNull);
      expect(
        (await detect(
          Abi.windowsX64,
          r"C:\Amped\amped.exe",
          files: {r"C:\Amped\unins000.exe"},
        ))!.kind,
        InstallKind.windowsSetup,
      );
      expect(await detect(Abi.windowsArm64, r"C:\Amped\amped.exe"), isNull);
    });

    test("Linux installs are Flatpak, AppImage, deb, rpm or none", () async {
      expect(
        (await detect(
          Abi.linuxX64,
          "/app/amped",
          environment: {"FLATPAK_ID": "com.ampedplayer.amped"},
        ))!.kind,
        InstallKind.flatpak,
      );
      expect(
        (await detect(
          Abi.linuxArm64,
          "/tmp/.mount/usr/amped",
          environment: {"APPIMAGE": "/x.AppImage", "APPDIR": "/tmp/.mount"},
        ))!.kind,
        InstallKind.appImage,
      );
      expect(
        (await detect(
          Abi.linuxX64,
          "/opt/amped/amped",
          files: {"/var/lib/dpkg/info/amped.list"},
        ))!.kind,
        InstallKind.deb,
      );
      expect(
        (await detect(Abi.linuxX64, "/opt/amped/amped", rpm: true))!.kind,
        InstallKind.rpm,
      );
      expect(await detect(Abi.linuxX64, "/opt/amped/amped"), isNull);
      expect(await detect(Abi.linuxX64, "/home/me/amped"), isNull);
      expect(await detect(Abi.androidArm64, "/x"), isNull);
    });

    test("each install picks the file made for it", () {
      UpdateAsset asset(String name) => (
        name: name,
        url: Uri.parse("https://x/$name"),
        size: 1,
        sha256: "0" * 64,
      );
      final release = UpdateInfo(
        version: "1.2.3",
        notes: "",
        assets: [
          asset("Amped-1.2.3-macos-arm64.dmg"),
          asset("Amped-1.2.3-macos-universal.dmg"),
          asset("Amped-1.2.3-windows-x64-setup.exe"),
          asset("Amped-1.2.3-windows-arm64-setup.exe"),
          asset("amped_1.2.3-1_amd64.deb"),
          asset("amped_1.2.3-1_arm64.deb"),
          asset("amped-1.2.3-1.x86_64.rpm"),
          asset("amped-1.2.3-1.aarch64.rpm"),
          asset("Amped-1.2.3-x86_64.AppImage"),
          asset("Amped-1.2.3-aarch64.flatpak"),
        ],
      );
      String? pick(InstallKind kind, {required bool arm}) =>
          InstallTarget(kind, arm: arm).assetFor(release)?.name;
      expect(
        pick(InstallKind.macDiskImage, arm: true),
        "Amped-1.2.3-macos-arm64.dmg",
      );
      expect(
        pick(InstallKind.macDiskImage, arm: false),
        "Amped-1.2.3-macos-universal.dmg",
      );
      expect(
        pick(InstallKind.windowsSetup, arm: false),
        "Amped-1.2.3-windows-x64-setup.exe",
      );
      expect(pick(InstallKind.deb, arm: true), "amped_1.2.3-1_arm64.deb");
      expect(pick(InstallKind.rpm, arm: true), "amped-1.2.3-1.aarch64.rpm");
      expect(
        pick(InstallKind.appImage, arm: false),
        "Amped-1.2.3-x86_64.AppImage",
      );
      expect(
        pick(InstallKind.flatpak, arm: true),
        "Amped-1.2.3-aarch64.flatpak",
      );
      expect(pick(InstallKind.flatpak, arm: false), isNull);
    });
  });

  group("UpdateInfo.parse", () {
    test("reads an app archive, keeping the newest stable release", () {
      final info = UpdateInfo.parse({
        "items": [
          {"platform": "linux", "version": "1.0.0+3", "channel": "stable"},
          {"platform": "linux", "version": "1.1.0+4"},
          {"platform": "linux", "version": "9.0.0", "channel": "beta"},
          {"platform": "macos", "version": "5.0.0"},
          "odd",
        ],
      }, platform: "linux");
      expect(info!.version, "1.1.0");
      expect(info.buildNumber, 4);
      expect(UpdateInfo.parse({"items": const []}, platform: "linux"), isNull);
      expect(UpdateInfo.parse("text", platform: "linux"), isNull);
      expect(UpdateInfo.parse({"version": 1}, platform: "linux"), isNull);
      expect(UpdateInfo.parse({"version": "+3"}, platform: "linux"), isNull);
    });

    test("notes come from whichever field a release uses", () {
      String notes(Map<String, Object?> json) => UpdateInfo.parse({
        "version": "1.0.0",
        ...json,
      }, platform: "linux")!.notes;
      expect(notes({"body": " Text "}), "Text");
      expect(notes({"notes": "http://page"}), "");
      expect(notes({"notes": "Words"}), "Words");
      expect(
        notes({
          "changes": [
            "a",
            {"message": "b"},
            {"body": "c"},
            4,
          ],
        }),
        "- a\n- b\n- c",
      );
      expect(
        notes({
          "data": [
            {"type": "fix", "message": "m"},
          ],
        }),
        "- m",
      );
      expect(
        notes({
          "summary": "Sum",
          "sections": [
            {
              "title": "Fixed",
              "items": ["x"],
            },
            "odd",
            {"items": 3},
          ],
        }),
        contains("Fixed"),
      );
    });

    test("the page, history and downloadable files are read", () {
      final info = UpdateInfo.parse({
        "version": "1.0.0",
        "notes": "https://example.com/release",
        "releases": [
          {"version": "0.9.0", "body": "Old\r\nnotes "},
          {"version": "0.8.0"},
        ],
        "assets": [
          {
            "name": "ok.dmg",
            "url": "https://x/ok.dmg",
            "size": 5,
            "sha256": "A" * 64,
          },
          {
            "name": "../bad.dmg",
            "url": "https://x/b",
            "size": 5,
            "sha256": "a" * 64,
          },
          {
            "name": "http.dmg",
            "url": "http://x/h",
            "size": 5,
            "sha256": "a" * 64,
          },
          {
            "name": "short.dmg",
            "url": "https://x/s",
            "size": 5,
            "sha256": "abc",
          },
          {
            "name": "zero.dmg",
            "url": "https://x/z",
            "size": 0,
            "sha256": "a" * 64,
          },
        ],
      }, platform: "linux")!;
      expect(info.downloadUrl, Uri.parse("https://example.com/release"));
      expect(info.history.single.notes, "Old\nnotes");
      expect(info.assets.single.name, "ok.dmg");
      expect(info.assets.single.sha256, "a" * 64);
    });

    test("notes keep the entries of the platform, without their tags", () {
      String notes(String platform, String body) => UpdateInfo.parse({
        "version": "1.0.0",
        "body": body,
      }, platform: platform)!.notes;
      const changelog =
          "\n"
          "- [desktop] A desktop entry.\n"
          "  Wrapped over a second line.\n"
          "- [mobile] A phone entry.\n"
          "  Wrapped as well.\n"
          "- [all] An entry for every platform.\n"
          "- [macos] [linux] An entry for two computers.\n"
          "- [web] An entry for the website.\n";
      expect(
        notes("macos", changelog),
        "- A desktop entry.\n"
        "  Wrapped over a second line.\n"
        "- An entry for every platform.\n"
        "- An entry for two computers.",
      );
      expect(
        notes("windows", changelog),
        "- A desktop entry.\n"
        "  Wrapped over a second line.\n"
        "- An entry for every platform.",
      );
    });

    test("notes keep the group headings of the platforms they keep", () {
      String notes(String platform, String body) => UpdateInfo.parse({
        "version": "1.0.0",
        "body": body,
      }, platform: platform)!.notes;
      // The Unreleased section of CHANGELOG.md, grouped by platform.
      const changelog =
          "\n"
          "### [all]\n"
          "\n"
          "- [all] An entry for every platform.\n"
          "\n"
          "### [ios]\n"
          "\n"
          "- [ios] A phone entry.\n"
          "\n"
          "### [macos]\n"
          "\n"
          "- [macos] A Mac entry.\n";
      expect(
        notes("macos", changelog),
        "### [all]\n"
        "\n"
        "- An entry for every platform.\n"
        "\n"
        "### [macos]\n"
        "\n"
        "- A Mac entry.",
      );
      expect(
        notes("windows", changelog),
        "### [all]\n"
        "\n"
        "- An entry for every platform.",
      );
    });

    test("notes keep untagged content and entries with an unknown tag", () {
      String notes(String platform, String body) => UpdateInfo.parse({
        "version": "1.0.0",
        "body": body,
      }, platform: platform)!.notes;
      // What GitHub's --generate-notes adds under a changelog body.
      const generated =
          "\n"
          "## What's Changed\n"
          "* **A change** in #123 by @someone\n"
          "\n"
          "- [mobile] A phone entry.\n";
      expect(
        notes("linux", generated),
        "## What's Changed\n* **A change** in #123 by @someone",
      );
      // A `[word]` that is not a platform tag keeps the entry, as it is.
      expect(
        notes("macos", "- [feat] An entry with a bracketed word."),
        "- [feat] An entry with a bracketed word.",
      );
    });

    test("history entries are filtered to the platform as well", () {
      final info = UpdateInfo.parse({
        "version": "1.0.0",
        "releases": [
          {
            "version": "0.9.0",
            "body":
                "- [mobile] An old phone entry.\n"
                "  With a continuation.\n"
                "- [linux] An old Linux entry.",
          },
        ],
      }, platform: "linux")!;
      expect(info.history.single.notes, "- An old Linux entry.");
    });
  });
}
