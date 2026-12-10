import "package:amped/src/app/app_injector.dart";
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
}
