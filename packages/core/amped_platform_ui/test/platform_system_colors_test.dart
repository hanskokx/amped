import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:dynamic_yaru/dynamic_yaru.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

const _kde = """
[Colors:Window]
BackgroundNormal=20,40,30
[Colors:View]
ForegroundNormal=220,240,230
DecorationHover=60,200,120
""";

void main() {
  Future<Color> background(
    WidgetTester tester, {
    Brightness brightness = Brightness.dark,
    PlatformLook look = PlatformLook.yaru,
  }) async {
    late BuildContext inner;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: PlatformLookScope(
          look: look,
          child: Builder(
            builder: (context) {
              inner = context;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return Theme.of(inner).scaffoldBackgroundColor;
  }

  const green = Color(0xFF14281E);

  setUp(() {
    DynamicYaru.overrideWith(_kde);
    addTearDown(() {
      platformSystemColors.value = false;
      DynamicYaru.enabled = false;
    });
  });

  testWidgets("the Linux look takes the desktop's colors when asked to", (
    tester,
  ) async {
    expect(await background(tester), isNot(green));
    platformSystemColors.value = true;
    expect(await background(tester), green);
  });

  testWidgets("colors of the other brightness, or another look, are left", (
    tester,
  ) async {
    platformSystemColors.value = true;
    expect(
      await background(tester, brightness: Brightness.light),
      isNot(green),
    );
    expect(
      await background(tester, look: PlatformLook.material),
      isNot(green),
    );
  });
}
