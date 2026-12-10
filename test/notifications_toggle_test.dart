import "dart:io";

import "package:amped/src/app/notifications.dart";
import "package:amped/src/common/notification_position.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:archive/archive.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

import "../packages/amped_wasabi/test/wasabi_view_test.dart" show FakeHost;

Directory _extractAmpedModern() {
  final directory = Directory.systemTemp.createTempSync("notifications");
  final archive = ZipDecoder().decodeBytes(
    File("assets/skins/Amped-Modern.wal").readAsBytesSync(),
  );
  for (final entry in archive) {
    if (!entry.isFile) continue;
    File("${directory.path}/${entry.name}")
      ..createSync(recursive: true)
      ..writeAsBytesSync(entry.content);
  }
  return directory;
}

void main() {
  // On a fresh install the setting is on, while the skin's notifier is on
  // "Never show".
  for (final (name, turnOn) in <(String, void Function(Notifications))>[
    ("the switch", (n) => n.setEnabled(enabled: true)),
    ("the menu item", (n) => n.toggle()),
  ]) {
    testWidgets("$name turns notifications on over the skin's Never show", (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final skin = (await tester.runAsync(
        () => WasabiSkinData.load(_extractAmpedModern()),
      ))!;
      final runtime = WasabiScriptRuntime(
        skin: skin,
        host: FakeHost(),
        log: (_) {},
      )..start();
      final notifications = Notifications(
        player: PlayerState(),
        channel: const MethodChannel("amped"),
        scripts: () => runtime,
        ownNotifier: () => false,
        readCover: (_) async => null,
        placeNotifier: () {},
        playerChanged: () {},
        changed: () {},
        enabled: true,
        native: false,
        position: NotificationPosition.bottomRight,
        sourceTags: (_) => null,
      );
      expect(notifications.enabled, isFalse);

      turnOn(notifications);

      expect(notifications.enabled, isTrue);
      expect(notifications.skinNotifierMode, SkinNotifierMode.always);
      await tester.pump(const Duration(seconds: 10));
      runtime.dispose();
    });
  }
}
