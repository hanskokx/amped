import "package:amped/src/app/dialog_manager.dart";
import "package:amped/src/app/startup_guard.dart";
import "package:amped/src/app/startup_recovery.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/dialogs/startup_recovery_page.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _Dialogs implements DialogManager {
  final List<String> calls = [];

  @override
  void open(AmpedDialog dialog) => calls.add("open ${dialog.name}");

  @override
  void close(AmpedDialog dialog) => calls.add("close ${dialog.name}");

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Skins implements SkinManager {
  _Skins(this.skippedSkin);

  @override
  SkinInfo? skippedSkin;

  final List<String> applied = [];

  @override
  List<SkinInfo> get skins => const [
    SkinInfo(name: "Base"),
    SkinInfo(name: "Fancy"),
  ];

  @override
  SkinInfo get active => const SkinInfo(name: "Base");

  @override
  Future<bool> apply(SkinInfo info) async {
    applied.add(info.name);
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Guard implements StartupGuard {
  final List<String> calls = [];

  @override
  Future<bool> begin() async {
    calls.add("begin");
    return false;
  }

  @override
  void settle() => calls.add("settle");

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const fancy = SkinInfo(name: "Fancy");
  const savedKey = "wasabi.size.Fancy.main";

  late _Dialogs dialogs;
  late _Guard guard;
  late MemoryKeyValueStore store;
  late List<String> savedActive;

  StartupRecovery recovery(_Skins skins) => StartupRecovery(
    skins: skins,
    dialogs: dialogs,
    store: store,
    guard: () => guard,
    saveActiveSkin: (name) async => savedActive.add(name),
    reportLoadFailure: (_) {},
  );

  setUp(() {
    dialogs = _Dialogs();
    guard = _Guard();
    store = MemoryKeyValueStore({savedKey: 1.0});
    savedActive = [];
  });

  test("with no skin left off nothing is asked", () async {
    await recovery(_Skins(null)).offer();

    expect(dialogs.calls, isEmpty);
  });

  test(
    "a skin left off is asked about, and what is saved for it said",
    () async {
      final startup = recovery(_Skins(fancy));

      await startup.offer();

      expect(dialogs.calls, ["open startupRecovery"]);
      expect(startup.skippedSkinHasSettings, isTrue);
    },
  );

  test(
    "keeping what runs saves the skin that is on and tries nothing",
    () async {
      final skins = _Skins(fancy);

      await recovery(skins).answer(StartupRecoveryChoice.keep);

      expect(savedActive, ["Base"]);
      expect(skins.applied, isEmpty);
      expect(skins.skippedSkin, isNull);
      expect(dialogs.calls, ["close startupRecovery"]);
    },
  );

  test("trying again puts the skin on, watched, with its settings", () async {
    final skins = _Skins(fancy);

    await recovery(skins).answer(StartupRecoveryChoice.retry);

    expect(skins.applied, ["Fancy"]);
    expect(guard.calls, ["begin", "settle"]);
    expect(store.containsKey(savedKey), isTrue);
  });

  test("resetting first forgets the skin's settings", () async {
    final skins = _Skins(fancy);

    await recovery(skins).answer(StartupRecoveryChoice.resetAndRetry);

    expect(skins.applied, ["Fancy"]);
    expect(store.containsKey(savedKey), isFalse);
  });

  test("an answer with no skin left off does nothing but close", () async {
    final skins = _Skins(null);

    await recovery(skins).answer(StartupRecoveryChoice.retry);

    expect(skins.applied, isEmpty);
    expect(dialogs.calls, ["close startupRecovery"]);
  });
}
