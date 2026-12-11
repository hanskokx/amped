import "package:amped/main.dart";
import "package:amped/src/app/app_injector.dart";
import "package:amped/src/mobile/mobile_app.dart";
import "package:amped/src/mobile/mobile_menu_guide.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({"saved": true});
  });

  tearDown(() => injector.reset());

  test("registers the settings and the secrets", () async {
    await AppInjector.init();

    expect(injector<KeyValueStore>().getBool("saved"), isTrue);
    expect(injector<SecureStore>(), isA<SystemSecureStore>());
  });

  test("keeps what is registered when it runs again", () async {
    await AppInjector.init();
    final KeyValueStore settings = injector<KeyValueStore>();
    final SecureStore secrets = injector<SecureStore>();

    await AppInjector.init();

    expect(injector<KeyValueStore>(), same(settings));
    expect(injector<SecureStore>(), same(secrets));
  });

  group("saved settings", () {
    test("the features' steps are valid", () {
      expect(
        () => SettingsMigrator(mobileSettingsMigrations),
        returnsNormally,
      );
    });

    test("the desktop app's steps are valid", () {
      expect(
        () => SettingsMigrator(desktopSettingsMigrations),
        returnsNormally,
      );
    });

    test("are brought up to date when the app starts", () async {
      SharedPreferences.setMockInitialValues({
        MobileMenuGuide.legacySeenKey: true,
      });

      await AppInjector.init(migrations: mobileSettingsMigrations);

      final KeyValueStore settings = injector<KeyValueStore>();
      expect(
        settings.getStringList(MobileMenuGuide.seenStepsKey),
        hasLength(4),
      );
      expect(settings.containsKey(MobileMenuGuide.legacySeenKey), isFalse);
      expect(
        SettingsMigrator.versionOf(settings, "mobile_menu_guide"),
        1,
      );
    });

    test("a first start saves the versions and changes nothing", () async {
      SharedPreferences.setMockInitialValues({});

      await AppInjector.init(migrations: mobileSettingsMigrations);

      final KeyValueStore settings = injector<KeyValueStore>();
      expect(
        SettingsMigrator.versionOf(settings, "mobile_menu_guide"),
        1,
      );
      expect(settings.containsKey(MobileMenuGuide.seenStepsKey), isFalse);
    });
  });
}
