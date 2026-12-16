import "package:amped/src/app/shared_localizations.dart";
import "package:amped/src/app/startup_guard.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/dialogs/startup_recovery_page.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "registered_dialogs.dart";

void main() {
  late KeyValueStore settings;

  setUp(() => settings = MemoryKeyValueStore());

  test("a start that never finished is noticed by the next one", () async {
    expect(await StartupGuard(settings).begin(), isFalse);
    expect(await StartupGuard(settings).begin(), isTrue);
  });

  test("a quit leaves nothing to notice", () async {
    final guard = StartupGuard(settings);
    await guard.begin();
    await guard.finish();

    expect(await StartupGuard(settings).begin(), isFalse);
  });

  testWidgets("the app counts as started once it has stayed up", (
    tester,
  ) async {
    final guard = StartupGuard(settings);
    await guard.begin();
    guard.settle();

    await tester.pump(const Duration(seconds: 9));
    expect(settings.keys, isNotEmpty);

    await tester.pump(const Duration(seconds: 2));
    expect(settings.keys, isEmpty);
  });

  test("only a safe start leaves the saved skin off", () {
    const base = SkinInfo(name: baseSkinName);
    const saved = SkinInfo(name: "Mine");
    SkinInfo start({required bool safeStart}) => SkinManager.startingSkin(
      saved: saved,
      usual: saved,
      base: base,
      safeStart: safeStart,
    );

    expect(start(safeStart: false), saved);
    expect(start(safeStart: true), base);
  });

  testWidgets("asks whether to try the skin again", (tester) async {
    final answers = <StartupRecoveryChoice>[];
    Widget page({required bool canReset}) => MaterialApp(
      localizationsDelegates: sharedLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: StartupRecoveryPage(
          skin: "Mine",
          canReset: canReset,
          onAnswer: answers.add,
        ),
      ),
    );
    // The window's size.
    tester.view.physicalSize = specOf(AmpedDialog.startupRecovery).size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(page(canReset: false));
    expect(find.text("Reset skin and try"), findsNothing);

    await tester.pumpWidget(page(canReset: true));
    expect(find.textContaining("Your skin, Mine,"), findsOneWidget);

    await tester.tap(find.text("Try my skin again"));
    await tester.tap(find.text("Reset skin and try"));
    await tester.tap(find.text("Keep Amped Classic"));

    expect(answers, [
      StartupRecoveryChoice.retry,
      StartupRecoveryChoice.resetAndRetry,
      StartupRecoveryChoice.keep,
    ]);
  });
}
