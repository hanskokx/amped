import "package:amped/src/app/video_view.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "shell_fakes.dart";

void main() {
  final idle = find.byWidgetPredicate(
    (w) =>
        w is Image &&
        w.image == const AssetImage("assets/icons/video_idle.png"),
  );

  testWidgets("the idle picture shows until a video plays", (tester) async {
    final video = FakeVideoEngine();
    await tester.pumpWidget(localized(VideoPicture(video: video)));
    expect(idle, findsOneWidget);
    expect(tester.widget<Image>(idle).filterQuality, FilterQuality.none);
    video.active = true;
    await tester.pump();
    expect(idle, findsNothing);
  });

  testWidgets("sound with no picture, as an audiobook, shows it", (
    tester,
  ) async {
    final video = FakeVideoEngine()..active = true;
    final soundOnly = ValueNotifier(false);
    await tester.pumpWidget(
      localized(VideoPicture(video: video, soundOnly: soundOnly)),
    );
    expect(idle, findsNothing);
    soundOnly.value = true;
    await tester.pump();
    expect(idle, findsOneWidget);
  });

  testWidgets("an engine-less app shows it too", (tester) async {
    await tester.pumpWidget(localized(const VideoPicture(video: null)));
    expect(idle, findsOneWidget);
  });
}
