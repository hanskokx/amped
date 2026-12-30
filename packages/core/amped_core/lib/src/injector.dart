import "package:get_it/get_it.dart";

/// Holds the project-wide dependency container.
abstract final class Injector {
  /// The container. Core packages register their services in it when the app
  /// starts. Only a composition root looks services up in it.
  static final GetIt instance = GetIt.asNewInstance();
}

/// Registration that is safe to repeat.
extension InjectorRegistration on GetIt {
  /// Registers [instance] as the singleton of [T], unless [T] is already
  /// registered.
  void registerOnce<T extends Object>(T instance) {
    if (!isRegistered<T>()) registerSingleton<T>(instance);
  }
}
