import "package:flutter_test/flutter_test.dart";
import "package:window_dock/src/native/gtk_theme_name.dart";

void main() {
  test("a dark GTK theme's light one is its name without the mark", () {
    expect(lightThemeName("Yaru-dark"), "Yaru");
    expect(lightThemeName("Breeze-Dark"), "Breeze");
    expect(lightThemeName("Adwaita:dark"), "Adwaita");
    expect(lightThemeName("Breeze"), "Breeze");
    expect(lightThemeName("Darkness"), "Darkness");
  });
}
