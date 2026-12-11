import "package:amped_core/amped_core.dart";
import "package:amped_storage/amped_storage.dart";

import "../classes/library_view_settings.dart";

/// How the Media Library was left, kept in the key-value store.
class LibraryBrowserApi {
  LibraryBrowserApi(this._store);

  final KeyValueStore _store;

  /// The saved settings; null when none were ever saved.
  Future<Result<LibraryViewSettings?, AppError>> read() async => guard(
    () async => LibraryViewSettings.saved(_store)
        ? LibraryViewSettings.load(_store)
        : null,
  );

  Future<Result<void, AppError>> save(LibraryViewSettings settings) =>
      guard(() => settings.save(_store));
}
