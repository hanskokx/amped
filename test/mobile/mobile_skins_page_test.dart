import "dart:io";

import "package:amped/src/mobile/mobile_services.dart";
import "package:amped/src/mobile/mobile_shell.dart";
import "package:amped/src/mobile/mobile_skins_page.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_skins/src/api/archive_skin_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "test_persistence.dart";

class _Skins extends ChangeNotifier implements SkinManager {
  _Skins() : active = _bundled;

  static const _bundled = SkinInfo(name: "Amped Classic", builtIn: true);
  static final _mine = SkinInfo(
    name: "My Skin",
    directory: Directory("/skins/mine"),
  );

  final List<String> calls = [];

  /// What an import throws, if anything.
  Exception? failure;

  @override
  SkinInfo active;

  @override
  List<SkinInfo> get sortedSkins => [_bundled, _mine];

  @override
  Future<bool> apply(SkinInfo info) async {
    calls.add("apply ${info.name}");
    active = info;
    notifyListeners();
    return true;
  }

  @override
  Future<void> remove(SkinInfo info) async => calls.add("remove ${info.name}");

  @override
  Future<SkinInfo> importArchive(
    Uint8List bytes, {
    String? name,
    String? fileName,
    Uri? source,
  }) async {
    calls.add("import $fileName");
    if (failure case final Exception error) throw error;
    return _mine;
  }

  @override
  void followShades(bool Function(SkinWindow window) isShaded) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A library with no skins, so no test goes to the network.
class _Library extends ArchiveSkinLibrary {
  @override
  Future<ArchiveSkinPage> browse({
    String query = "",
    SkinSort sort = SkinSort.popular,
    SkinKind kind = SkinKind.all,
    int offset = 0,
  }) async => const ArchiveSkinPage([], 0);
}

class _Credentials extends Fake implements RemoteCredentialStore {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late _Skins skins;
  late MobileShell shell;

  setUp(() async {
    if (Injector.instance.isRegistered<KeyValueStore>()) {
      await Injector.instance.unregister<KeyValueStore>();
    }
    Injector.instance.registerSingleton<KeyValueStore>(MemoryKeyValueStore());
    root = await Directory.systemTemp.createTemp("skins_page");
    final player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
    );
    MobileServices.register(
      player: player,
      sources: LibrarySourceManager(
        store: MemoryKeyValueStore(),
        local: MediaLibrary(),
        credentials: _Credentials(),
      ),
    );
    skins = _Skins();
    shell = MobileShell(
      player: player,
      skins: skins,
      localizations: await AppLocalizations.delegate.load(const Locale("en")),
      persistence: scratchPersistence(player),
    );
  });

  tearDown(() async {
    await root.delete(recursive: true);
  });

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      scaffoldMessengerKey: shell.messengerKey,
      home: MobileSkinsPage(shell: shell, library: _Library()),
    ),
  );

  testWidgets("lists the installed skins and marks the one in use", (
    tester,
  ) async {
    await pump(tester);
    expect(find.text("Amped Classic"), findsOneWidget);
    expect(find.text("My Skin"), findsOneWidget);
    // Only a skin of the user's own can be deleted.
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
  });

  testWidgets("a tap applies a skin", (tester) async {
    await pump(tester);
    await tester.tap(find.text("My Skin"));
    await tester.pump();
    expect(skins.calls, ["apply My Skin"]);
    await tester.pump();
  });

  testWidgets("the delete button removes a skin", (tester) async {
    await pump(tester);
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pump();
    expect(skins.calls, ["remove My Skin"]);
  });

  group("importing a skin file", () {
    const channel = MethodChannel("plugins.flutter.io/file_selector");
    Object? picked;

    setUp(() {
      picked = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (picked is Exception) throw picked! as Exception;
            return picked is List ? [(picked! as List).first] : picked;
          });
    });

    Future<void> import(WidgetTester tester) async {
      await pump(tester);
      await tester.tap(find.text(shell.localizations.mobileImportSkin));
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 500));
    }

    testWidgets("installs the file picked, by its own name", (tester) async {
      final file = File("${root.path}/Fancy.bin")
        ..writeAsBytesSync([0x50, 0x4B, 3, 4]);
      picked = [file.path];
      await import(tester);
      expect(skins.calls, ["import Fancy.wsz"]);
    });

    testWidgets("does nothing when none is picked", (tester) async {
      await import(tester);
      expect(skins.calls, isEmpty);
    });

    testWidgets("says a file that is no skin is none", (tester) async {
      picked = [
        (File("${root.path}/x.wsz")..writeAsBytesSync([1])).path,
      ];
      skins.failure = const FormatException();
      await import(tester);
      expect(find.text(shell.localizations.mobileNotASkin), findsOneWidget);
    });

    testWidgets("explains that a skin is for the desktop", (tester) async {
      picked = [
        (File("${root.path}/x.wal")..writeAsBytesSync([1])).path,
      ];
      skins.failure = const DesktopOnlySkinException();
      await import(tester);
      expect(
        find.text(shell.localizations.mobileSkinNeedsDesktopTitle),
        findsOneWidget,
      );
      await tester.tap(find.text(shell.localizations.ok));
      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets("says when it could not be read", (tester) async {
      picked = [
        (File("${root.path}/x.wsz")..writeAsBytesSync([1])).path,
      ];
      skins.failure = Exception("broken");
      await import(tester);
      expect(find.text(shell.localizations.mobileImportFailed), findsOneWidget);
    });
  });

  testWidgets("the online tab hides the import button", (tester) async {
    await pump(tester);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    await tester.tap(find.text(shell.localizations.skinsOnline));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(FloatingActionButton), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });
}
