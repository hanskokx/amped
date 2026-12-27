import "package:amped/src/app/system_appearance.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("the system's accent color is taken", () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel("system_theme"),
          (call) async => {
            for (final shade in ["accent", "light", "dark"])
              shade: {"R": 0, "G": 170, "B": 85, "A": 255},
          },
        );
    final appearance = AppearanceService(MemoryKeyValueStore())
      ..setTint(AmpedTint.system);
    await followSystemAccent(appearance);
    expect(appearance.color, const Color(0xFF00AA55));
    // Matching the system also asks for the desktop's own colors.
    expect(platformSystemColors.value, isTrue);
    appearance.setTint(AmpedTint.teal);
    expect(platformSystemColors.value, isFalse);
  });
}
