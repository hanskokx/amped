import "dart:convert";

import "package:amped_home_widget/amped_home_widget.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  const style = HomeWidgetStyle.system;
  final colors = HomeWidgetColors.readable(
    background: const Color(0xFF000000),
    text: const Color(0xFFFFFFFF),
    accent: const Color(0xFF00FF00),
  );

  test("a snapshot survives the trip through JSON", () {
    final sent = HomeWidgetSnapshot(
      state: HomeWidgetPlayState.playing,
      title: "Song",
      artist: "Band",
      coverPath: "/a/cover.png",
      backdropPath: "/a/backdrop.png",
      style: style,
      colors: colors,
    );
    final read = HomeWidgetSnapshot.tryParse(
      jsonEncode(sent.toJson()),
      style: style,
      colors: colors,
    )!;
    expect(read.state, HomeWidgetPlayState.playing);
    expect(read.title, "Song");
    expect(read.artist, "Band");
    expect(read.coverPath, "/a/cover.png");
    expect(read.backdropPath, "/a/backdrop.png");
    expect(sent.toJson()["version"], 1);
    expect(sent.toJson()["style"], "system");
    expect(sent.toJson()["colors"], colors.toJson());
  });

  test("corrupt or unknown-version JSON is no snapshot", () {
    for (final bad in ["", "{", "[]", '{"version":2}']) {
      expect(
        HomeWidgetSnapshot.tryParse(bad, style: style, colors: colors),
        isNull,
        reason: bad,
      );
    }
  });
}
