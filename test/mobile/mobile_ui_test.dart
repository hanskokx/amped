import "package:amped/src/mobile/mobile_menu_sheet.dart";
import "package:amped/src/mobile/mobile_player_screen.dart";
import "package:amped/src/mobile/mobile_skins_page.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

void main() {
  test("the skin importer's filter suits both systems' pickers", () {
    // Each picker refuses a filter that names nothing it understands.
    expect(anySkinFile.mimeTypes, isNotEmpty);
    expect(anySkinFile.uniformTypeIdentifiers, isNotEmpty);
  });

  test("the windows fill a portrait screen, with the rest left over", () {
    final layout = PlayerLayout.fit(const Size(550, 1000), width: 275);
    expect(layout.wide, isFalse);
    expect(layout.scale, 2);
    expect(layout.singleColumn, isTrue);
    expect(layout.height, 500);
    expect(layout.size, const Size(550, 1000));
  });

  test("a wide screen has two columns, the playlist's taking the rest", () {
    // As high as the main window and equalizer allow, with width to spare.
    final layout = PlayerLayout.fit(const Size(850, 348), width: 275);
    expect(layout.wide, isTrue);
    expect(layout.scale, 1.5);
    expect(layout.height, 232);
    // 850 / 1.5 leaves less than a step of the frame over.
    expect(layout.sideWidth, 275);

    final wider = PlayerLayout.fit(const Size(900, 348), width: 275);
    expect(wider.scale, 1.5);
    expect(wider.sideWidth, 325);
    expect(wider.size.width, lessThanOrEqualTo(900));
  });

  test("a narrower wide screen is filled across, and taller", () {
    final layout = PlayerLayout.fit(const Size(550, 400), width: 275);
    expect(layout.scale, 1);
    expect(layout.sideWidth, 275);
    expect(layout.height, 400);
  });

  test("a split screen's half has one column, filled across", () {
    // Android's split screen on a phone: a little wider than it is tall.
    for (final half in const [
      Size(448, 440),
      Size(448, 493),
      Size(448, 300),
      Size(549, 400),
    ]) {
      final layout = PlayerLayout.fit(half, width: 275);
      expect(layout.singleColumn, isTrue, reason: "$half");
      expect(layout.scale, half.width / 275, reason: "$half");
      expect(layout.size.width, moreOrLessEquals(half.width), reason: "$half");
    }
    // Too short for the main window at the full width, it shrinks to fit.
    final sliver = PlayerLayout.fit(const Size(448, 145), width: 275);
    expect(sliver.singleColumn, isTrue);
    expect(sliver.scale, 145 / 116);
  });

  test("phones on their sides keep two columns", () {
    for (final turned in const [
      Size(568, 320),
      Size(667, 375),
      Size(844, 369),
      Size(932, 409),
    ]) {
      final layout = PlayerLayout.fit(turned, width: 275);
      expect(layout.wide, isTrue, reason: "$turned");
      expect(layout.singleColumn, isFalse, reason: "$turned");
    }
  });

  test("a large screen has two columns, whose windows stop growing", () {
    final upright = PlayerLayout.fit(
      const Size(1100, 1300),
      width: 275,
      large: true,
    );
    expect(upright.scale, PlayerLayout.maximumScale);
    expect(upright.singleColumn, isFalse);
    expect(upright.size, const Size(1100, 928));
    expect(upright.height, 650);

    final turned = PlayerLayout.fit(
      const Size(1300, 1000),
      width: 275,
      large: true,
    );
    expect(turned.scale, PlayerLayout.maximumScale);
    expect(turned.size, const Size(1100, 464));
    expect(turned.height, 500);

    // A narrow one shrinks them until two fit across.
    final narrow = PlayerLayout.fit(
      const Size(825, 1180),
      width: 275,
      large: true,
    );
    expect(narrow.scale, 1.5);
  });

  test("a touch menu leaves out what does nothing", () {
    final items = touchMenuItems([
      const NativeMenuItem.separator(),
      const NativeMenuItem(label: "later"),
      NativeMenuItem(label: "now", onSelected: () {}),
      const NativeMenuItem.separator(),
      const NativeMenuItem(
        label: "empty submenu",
        children: [NativeMenuItem(label: "later")],
      ),
      const NativeMenuItem.separator(),
    ]);
    expect([for (final item in items) item.label], ["now"]);
  });
}
