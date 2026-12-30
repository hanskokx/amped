import "dart:io";

import "package:amped/main.dart";
import "package:amped/src/app/app_injector.dart";
import "package:amped/src/mobile/mobile_app.dart";
import "package:amped/src/mobile/mobile_menu_guide.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  final directories = AppDirectories(
    support: Directory("/support"),
    temporary: Directory("/temporary"),
  );
  const HostPlatform platform = HostPlatform.linux;

  Future<void> init({List<SettingsMigrations> migrations = const []}) =>
      AppInjector.init(
        directories: directories,
        platform: platform,
        migrations: migrations,
      );

  setUp(() {
    SharedPreferences.setMockInitialValues({"saved": true});
  });

  tearDown(() => Injector.instance.reset());

  test("registers the settings and the secrets", () async {
    await init();

    expect(Injector.instance<KeyValueStore>().getBool("saved"), isTrue);
    expect(Injector.instance<SecureStore>(), isA<SystemSecureStore>());
  });

  test("keeps what is registered when it runs again", () async {
    await init();
    final KeyValueStore settings = Injector.instance<KeyValueStore>();
    final SecureStore secrets = Injector.instance<SecureStore>();

    await init();

    expect(Injector.instance<KeyValueStore>(), same(settings));
    expect(Injector.instance<SecureStore>(), same(secrets));
  });

  test("registers the app's folders and the platform", () async {
    await init();

    expect(Injector.instance<AppDirectories>(), same(directories));
    expect(Injector.instance<HostPlatform>(), platform);
  });

  test("hands back the folders that were resolved", () {
    expect(
      AppInjector.requireDirectories(Result.ok(directories)),
      same(directories),
    );
  });

  test("cannot start without the app's folders", () {
    final cause = Exception("no folders");

    expect(
      () => AppInjector.requireDirectories(
        Result.error(UnexpectedError("$cause", cause: cause)),
      ),
      throwsA(same(cause)),
    );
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

      await init(migrations: mobileSettingsMigrations);

      final KeyValueStore settings = Injector.instance<KeyValueStore>();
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

      await init(migrations: mobileSettingsMigrations);

      final KeyValueStore settings = Injector.instance<KeyValueStore>();
      expect(
        SettingsMigrator.versionOf(settings, "mobile_menu_guide"),
        1,
      );
      expect(settings.containsKey(MobileMenuGuide.seenStepsKey), isFalse);
    });
  });
}
