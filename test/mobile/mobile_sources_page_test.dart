import "dart:io";

import "package:amped/src/mobile/device_bridge.dart";
import "package:amped/src/mobile/device_music.dart";
import "package:amped/src/mobile/mobile_sources_page.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "mobile_harness.dart";

class _Bridge extends DeviceBridge {
  int settings = 0;
  bool allowed = false;

  @override
  Future<void> openSettings() async => settings++;

  @override
  Future<bool> musicAccess() async => allowed;

  @override
  Future<List<Map<String, Object?>>> musicSongs() async => const [];
}

void main() {
  late _Bridge bridge;
  late MobileHarness h;

  setUp(() => bridge = _Bridge());

  Future<void> show(WidgetTester tester, DeviceMusic music) async {
    h = (await tester.runAsync(
      () => MobileHarness.start(bridge: bridge, music: music),
    ))!;
    addTearDown(() => tester.runAsync(h.stop));
    await tester.pumpWidget(h.app(MobileSourcesPage(shell: h.shell)));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets("the Music library asks for access when it has none", (
    tester,
  ) async {
    final music = MusicAppLibrary(bridge, exportFolder: () async => "/tmp");
    await show(tester, music);
    final text = h.shell.localizations;
    expect(find.text(text.mobileMusicLibrary), findsOneWidget);
    expect(find.text(text.mobileAllowMusic), findsOneWidget);
    await tester.tap(find.text(text.mobileMusicLibrary));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    // Still refused: the settings are where it is allowed.
    expect(music.allowed, isFalse);
    expect(bridge.settings, 1);
  });

  testWidgets("the Music library, once allowed, opens the settings", (
    tester,
  ) async {
    bridge.allowed = true;
    final music = MusicAppLibrary(bridge, exportFolder: () async => "/tmp");
    await tester.runAsync(music.load);
    await show(tester, music);
    final text = h.shell.localizations;
    expect(find.text(text.mobileMusicLibraryHint), findsOneWidget);
    await tester.tap(find.text(text.mobileMusicLibrary));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pump();
    expect(bridge.settings, 2);
  });

  testWidgets("a folder is removed once it is confirmed", (tester) async {
    final dir = Directory.systemTemp.createTempSync("sources_page");
    addTearDown(() => dir.deleteSync(recursive: true));
    final music = FolderMusic(
      bridge,
      store: MemoryKeyValueStore(),
      library: MediaLibrary(readTags: (files) async => const []),
    );
    await tester.runAsync(() => music.add(dir.path));
    await show(tester, music);
    final text = h.shell.localizations;
    expect(find.text(dir.path), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text.cancel));
    await tester.pumpAndSettle();
    expect(music.folders, [dir.path]);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey("source-remove-confirm")));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(music.folders, isEmpty);
  });

  testWidgets("a folder can be the first source added", (tester) async {
    final music = FolderMusic(
      bridge,
      store: MemoryKeyValueStore(),
      library: MediaLibrary(readTags: (files) async => const []),
    );
    h = (await tester.runAsync(
      () => MobileHarness.start(bridge: bridge, music: music),
    ))!;
    addTearDown(() => tester.runAsync(h.stop));
    // As the empty Media Library opens it.
    await tester.pumpWidget(
      h.app(MobileSourcesPage(shell: h.shell, adding: true)),
    );
    await tester.pumpAndSettle();

    expect(find.text(h.shell.localizations.mobileFolderSource), findsOneWidget);
    // Android adds folders of videos through the folder's kind, so the
    // system's video-folder picker is not offered beside it.
    expect(find.text(h.shell.localizations.mobileVideoFolder), findsNothing);
  });
}
