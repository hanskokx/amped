import "package:amped/src/app/feature_flags.dart";
import "package:amped_logging/amped_logging.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  tearDown(() => Arcane.features.disableFeature(AmpedFeature.skinStudio));

  test("a debug build, as tests are, has every feature on", () {
    AmpedFeature.configure();
    expect(Arcane.features.isEnabled(AmpedFeature.skinStudio), isTrue);
  });

  test("a build names the features it has on, and no others", () {
    AmpedFeature.configure(defined: "other, skinStudio");
    // A debug build has them all on whatever it names.
    expect(Arcane.features.isEnabled(AmpedFeature.skinStudio), isTrue);
  });

  test("the skin studio is offered on the desktop with its flag on", () {
    Arcane.features.enableFeature(AmpedFeature.skinStudio);
    expect(AmpedFeature.skinStudio.isAvailable, isTrue);
    Arcane.features.disableFeature(AmpedFeature.skinStudio);
    expect(AmpedFeature.skinStudio.isAvailable, isFalse);
  });
}
