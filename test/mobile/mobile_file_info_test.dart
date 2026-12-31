import "dart:async";
import "dart:io";

import "package:amped/src/mobile/mobile_file_info.dart";
import "package:amped_file_info/amped_file_info.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_tags/amped_tags.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "mobile_harness.dart";

void main() {
  late MobileHarness h;
  late Directory dir;

  Future<FileTags> read(String path) async => FileTags(
    format: TagFormat.mp3,
    tagTypes: const ["ID3v2.3"],
    fields: const {TagField.title: "Old"},
    raw: const [],
    editable: TagField.values.toSet(),
  );
  Future<FilePictures> pictures(String path) async =>
      const FilePictures([], editable: true);

  Future<void> show(WidgetTester tester, String path) async {
    h = (await tester.runAsync(MobileHarness.start))!;
    dir = Directory.systemTemp.createTempSync("mobile_file_info");
    addTearDown(() {
      dir.deleteSync(recursive: true);
      return tester.runAsync(h.stop);
    });
    await tester.pumpWidget(
      h.app(
        MobileFileInfoPage(
          shell: h.shell,
          path: path,
          read: read,
          readPictures: pictures,
          readBook: (_) async => null,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets("the page saves what the dialog writes", (tester) async {
    await show(tester, "/x/song.mp3");
    final song = File("${dir.path}/song.mp3")
      ..writeAsBytesSync(List.filled(2048, 0));
    final flow = tester.widget<FileInfoFlow>(find.byType(FileInfoFlow));
    await tester.runAsync(
      () => flow.save(song.path, {TagField.title: "New"}, pictures: const []),
    );
    final tags = await tester.runAsync(
      () => readFileTagsInBackground(song.path),
    );
    expect(tags!.fields[TagField.title], "New");
  });

  Future<Uint8List?> opened(WidgetTester tester, FileInfoFlow flow) async {
    final future = flow.openImage();
    Uint8List? result;
    var done = false;
    unawaited(
      future.then((value) {
        result = value;
        done = true;
      }),
    );
    for (var i = 0; i < 10 && !done; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
    }
    return result;
  }

  testWidgets("the page loads an image the user picks", (tester) async {
    await show(tester, "/x/song.mp3");
    final image = File("${dir.path}/cover.png")..writeAsBytesSync([1, 2, 3]);
    const channel = MethodChannel("plugins.flutter.io/file_selector");
    String? picked = image.path;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (call) async => picked == null ? null : [picked],
        );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final flow = tester.widget<FileInfoFlow>(find.byType(FileInfoFlow));

    expect(await opened(tester, flow), [1, 2, 3]);

    picked = null;
    expect(await opened(tester, flow), isNull);

    picked = "${dir.path}/missing.png";
    expect(await opened(tester, flow), isNull);
    await tester.pump();
    expect(find.text(h.shell.localizations.mobileImportFailed), findsOneWidget);
  });

  group("the details of a track that is no file", () {
    final text = lookupAppLocalizations(const Locale("en"));

    Future<List<Object?>> open(
      WidgetTester tester, {
      required int position,
      required int total,
      String location = "http://radio.example/stream",
      Future<Uint8List?> Function(String)? cover,
    }) async {
      final popped = <Object?>[];
      final entry = PlaylistEntry(location)
        ..trackTitle = "Live"
        ..artist = "DJ"
        ..album = "Mix";
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async => popped.add(
                    await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => MobileTrackDetails(
                          entry: entry,
                          localizations: text,
                          readCover: cover ?? (_) async => null,
                          position: position,
                          total: total,
                        ),
                      ),
                    ),
                  ),
                  child: const Text("open"),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text("open"));
      await tester.pumpAndSettle();
      return popped;
    }

    testWidgets("shows what is known, and Close ends it", (tester) async {
      final popped = await open(tester, position: 1, total: 1);
      expect(find.text("Live"), findsOneWidget);
      expect(find.text("DJ"), findsOneWidget);
      expect(find.text("Mix"), findsOneWidget);
      expect(find.text("http://radio.example/stream"), findsOneWidget);
      await tester.tap(find.text(text.close));
      await tester.pumpAndSettle();
      expect(popped, [true]);
    });

    testWidgets("a picked file's content address is not shown", (
      tester,
    ) async {
      await open(
        tester,
        position: 1,
        total: 1,
        location: "content://media/external/video/1",
      );
      expect(find.text("Live"), findsOneWidget);
      expect(find.text("content://media/external/video/1"), findsNothing);
    });

    testWidgets("goes on with Next while there are more", (tester) async {
      final popped = await open(tester, position: 1, total: 3);
      expect(find.text(text.mobileFileInfoProgress(1, 3)), findsOneWidget);
      await tester.tap(find.text(text.mobileFileInfoNext));
      await tester.pumpAndSettle();
      expect(popped, [true]);
    });

    testWidgets("a cover that cannot be read is left out", (tester) async {
      await open(
        tester,
        position: 1,
        total: 1,
        cover: (_) async => throw Exception("no cover"),
      );
      expect(find.byType(Image), findsNothing);
    });

    testWidgets("a cover is shown above", (tester) async {
      await open(
        tester,
        position: 1,
        total: 1,
        cover: (_) async => Uint8List.fromList([1, 2, 3]),
      );
      expect(find.byType(Image), findsOneWidget);
    });
  });
}
