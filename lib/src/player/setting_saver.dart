import "dart:async";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_storage/amped_storage.dart";

/// Saves settings in the background, for a class whose setters do not wait
/// for the store. A setting that can't be saved holds until the app ends.
class SettingSaver {
  /// Saves in [store], and names [module] in the log.
  const SettingSaver({required this._store, required this._module});

  final KeyValueStore _store;

  /// The class whose settings these are.
  final String _module;

  /// Starts [write] with the store. [method] is the caller's, for the log.
  void save(
    Future<void> Function(KeyValueStore store) write, {
    required String method,
  }) => unawaited(_save(write, method));

  Future<void> _save(
    Future<void> Function(KeyValueStore store) write,
    String method,
  ) async {
    final Result<void, AppError> saved = await Guard.run(
      () => write(_store),
      module: _module,
      method: method,
    );
    saved.fold(
      onSuccess: (_) {},
      onError: (_, _) => Arcane.log(
        "The setting holds for this run only",
        level: Level.debug,
        module: _module,
        method: method,
      ),
    );
  }
}
