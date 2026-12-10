import "package:amped/src/app/startup_guard.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/dialogs/startup_recovery_page.dart";
import "package:amped/src/skin/skin_manager.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_skin/amped_skin.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test("a start that never finished is noticed by the next one", () async {
    expect(await StartupGuard().begin(), isFalse);
    expect(await StartupGuard().begin(), isTrue);
  });

  test("a quit leaves nothing to notice", () async {
    final guard = StartupGuard();
    await guard.begin();
    await guard.finish();

    expect(await StartupGuard().begin(), isFalse);
  });

  testWidgets("the app counts as started once it has stayed up", (
    tester,
  ) async {
    final guard = StartupGuard();
    await guard.begin();
    guard.settle();

    await tester.pump(const Duration(seconds: 9));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isNotEmpty);

    await tester.pump(const Duration(seconds: 2));
    expect(prefs.getKeys(), isEmpty);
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
      localizationsDelegates: AppLocalizations.localizationsDelegates,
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
    tester.view.physicalSize = AmpedDialog.startupRecovery.size;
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
