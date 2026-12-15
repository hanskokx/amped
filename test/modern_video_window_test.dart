import "package:amped/src/app/video_window.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart" show SkinViews;
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "package:window_dock/window_dock.dart";

import "shell_fakes.dart";
import "shell_harness.dart";

void main() {
  late ShellHarness h;
  late FakeVideoEngine video;

  setUpAll(enableFlutterWindowing);

  Future<void> start(WidgetTester tester) async {
    video = FakeVideoEngine();
    h = (await tester.runAsync(() => ShellHarness.start(video: video)))!;
    addTearDown(() => tester.runAsync(h.stop));
  }

  testWidgets("a modern skin's video window follows the picture", (
    tester,
  ) async {
    await start(tester);
    final skin = h.shell.skin;
    final layout = skin.modern!.layout(SkinWindow.video)!;
    final scripts = h.shell.wasabiScripts!;
    expect(VideoWindow.videoArea(scripts, layout.root), const Size(342, 232));
    final fit = VideoWindow.fitModernLayout(
      layout,
      layout.size,
      const Size(1920, 1080),
      scripts,
    );
    expect(fit!.width, layout.size.width);
    // The frame around the picture stays; the picture takes its shape.
    expect(fit.height, isNot(layout.size.height));
    expect(
      VideoWindow.fitModernLayout(layout, layout.size, null, scripts),
      isNull,
    );
    expect(
      VideoWindow.fitModernLayout(layout, layout.size, Size.zero, scripts),
      isNull,
    );
    expect(
      VideoWindow.fitModernLayout(layout, Size.zero, const Size(4, 3), scripts),
      isNull,
    );
    h.shell.videoWindow
      ..zoomModern(1)
      ..zoomModern(2)
      ..fit();
  });
}
