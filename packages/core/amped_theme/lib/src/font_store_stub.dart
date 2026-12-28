import "dart:typed_data";

import "font_files.dart";
import "font_store.dart";

/// A browser cannot list the computer's fonts.
Future<List<FontFace>> scanFonts([List<String>? folders]) async => const [];

/// A browser keeps no font files.
class SupportFontStore extends FontStore {
  @override
  Future<Map<String, Uint8List>> kept() async => const {};

  @override
  Future<void> keep(String name, Uint8List bytes) async {}

  @override
  Future<void> remove(String name) async {}
}
