import "package:amped/src/platform/file_types.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("Windows names each kind of skin, under a type of its own", () {
    final names = {
      for (final type in windowsSkinTypes) type.extension: type.name,
    };
    expect(names, {"wsz": "Amped Classic Skin", "wal": "Amped Modern Skin"});
    expect({for (final type in windowsSkinTypes) type.progId}, hasLength(2));
  });

  test("a type Amped claimed before is claimed again", () {
    // ".wal" was registered under the classic skin's type.
    expect(isOwnSkinProgId("Amped.Skin"), isTrue);
    expect(isOwnSkinProgId("Amped.ModernSkin"), isTrue);
    expect(isOwnSkinProgId("Other.Skin"), isFalse);
  });
}
