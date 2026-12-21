import "dart:convert";
import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_updates/amped_updates.dart";
import "package:amped_updates/src/generated/updates_localizations.dart";
import "package:amped_updates/src/install_target.dart";
import "package:amped_updates/src/update_downloader.dart";
import "package:amped_updates/src/update_info.dart";
import "package:crypto/crypto.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  const compare = "https://github.com/hanskokx/amped/compare/v0.1.1...v0.1.2";

  const content = "the installer";
  final bytes = utf8.encode(content);
  UpdateAsset asset(String name) => (
    name: name,
    url: Uri.parse("${UpdatesApi.releaseFiles}v0.1.2/$name"),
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
    downloads = Directory.systemTemp.createTempSync("amped_update");
    launched = [];
    announced = [];
    requests = 0;
    offline = false;
  });
  tearDown(() => downloads.deleteSync(recursive: true));

  /// Updates for a Mac, or for an install Amped can't update ([target]
  /// null), that download from memory into [downloads]. Settings are kept in
  /// [store].
  Future<UpdatesBloc> updatesFor({
    InstallTarget? target = const InstallTarget(
      InstallKind.macDiskImage,
      arm: true,
    ),
    KeyValueStore? store,
  }) async {
    final updates = UpdatesBloc(
      checker: UpdateChecker(
        releaseUrl: UpdatesApi.website,
        interval: const Duration(hours: 1),
        currentVersion: "0.1.1",
        platform: "macos",
        fetch: (_) async => "{}",
      ),
      api: UpdatesApi(
        downloader: UpdateDownloader(
          source: UpdatesApi.releaseFiles,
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
      ),
      store: store ?? MemoryKeyValueStore(),
      announce: announced.add,
    );
    addTearDown(updates.close);
    updates.add(const UpdatesStarted());
    await pumpEventQueue(times: 50);
    return updates;
  }

  /// Waits, in real time, until [done].
  Future<void> waitFor(bool Function() done) async {
    for (var i = 0; i < 500 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(done(), isTrue, reason: "timed out");
  }

  /// Tells [updates] about [release] and waits until it has dealt with it.
  Future<void> found(UpdatesBloc updates, UpdateInfo release) async {
    updates.add(UpdatesReleaseFound(release));
    await pumpEventQueue(times: 50);
  }

  Future<List<Uri>> pump(
    WidgetTester tester,
    UpdateInfo release, {
    UpdatesBloc? updates,
    VoidCallback? onClose,
  }) async {
    final opened = <Uri>[];
    final shown = updates ?? (await tester.runAsync(updatesFor))!;
    if (shown.state.release == null) {
      await tester.runAsync(() => found(shown, release));
    }
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          UpdatesLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: UpdatesFlow(
            bloc: shown,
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

    await found(updates, installable);

    expect(updates.state.mode, UpdateMode.notify);
    expect(announced, [installable]);
    expect(requests, 0);
    expect(launched, isEmpty);
  });

  test("automatic updating downloads, announces and opens once", () async {
    final store = MemoryKeyValueStore({"amped.update_mode": "automatic"});
    final first = await updatesFor(store: store);
    await found(first, installable);
    await waitFor(() => launched.isNotEmpty);

    expect(downloaded().readAsStringSync(), content);
    expect(announced, [installable]);
    expect(launched, [Uri.file(downloaded().path)]);

    // The next start finds the same release, not yet installed.
    final second = await updatesFor(store: store);
    await found(second, installable);
    await waitFor(() => second.state.download == UpdateDownload.done);
    await pumpEventQueue(times: 50);

    expect(requests, 1);
    expect(launched, hasLength(1));
  });

  test("a failed download is announced, and nothing opens", () async {
    final store = MemoryKeyValueStore({"amped.update_mode": "automatic"});
    offline = true;
    final updates = await updatesFor(store: store);

    await found(updates, installable);
    await waitFor(() => announced.isNotEmpty);

    expect(updates.state.download, UpdateDownload.failed);
    expect(announced, [installable]);
    expect(launched, isEmpty);
  });

  test("an AppImage shows its folder instead of running", () async {
    final updates = await updatesFor(
      target: const InstallTarget(InstallKind.appImage, arm: false),
    );
    await found(
      updates,
      UpdateInfo(
        version: "0.1.2",
        assets: [asset("Amped-0.1.2-x86_64.AppImage")],
      ),
    );

    updates.add(const UpdatesFetchRequested());
    await waitFor(() => updates.state.download == UpdateDownload.done);
    updates.add(const UpdatesOpenRequested());
    await waitFor(() => launched.isNotEmpty);

    expect(launched, [Uri.directory(downloads.path)]);
  });

  test("the mode is remembered, and off announces nothing", () async {
    final store = MemoryKeyValueStore();
    (await updatesFor(store: store)).add(
      const UpdatesModeChanged(UpdateMode.off),
    );
    await pumpEventQueue(times: 50);

    final updates = await updatesFor(store: store);
    await found(updates, installable);

    expect(updates.state.mode, UpdateMode.off);
    expect(announced, isEmpty);
  });

  testWidgets("the Buy Me a Coffee button opens the page", (tester) async {
    final opened = await pump(tester, installable);

    await tester.tap(find.byType(BuyMeACoffeeButton));

    expect(opened, [buyMeACoffeeUrl]);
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

    expect(launched, [UpdatesApi.website]);
    expect(closed, isTrue);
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
