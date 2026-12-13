import "dart:io";
import "dart:typed_data";

import "package:amped/src/mobile/mobile_services.dart";
import "package:amped/src/mobile/mobile_shell.dart";
import "package:amped/src/mobile/mobile_skins_page.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _Skins extends ChangeNotifier implements SkinManager {
  _Skins() : active = _bundled;

  static const _bundled = SkinInfo(name: "Amped Classic", builtIn: true);
  static final _mine = SkinInfo(
    name: "My Skin",
    directory: Directory("/skins/mine"),
  );

  final List<String> calls = [];

  @override
  SkinInfo active;

  @override
  List<SkinInfo> get sortedSkins => [_bundled, _mine];

  @override
  Future<void> apply(SkinInfo info) async {
    calls.add("apply ${info.name}");
    active = info;
    notifyListeners();
  }

  @override
  Future<void> remove(SkinInfo info) async => calls.add("remove ${info.name}");

  @override
  Future<SkinInfo> importArchive(
    Uint8List bytes, {
    String? name,
    String? fileName,
  }) async {
    calls.add("import $fileName");
    return _mine;
  }

  @override
  void followShades(bool Function(SkinWindow window) isShaded) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Credentials extends Fake implements RemoteCredentialStore {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late _Skins skins;
  late MobileShell shell;

  setUp(() async {
    if (injector.isRegistered<KeyValueStore>()) {
      await injector.unregister<KeyValueStore>();
    }
    injector.registerSingleton<KeyValueStore>(MemoryKeyValueStore());
    root = await Directory.systemTemp.createTemp("skins_page");
    final player = PlayerState(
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
    );
  });

  tearDown(() async {
    await root.delete(recursive: true);
  });

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      scaffoldMessengerKey: shell.messengerKey,
      home: MobileSkinsPage(shell: shell),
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
}
