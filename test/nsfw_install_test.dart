import "dart:io";

import "package:amped/src/skin/skin_manager.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  test("an installed skin remembers that it was marked NSFW", () async {
    SharedPreferences.setMockInitialValues({});
    final support = await Directory.systemTemp.createTemp("amped_nsfw");
    addTearDown(() => support.delete(recursive: true));
    const paths = MethodChannel("plugins.flutter.io/path_provider");
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      paths,
      (call) async => support.path,
    );
    addTearDown(
      () => binding.defaultBinaryMessenger.setMockMethodCallHandler(
        paths,
        null,
      ),
    );
    final skins = await SkinManager.load(classicOnly: true);
    final archive = (await rootBundle.load(
      "assets/skins/Amped-Classic.wsz",
    )).buffer.asUint8List();

    // The listeners that rebuild the lists must find the skin marked already.
    final seen = <bool>[];
    skins.addListener(() => seen.add(SkinManager.isNsfw(skins.active)));
    final marked = await skins.importArchive(
      archive,
      name: "Risky",
      fileName: "Risky.wsz",
      nsfw: true,
    );
    expect(SkinManager.isNsfw(marked), isTrue);
    expect(seen, [true]);

    // The same name from elsewhere is a different matter.
    final again = await skins.importArchive(
      archive,
      name: "Risky",
      fileName: "Risky.wsz",
    );
    expect(SkinManager.isNsfw(again), isFalse);
  });
}
