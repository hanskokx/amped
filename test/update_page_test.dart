import "dart:convert";
import "dart:io";

import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/dialogs/update_page.dart";
import "package:amped/src/updates/app_updates.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_update_checker/amped_update_checker.dart";
import "package:crypto/crypto.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  const compare = "https://github.com/hanskokx/amped/compare/v0.1.1...v0.1.2";

  const content = "the installer";
  final bytes = utf8.encode(content);
  UpdateAsset asset(String name) => (
    name: name,
    url: Uri.parse("${AppUpdates.releaseFiles}v0.1.2/$name"),
    size: bytes.length,
    sha256: "${sha256.convert(bytes)}",
  );
  final installable = UpdateInfo(
    version: "0.1.2",
    notes: "Newest.",
    assets: [asset("Amped-0.1.2-macos-arm64.dmg")],
  );

  late Directory downloads;
  late List<Uri> launched;
  late List<UpdateInfo> announced;
  var requests = 0;
  var offline = false;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    downloads = Directory.systemTemp.createTempSync("amped_update");
    launched = [];
    announced = [];
    requests = 0;
    offline = false;
  });
  tearDown(() => downloads.deleteSync(recursive: true));

  /// Updates for a Mac, or for an install Amped can't update ([target]
  /// null), that download from memory into [downloads].
  Future<AppUpdates> updatesFor({
    InstallTarget? target = const InstallTarget(
      InstallKind.macDiskImage,
      arm: true,
    ),
  }) async {
    final updates = AppUpdates(
      checker: UpdateChecker(
        releaseUrl: AppUpdates.website,
        interval: const Duration(hours: 1),
        currentVersion: "0.1.1",
        platform: "macos",
        fetch: (_) async => "{}",
      ),
      announce: announced.add,
      downloader: UpdateDownloader(
        source: AppUpdates.releaseFiles,
        open: (_) async {
          requests++;
          if (offline) throw const SocketException("offline");
          return Stream.value(bytes);
        },
      ),
      detect: () async => target,
      downloads: () async => downloads,
      launch: (url) async {
        launched.add(url);
        return true;
      },
    );
    addTearDown(updates.dispose);
    await updates.start();
    return updates;
  }

  Future<List<Uri>> pump(
    WidgetTester tester,
    UpdateInfo release, {
    AppUpdates? updates,
    VoidCallback? onClose,
  }) async {
    final opened = <Uri>[];
    final shown = updates ?? (await tester.runAsync(updatesFor))!;
    if (shown.release == null) await shown.found(release);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: UpdatePage(
            updates: shown,
            onClose: onClose ?? () {},
            onOpenLink: opened.add,
          ),
        ),
      ),
    );
    return opened;
  }

  File downloaded() => File("${downloads.path}/Amped-0.1.2-macos-arm64.dmg");

  test("only notifying downloads nothing", () async {
    final updates = await updatesFor();

    await updates.found(installable);

    expect(updates.mode, UpdateMode.notify);
    expect(announced, [installable]);
    expect(requests, 0);
    expect(launched, isEmpty);
  });

  test("automatic updating downloads, announces and opens once", () async {
    SharedPreferences.setMockInitialValues({"amped.update_mode": "automatic"});
    final first = await updatesFor();
    await first.found(installable);

    expect(downloaded().readAsStringSync(), content);
    expect(announced, [installable]);
    expect(launched, [Uri.file(downloaded().path)]);

    // The next start finds the same release, not yet installed.
    final second = await updatesFor();
    await second.found(installable);

    expect(second.download, UpdateDownload.done);
    expect(requests, 1);
    expect(launched, hasLength(1));
  });

  test("a failed download is announced, and nothing opens", () async {
    SharedPreferences.setMockInitialValues({"amped.update_mode": "automatic"});
    offline = true;
    final updates = await updatesFor();

    await updates.found(installable);

    expect(updates.download, UpdateDownload.failed);
    expect(announced, [installable]);
    expect(launched, isEmpty);
  });

  test("an AppImage shows its folder instead of running", () async {
    final updates = await updatesFor(
      target: const InstallTarget(InstallKind.appImage, arm: false),
    );
    await updates.found(
      UpdateInfo(
        version: "0.1.2",
        assets: [asset("Amped-0.1.2-x86_64.AppImage")],
      ),
    );

    await updates.fetch();
    await updates.openDownload();

    expect(launched, [Uri.directory(downloads.path)]);
  });

  test("the mode is remembered, and off announces nothing", () async {
    await (await updatesFor()).setMode(UpdateMode.off);

    final updates = await updatesFor();
    await updates.found(installable);

    expect(updates.mode, UpdateMode.off);
    expect(announced, isEmpty);
  });

  testWidgets("downloads and opens the installer when asked", (tester) async {
    final updates = (await tester.runAsync(updatesFor))!;
    await pump(tester, installable, updates: updates);

    await tester.runAsync(() async {
      await tester.tap(find.text("Download and install"));
      while (launched.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump();

    expect(downloaded().existsSync(), isTrue);
    expect(find.text("Open installer"), findsOneWidget);
    expect(find.textContaining("drag the new version"), findsOneWidget);
  });

  testWidgets("an install Amped can't update goes to the website", (
    tester,
  ) async {
    var closed = false;
    final updates = (await tester.runAsync(() => updatesFor(target: null)))!;
    await pump(
      tester,
      installable,
      updates: updates,
      onClose: () => closed = true,
    );

    expect(find.text("Download and install"), findsNothing);
    await tester.tap(find.text("Go to downloads"));

    expect(launched, [AppUpdates.website]);
    expect(closed, isTrue);
  });

  test("the window has a fixed size", () {
    expect(AmpedDialog.update.resizable, isFalse);
    expect(AmpedDialog.update.size, const Size(620, 520));
  });

  testWidgets("shows every version's notes, newest first, under its number", (
    tester,
  ) async {
    await pump(
      tester,
      const UpdateInfo(
        version: "0.1.2",
        notes: "Newest.",
        history: [(version: "0.1.1", notes: "Older.")],
      ),
    );

    final tops = [
      for (final text in ["Amped 0.1.2", "Newest.", "Amped 0.1.1", "Older."])
        tester.getTopLeft(find.text(text, findRichText: true)).dy,
    ];
    expect(tops, orderedEquals([...tops]..sort()));
  });

  testWidgets("renders the Markdown of the notes", (tester) async {
    await pump(
      tester,
      const UpdateInfo(
        version: "0.1.2",
        notes:
            "<!-- hidden -->\n## Changes\n\n- A **bold** word,\n  wrapped, and "
            "`code`.\n- Press <kbd>Tab</kbd>.\n  - Nested.",
      ),
    );

    for (final text in [
      "Changes",
      "A bold word, wrapped, and code.",
      "Press Tab.",
      "Nested.",
    ]) {
      expect(find.text(text, findRichText: true), findsOneWidget);
    }
    expect(find.text("•"), findsNWidgets(3));
    expect(find.textContaining("hidden", findRichText: true), findsNothing);
  });

  testWidgets("copied notes keep their lines", (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == "Clipboard.setData") {
          copied = (call.arguments as Map)["text"] as String;
        }
        return null;
      },
    );
    await pump(tester, const UpdateInfo(version: "0.1.2", notes: "- A\n- B"));

    // Each level of selectable text signs up a frame after its parent.
    await tester.pumpAndSettle();
    final region = tester.state<SelectionAreaState>(find.byType(SelectionArea));
    region.selectableRegion.selectAll(SelectionChangedCause.keyboard);
    await tester.pump();
    Actions.invoke(
      tester.element(find.text("A", findRichText: true)),
      CopySelectionTextIntent.copy,
    );
    await tester.pump();

    expect(copied, "A\nB\n");
  });

  testWidgets("a named link opens its address", (tester) async {
    final opened = await pump(
      tester,
      const UpdateInfo(version: "0.1.2", notes: "[**the changes**]($compare)"),
    );

    final text = find.text("the changes", findRichText: true);
    await tester.tapAt(tester.getTopLeft(text) + const Offset(20, 8));
    await tester.pump(const Duration(seconds: 1));

    expect(opened, [Uri.parse(compare)]);
  });

  testWidgets("a web address in the notes opens when clicked", (tester) async {
    final opened = await pump(
      tester,
      const UpdateInfo(version: "0.1.2", notes: "$compare."),
    );

    // The text starts with the address; the full stop is not part of it.
    final text = find.text("$compare.", findRichText: true);
    await tester.tapAt(tester.getTopLeft(text) + const Offset(20, 8));
    await tester.pump(const Duration(seconds: 1));

    expect(opened, [Uri.parse(compare)]);
  });
}
