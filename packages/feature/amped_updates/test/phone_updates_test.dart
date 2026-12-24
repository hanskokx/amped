import "dart:convert";
import "dart:ffi" show Abi;
import "dart:io";

import "package:amped_storage/amped_storage.dart";
import "package:amped_updates/amped_updates.dart";
import "package:amped_updates/src/update_downloader.dart";
import "package:crypto/crypto.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  const release = UpdateInfo(
    version: "0.7.0",
    assets: [],
  );

  test("an Android phone updates from the release's APK", () async {
    final target = await InstallTarget.detect(
      abi: Abi.androidArm64,
      executable: "/system/bin/app_process64",
    );

    expect(target?.kind, InstallKind.androidApk);
    final apk = (
      name: "Amped-0.7.0-android-universal.apk",
      url: Uri.parse("${UpdatesApi.releaseFiles}v0.7.0/a.apk"),
      size: 1,
      sha256: "0" * 64,
    );
    expect(
      target!.assetFor(UpdateInfo(version: "0.7.0", assets: [apk])),
      apk,
    );
    expect(target.assetFor(release), isNull);
  });

  test("an iPhone can't install one itself", () async {
    expect(
      await InstallTarget.detect(abi: Abi.iosArm64, executable: "/Amped"),
      isNull,
    );
  });

  test("a phone's notes are the phone's", () {
    const body =
        "- [all] Everyone.\n- [mobile] Phones.\n"
        "- [desktop] Computers.\n- [ios] iPhones.\n- [android] Androids.";
    String notes(String platform) => UpdateInfo.parse(
      {"version": "1.0.0", "body": body},
      platform: platform,
    )!.notes;

    expect(notes("android"), "- Everyone.\n- Phones.\n- Androids.");
    expect(notes("ios"), "- Everyone.\n- Phones.\n- iPhones.");
    expect(notes("macos"), "- Everyone.\n- Computers.");
  });

  test("a downloaded APK is handed to the installer, not opened", () async {
    final folder = Directory.systemTemp.createTempSync("phone_update");
    addTearDown(() => folder.deleteSync(recursive: true));
    final bytes = utf8.encode("apk");
    final installed = <String>[];
    final launched = <Uri>[];
    final updates = UpdatesBloc(
      checker: UpdateChecker(
        releaseUrl: UpdatesApi.website,
        interval: const Duration(hours: 1),
        currentVersion: "0.6.0",
        platform: "android",
        fetch: (_) async => "{}",
      ),
      api: UpdatesApi(
        downloader: UpdateDownloader(
          source: UpdatesApi.releaseFiles,
          open: (_) async => Stream.value(bytes),
        ),
        detect: () =>
            InstallTarget.detect(abi: Abi.androidArm64, executable: "x"),
        downloads: () async => folder,
        launch: (url) async {
          launched.add(url);
          return true;
        },
        install: (file) async {
          installed.add(file.uri.pathSegments.last);
          // As when Android isn't yet allowed to.
          return false;
        },
      ),
      store: MemoryKeyValueStore(),
      announce: (_) {},
    );
    addTearDown(updates.close);
    updates
      ..add(const UpdatesStarted())
      ..add(
        UpdatesReleaseFound(
          UpdateInfo(
            version: "0.7.0",
            assets: [
              (
                name: "Amped-0.7.0-android-universal.apk",
                url: Uri.parse("${UpdatesApi.releaseFiles}v0.7.0/a.apk"),
                size: bytes.length,
                sha256: "${sha256.convert(bytes)}",
              ),
            ],
          ),
        ),
      )
      ..add(const UpdatesInstallRequested());
    for (var i = 0; i < 300 && installed.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    expect(installed, ["Amped-0.7.0-android-universal.apk"]);
    expect(launched, isEmpty);
  });
}
