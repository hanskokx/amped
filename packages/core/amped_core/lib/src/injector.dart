import "package:get_it/get_it.dart";

/// The project-wide dependency injector. Core packages register their
/// services when the app starts; a feature registers its own objects, lazily,
/// from its flow widget.
GetIt get injector => GetIt.instance;

/// Registration that is safe to repeat, which a flow widget needs: it runs its
/// registrations every time it is built.
extension InjectorRegistration on GetIt {
  /// Registers [factory] as a lazy singleton of [T], unless [T] is already
  /// registered.
  void registerLazyOnce<T extends Object>(T Function() factory) {
    if (!isRegistered<T>()) registerLazySingleton<T>(factory);
  }

  /// Registers [instance] as the singleton of [T], unless [T] is already
  /// registered.
  void registerOnce<T extends Object>(T instance) {
    if (!isRegistered<T>()) registerSingleton<T>(instance);
  }
}
