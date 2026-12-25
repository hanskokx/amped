import "package:amped/src/app/amped_shell.dart";
import "package:amped/src/app/preferences_pages.dart";
import "package:amped_updates/amped_updates.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "shell_harness.dart";

void main() {
  setUpAll(enableFlutterWindowing);

  for (final store in [true, false]) {
    test("a copy ${store ? "from" : "not from"} a store", () async {
      final h = await ShellHarness.start(storeCopy: store, updatesOff: true);
      addTearDown(h.stop);
      final sent = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(ampedChannel, (call) async {
        sent.add(call);
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(ampedChannel, null),
      );

      // The store updates its own copies: the updater never starts, so the
      // saved choice is never read, and Preferences has no settings for it.
      expect(
        h.shell.updates.state.mode == UpdateMode.off,
        !store,
      );
      expect(
        generalUpdateGroups(h.shell, h.shell.localizations).map((g) => g.id),
        store ? isEmpty : ["updateChecks"],
      );
      expect(h.shell.offersCoffee, !store);
      await h.shell.menuBar.sync();
      for (final call in sent.where((c) => c.method == "setNativeMenuLabels")) {
        final labels = (call.arguments as Map)["labels"] as Map;
        expect(labels.containsKey("buyMeACoffee"), !store);
      }
    });
  }
}
