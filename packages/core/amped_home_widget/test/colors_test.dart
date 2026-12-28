import "package:amped_home_widget/amped_home_widget.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

const _black = Color(0xFF000000);
const _white = Color(0xFFFFFFFF);

void main() {
  test("unreadable text is swapped for black or white", () {
    final colors = HomeWidgetColors.readable(
      background: _black,
      text: const Color(0xFF111111),
      accent: const Color(0xFF00FF00),
    );
    expect(colors.text, _white);
    expect(colors.accent, const Color(0xFF00FF00));
  });

  test("an accent lost in the background takes the text color", () {
    final colors = HomeWidgetColors.readable(
      background: _white,
      text: _black,
      accent: const Color(0xFFFEFEFE),
    );
    expect(colors.accent, _black);
  });

  test("the accent over the darkened cover is legible on black", () {
    final colors = HomeWidgetColors.readable(
      background: _white,
      text: _black,
      accent: const Color(0xFF000066),
    );
    expect(
      AmpedPalette.contrastOf(colors.onBackdrop, _black),
      greaterThanOrEqualTo(3),
    );
  });

  test("an unknown style is the Amped one", () {
    expect(homeWidgetStyleFrom("neon"), HomeWidgetStyle.amped);
    expect(homeWidgetStyleFrom(null), HomeWidgetStyle.amped);
    expect(homeWidgetStyleFrom("system"), HomeWidgetStyle.system);
  });
}
