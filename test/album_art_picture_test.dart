import "dart:ui" as ui;

import "package:amped/src/app/album_art_picture.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

Future<ui.Image> _image() {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const ui.Color(0xFF00FF00), ui.BlendMode.src);
  return recorder.endRecording().toImage(2, 2);
}

void main() {
  Future<void> pump(
    WidgetTester tester, {
    ui.Image? cover,
    ui.Image? skinPicture,
    bool loading = false,
  }) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: AlbumArtPicture(
        cover: cover,
        skinPicture: skinPicture,
        loading: loading,
        fit: BoxFit.contain,
      ),
    ),
  );

  ui.Image? drawn(WidgetTester tester) =>
      tester.widget<RawImage>(find.byType(RawImage)).image;

  String asset(WidgetTester tester) =>
      (tester.widget<Image>(find.byType(Image)).image as AssetImage).assetName;

  testWidgets("a cover is shown over the skin's picture", (tester) async {
    final cover = (await tester.runAsync(_image))!;
    final skinPicture = (await tester.runAsync(_image))!;
    await pump(tester, cover: cover, skinPicture: skinPicture);
    expect(drawn(tester)!.isCloneOf(cover), isTrue);
  });

  testWidgets("with no cover, the skin's picture is shown", (tester) async {
    final skinPicture = (await tester.runAsync(_image))!;
    await pump(tester, skinPicture: skinPicture);
    expect(drawn(tester)!.isCloneOf(skinPicture), isTrue);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets("with neither, the app's own picture is shown", (tester) async {
    await pump(tester);
    expect(asset(tester), "assets/icons/fallback_cover.png");
  });

  testWidgets("nothing stands in while the cover is read", (tester) async {
    final skinPicture = (await tester.runAsync(_image))!;
    await pump(tester, skinPicture: skinPicture, loading: true);
    expect(drawn(tester), isNull);
    expect(find.byType(Image), findsNothing);
  });
}
