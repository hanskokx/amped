import "dart:ui" show Locale;

import "package:amped/src/app/dialog_registry.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/dialogs/dialog_specs.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:flutter/widgets.dart" show SizedBox;
import "package:flutter_test/flutter_test.dart";

void main() {
  final text = lookupAppLocalizations(const Locale("en"));

  test("every dialog the app can open is registered with a title", () {
    final registry = DialogRegistry();
    registerAmpedDialogs(registry);

    for (final dialog in AmpedDialog.values) {
      expect(registry.has(dialog), isTrue, reason: "$dialog");
      expect(registry.titleOf(dialog, text), isNotEmpty, reason: "$dialog");
    }
  });

  test("the video and the visualizer bring their own theme", () {
    final registry = DialogRegistry();
    registerAmpedDialogs(registry);

    expect(registry.specOf(AmpedDialog.video).themed, isFalse);
    expect(registry.specOf(AmpedDialog.vis).themed, isFalse);
    expect(registry.specOf(AmpedDialog.preferences).themed, isTrue);
  });

  test("a dialog that was not registered cannot be shown", () {
    final registry = DialogRegistry();

    expect(registry.has(AmpedDialog.about), isFalse);
    expect(() => registry.specOf(AmpedDialog.about), throwsStateError);
  });

  test("a registered dialog gets the title it was registered with", () {
    final registry = DialogRegistry()
      ..register(
        AmpedDialog.about,
        DialogSpec(
          title: (text) => "About ${text.localeName}",
          body: (_, _) => const SizedBox(),
        ),
      );

    expect(registry.titleOf(AmpedDialog.about, text), "About en");
  });
}
