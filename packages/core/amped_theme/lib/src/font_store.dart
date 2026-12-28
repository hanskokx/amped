import "dart:typed_data";

export "font_store_stub.dart" if (dart.library.io) "font_store_io.dart";

/// Where the font files a user loads are kept.
abstract class FontStore {
  /// The kept files by their names.
  Future<Map<String, Uint8List>> kept();

  Future<void> keep(String name, Uint8List bytes);

  Future<void> remove(String name);
}
