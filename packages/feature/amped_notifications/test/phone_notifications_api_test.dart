import "dart:async";

import "package:amped_notifications/amped_notifications.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:flutter_local_notifications/flutter_local_notifications.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel("dexterous.com/flutter/local_notifications");
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  late SystemPhoneNotificationsApi api;

  setUp(() {
    calls = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        "initialize" ||
        "requestPermissions" ||
        "requestNotificationsPermission" => true,
        _ => null,
      };
    });
    api = SystemPhoneNotificationsApi(
      channelId: "sign_in",
      channelName: "Sign-in",
      androidIcon: "ic_test",
    );
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  Iterable<String> methods() => calls.map((call) => call.method);

  for (final (platform, register, permission) in [
    (
      TargetPlatform.android,
      AndroidFlutterLocalNotificationsPlugin.registerWith,
      "requestNotificationsPermission",
    ),
    (
      TargetPlatform.iOS,
      IOSFlutterLocalNotificationsPlugin.registerWith,
      "requestPermissions",
    ),
  ]) {
    group(platform.name, () {
      setUp(() {
        debugDefaultTargetPlatformOverride = platform;
        register();
      });

      test("asks for permission only when told to", () async {
        await api.show("Hello");
        expect(methods(), ["initialize", "show"]);

        expect((await api.requestPermission()).isSuccess, isTrue);
        expect(methods(), ["initialize", "show", permission]);
      });

      test("a permission question never answered holds nothing up", () async {
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (call.method == permission) return Completer<bool>().future;
          return call.method == "initialize" ? true : null;
        });
        unawaited(api.requestPermission());
        await api.show("Hello").timeout(const Duration(seconds: 1));
        await api.withdraw().timeout(const Duration(seconds: 1));
        expect(methods(), containsAllInOrder(["show", "cancel"]));
      });

      test("shows the title, with nothing for the app in it", () async {
        expect((await api.show("Hello")).isSuccess, isTrue);
        final shown = calls.last.arguments as Map;
        expect(shown["title"], "Hello");
        expect(shown["payload"], anyOf(isNull, isEmpty));
      });

      test("one withdrawn at once does not stay", () async {
        final shown = api.show("Hello");
        await api.withdraw();
        await shown;
        expect(methods(), ["initialize", "show", "cancel"]);
      });

      test("a failure is a result, and the next call still goes", () async {
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (calls.length == 1) throw PlatformException(code: "no");
          return call.method == "initialize" ? true : null;
        });
        expect((await api.show("One")).isFailure, isTrue);
        expect((await api.show("Two")).isSuccess, isTrue);
        expect(methods(), ["initialize", "initialize", "show"]);
      });
    });
  }

  test("Android shows it in a channel of its own", () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    await api.show("Hello");
    expect((calls.first.arguments as Map)["defaultIcon"], "ic_test");
    final details = (calls.last.arguments as Map)["platformSpecifics"] as Map;
    expect(details["channelId"], "sign_in");
    expect(details["channelName"], "Sign-in");
  });
}
