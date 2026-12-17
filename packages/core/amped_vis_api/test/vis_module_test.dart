import "package:amped_vis_api/amped_vis_api.dart";
import "package:test/test.dart";

void main() {
  test("a surface holds a pixel for every point and a title", () {
    final surface = VisSurface(4, 3);
    expect(surface.pixels, hasLength(12));
    expect(surface.title, isNull);
    surface.title = "Artist - Song";
    expect(surface.title, "Artist - Song");
  });

  test("settings hand their state to the host and take changes back", () {
    var slider = 2;
    var toggle = false;
    var choice = 0;
    var color = 0xFF0000;
    var defaulted = false;
    final settings = <VisSetting>[
      VisSliderSetting(
        "Speed",
        min: 1,
        max: 5,
        value: () => slider,
        onChanged: (v) => slider = v,
        minLabel: "slow",
        maxLabel: "fast",
      ),
      VisToggleSetting(
        "Fade",
        value: () => toggle,
        onChanged: (v) => toggle = v,
      ),
      VisChoiceSetting(
        "Mode",
        options: const ["a", "b"],
        value: () => choice,
        onChanged: (v) => choice = v,
      ),
      VisColorSetting(
        "Tint",
        value: () => color,
        onChanged: (v) => color = v,
        onDefault: () => defaulted = true,
      ),
    ];
    expect(settings.map((s) => s.label), ["Speed", "Fade", "Mode", "Tint"]);
    for (final setting in settings) {
      switch (setting) {
        case VisSliderSetting():
          expect(setting.value(), 2);
          expect([setting.minLabel, setting.maxLabel], ["slow", "fast"]);
          setting.onChanged(4);
        case VisToggleSetting():
          setting.onChanged(true);
        case VisChoiceSetting():
          expect(setting.options, ["a", "b"]);
          setting.onChanged(1);
        case VisColorSetting():
          setting.onChanged(0x00FF00);
          setting.onDefault();
      }
    }
    expect(slider, 4);
    expect(toggle, isTrue);
    expect(choice, 1);
    expect(color, 0x00FF00);
    expect(defaulted, isTrue);
  });
}
