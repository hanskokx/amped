import "package:amped_core/amped_core.dart";
import "package:amped_storage/amped_storage.dart";

/// Registers what every part of the app asks the injector for. Core packages'
/// objects are registered here, when the app starts; a feature registers its
/// own from its flow widget.
///
/// Safe to call again: what is registered stays.
abstract class AppInjector {
  static Future<void> init() async {
    injector
      ..registerOnce<KeyValueStore>(await SharedPreferencesStore.open())
      ..registerOnce<SecureStore>(SystemSecureStore());
  }
}
