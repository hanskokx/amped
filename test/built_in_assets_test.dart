import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

/// The built-in skins and the ClassicPro plugin live in the packages that
/// load them. This reads them through the app's real asset bundle, which a
/// package's own tests can't do, so a wrong key or a missing `assets:` entry in
/// a package's pubspec fails here.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("the classic base skin archive is bundled and is the base", () async {
    final bytes = await AmpedClassicSkinLoader.loadBase();
    expect(bytes, isNotEmpty);
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    expect(
      manifest.listAssets(),
      contains("${AmpedClassicSkinLoader.assetFolder}Amped-Classic.wsz"),
    );
  });

  test("the modern skin archive is bundled and named Amped Modern", () async {
    final skins = await AmpedModernSkinLoader.loadAssets();
    expect(skins.keys, contains("Amped Modern"));
  });

  test("the ClassicPro plugin and its license are bundled", () async {
    final plugin = await rootBundle.load(
      "packages/amped_skins/assets/plugins/ClassicPro.zip",
    );
    expect(plugin.lengthInBytes, greaterThan(0));
    final license = await rootBundle.loadString(
      "packages/amped_skins/assets/plugins/ClassicPro-LICENSE.txt",
    );
    expect(license, isNotEmpty);
  });
}
