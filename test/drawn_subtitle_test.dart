import "package:amped/src/app/video_view.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "shell_fakes.dart";

class _Engine extends FakeVideoEngine {
  @override
  final ValueNotifier<String> drawnSubtitle = ValueNotifier("");
}

void main() {
  testWidgets("a line the engine hands over is drawn over the picture", (
    tester,
  ) async {
    final video = _Engine()..active = true;
    video.textureId.value = 1;
    await tester.pumpWidget(MaterialApp(home: VideoPicture(video: video)));

    video.drawnSubtitle.value = "日本語の字幕";
    await tester.pump();
    final japanese = tester.widget<Text>(find.text("日本語の字幕"));
    expect(japanese.textDirection, TextDirection.ltr);

    video.drawnSubtitle.value = "العربية";
    await tester.pump();
    final arabic = tester.widget<Text>(find.text("العربية"));
    expect(arabic.textDirection, TextDirection.rtl);

    video.drawnSubtitle.value = "";
    await tester.pump();
    expect(find.byType(Text), findsNothing);
  });
}
