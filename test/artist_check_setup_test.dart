import "package:amped/src/mobile/mobile_services.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("registering the services sets up the artist check, off", () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Injector.instance.reset();
    Injector.instance.registerSingleton<KeyValueStore>(MemoryKeyValueStore());
    ArtistCheck.shared = null;
    addTearDown(() => ArtistCheck.shared = null);
    MobileServices.register(
      player: PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: AudioEngine(),
      ),
    );
    expect(ArtistCheck.shared, isNotNull);
    expect(ArtistCheck.shared!.enabled, isFalse);
  });
}
