import "dart:async";

import "package:amped/src/mobile/device_bridge.dart";
import "package:amped/src/mobile/mobile_library_view.dart";
import "package:amped/src/mobile/mobile_sources_page.dart";
import "package:amped/src/mobile/video_folders.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "mobile_harness.dart";

class _Bridge extends DeviceBridge {
  ({String id, String name})? picked;
  final Map<String, List<String>?> files = {};
  final List<String> forgotten = [];
  int reads = 0;
  bool pickFails = false;

  @override
  Future<({String id, String name})?> pickVideoFolder() async {
    if (pickFails) throw Exception("no bookmark");
    return picked;
  }

  @override
  Future<List<String>?> videoFolderFiles(
    String id,
    Iterable<String> extensions,
  ) async {
    reads++;
    return files[id];
  }

  @override
  Future<void> forgetVideoFolder(String id) async => forgotten.add(id);
}

void main() {
  late _Bridge bridge;
  late MemoryKeyValueStore store;
  late VideoFolders videos;

  setUp(() {
    bridge = _Bridge();
    store = MemoryKeyValueStore();
    videos = VideoFolders(bridge, store: store);
  });

  Iterable<String> titles(VideoFolder folder) => [
    for (final track in folder.library.tracks) track.title!,
  ];

  test("a picked folder lists its videos by name and is kept", () async {
    bridge
      ..picked = (id: "content://tree/a", name: "Movies")
      ..files["content://tree/a"] = [
        "content://tree/a/document/2#Zoo%20day.mp4",
        "content://tree/a/document/1#apple.mkv",
      ];

    expect(await videos.add(), isTrue);
    expect(videos.folders.single.name, "Movies");
    expect(titles(videos.folders.single), ["apple", "Zoo day"]);

    final again = VideoFolders(bridge, store: store);
    await again.load();
    expect(again.folders.single.id, "content://tree/a");
    expect(titles(again.folders.single), hasLength(2));
  });

  test("several folders, and the same one only once", () async {
    bridge
      ..files.addAll({
        "/a": ["/a/one.mp4"],
        "/b": ["/b/two.mp4"],
      })
      ..picked = (id: "/a", name: "a");
    await videos.add();
    await videos.add();
    bridge.picked = (id: "/b", name: "b");
    await videos.add();
    expect([for (final f in videos.folders) f.id], ["/a", "/b"]);
  });

  test("a folder that can't be added is said so", () async {
    var said = 0;
    videos.onAddFailed = () => said++;
    expect(await videos.add(), isFalse);
    expect(said, 0);
    bridge.pickFails = true;
    expect(await videos.add(), isFalse);
    expect(said, 1);
  });

  test("a second rescan joins the one running", () async {
    var after = 0;
    videos.onRescanned = () async => after++;
    bridge
      ..picked = (id: "/a", name: "a")
      ..files["/a"] = [];
    await videos.add();
    bridge.reads = 0;

    await Future.wait([videos.rescan(), videos.rescan()]);
    expect(bridge.reads, 1);
    expect(after, 1);

    await videos.rescan();
    expect(bridge.reads, 2);
  });

  test("none picked adds nothing", () async {
    expect(await videos.add(), isFalse);
    expect(videos.folders, isEmpty);
  });

  test("a folder that can't be reached is kept, with nothing in it", () async {
    bridge
      ..picked = (id: "/a", name: "a")
      ..files["/a"] = ["/a/one.mp4"];
    await videos.add();
    bridge.files["/a"] = null;

    await videos.rescan();

    expect(videos.folders.single.reachable, isFalse);
    expect(videos.folders.single.library.tracks, isEmpty);
  });

  test("a removed folder is given back to the system", () async {
    bridge
      ..picked = (id: "/a", name: "a")
      ..files["/a"] = [];
    await videos.add();

    await videos.remove("/a");

    expect(videos.folders, isEmpty);
    expect(bridge.forgotten, ["/a"]);
    expect(store.getStringList("amped.video_folders"), isEmpty);
  });

  testWidgets("the Media Library lists each under Videos", (tester) async {
    bridge
      ..picked = (id: "/a", name: "Films")
      ..files["/a"] = ["/a/one.mp4"];
    final h = (await tester.runAsync(
      () => MobileHarness.start(bridge: bridge),
    ))!;
    addTearDown(() => tester.runAsync(h.stop));
    await tester.runAsync(h.shell.videoFolders.add);

    final section = mobileSections(
      h.shell,
    ).singleWhere((s) => s.id == videosSectionId);
    expect(section.kind, LibrarySourceKind.videos);
    expect(section.sources.single.label, "Films");
    // A list of videos, with no artists or albums to pick from.
    expect(section.sources.single.plainVideos, isTrue);
    expect(section.sources.single.library!.tracks.single.path, "/a/one.mp4");

    await tester.pumpWidget(h.app(MobileSourcesPage(shell: h.shell)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text("Films"), findsOneWidget);
  });

  testWidgets("a listed folder is refreshed and removed from its menu", (
    tester,
  ) async {
    bridge
      ..picked = (id: "/a", name: "Films")
      ..files["/a"] = ["/a/one.mp4"];
    final h = (await tester.runAsync(
      () => MobileHarness.start(bridge: bridge),
    ))!;
    addTearDown(() => tester.runAsync(h.stop));
    final text = h.shell.localizations;
    Future<void> wait() async {
      await tester.runAsync(pumpEventQueue);
      await tester.pump(const Duration(seconds: 1));
    }

    await tester.runAsync(h.shell.videoFolders.add);
    await tester.pumpWidget(
      h.app(Scaffold(body: MobileLibraryView(shell: h.shell))),
    );
    await wait();
    await tester.tap(find.text("Videos"));
    await wait();

    Future<void> choose(String label) async {
      await tester.tap(find.byIcon(Icons.more_horiz).first);
      await wait();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text(label));
      await wait();
    }

    bridge.reads = 0;
    await choose(text.mlMenuRefreshSource);
    expect(bridge.reads, 1);

    await choose(text.libraryRemoveSource);
    await tester.tap(find.text(text.libraryRemoveSource).last);
    await wait();
    expect(h.shell.videoFolders.folders, isEmpty);
  });

  testWidgets("the sources page adds a folder and takes it away", (
    tester,
  ) async {
    bridge
      ..picked = (id: "/a", name: "Films")
      ..files["/a"] = [];
    final h = (await tester.runAsync(
      () => MobileHarness.start(bridge: bridge),
    ))!;
    addTearDown(() => tester.runAsync(h.stop));
    final text = h.shell.localizations;
    Future<void> wait() async {
      await tester.runAsync(pumpEventQueue);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(h.app(const SizedBox()));
    unawaited(
      h.shell.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => MobileSourcesPage(shell: h.shell, adding: true),
        ),
      ),
    );
    await wait();
    await tester.tap(find.text(text.mobileVideoFolder));
    await wait();
    expect(h.shell.videoFolders.folders, hasLength(1));
    // A page that is only for adding closes once it has one.
    expect(find.byType(MobileSourcesPage), findsNothing);
  });

  testWidgets("a listed folder is taken away on the sources page", (
    tester,
  ) async {
    bridge
      ..picked = (id: "/a", name: "Films")
      ..files["/a"] = [];
    final h = (await tester.runAsync(
      () => MobileHarness.start(bridge: bridge),
    ))!;
    addTearDown(() => tester.runAsync(h.stop));
    final text = h.shell.localizations;
    Future<void> wait() async {
      await tester.runAsync(pumpEventQueue);
      await tester.pumpAndSettle();
    }

    await tester.runAsync(h.shell.videoFolders.add);
    await tester.pumpWidget(h.app(MobileSourcesPage(shell: h.shell)));
    await wait();
    await tester.tap(find.byIcon(Icons.delete_outline));
    await wait();
    await tester.tap(find.text(text.libraryRemoveSource).last);
    await wait();
    expect(h.shell.videoFolders.folders, isEmpty);
  });

  testWidgets("a folder added while the library shows is listed", (
    tester,
  ) async {
    bridge
      ..picked = (id: "/a", name: "Films")
      ..files["/a"] = ["/a/one.mp4"];
    final h = (await tester.runAsync(
      () => MobileHarness.start(bridge: bridge),
    ))!;
    addTearDown(() => tester.runAsync(h.stop));
    await tester.pumpWidget(
      h.app(Scaffold(body: MobileLibraryView(shell: h.shell))),
    );
    await tester.pump(const Duration(seconds: 1));
    final empty = find.text(h.shell.localizations.mobileAddMediaSource);
    expect(empty, findsOneWidget);

    await tester.runAsync(h.shell.videoFolders.add);
    await tester.pump(const Duration(seconds: 1));

    expect(empty, findsNothing);
  });
}
