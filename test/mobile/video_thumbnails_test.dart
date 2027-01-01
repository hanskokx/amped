import "dart:io";
import "dart:typed_data";

import "package:amped/src/mobile/video_thumbnails.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Directory root;
  late Directory folder;
  late List<String> asked;
  Uint8List? frame;

  setUp(() {
    root = Directory.systemTemp.createTempSync("video_thumbnails");
    // The frames are kept apart from the videos themselves.
    folder = Directory("${root.path}/frames");
    asked = [];
    frame = Uint8List.fromList([1, 2, 3]);
  });

  tearDown(() => root.deleteSync(recursive: true));

  VideoThumbnails thumbnails() => VideoThumbnails(
    folder: () async => folder.path,
    readFrame: (address) async {
      asked.add(address);
      return frame;
    },
  );

  test("reads a frame once and keeps it on disk", () async {
    final thumbs = thumbnails();
    expect(await thumbs.frameOf("${root.path}/a.mp4"), [1, 2, 3]);
    // The second cover is the frame kept on disk, not a new read.
    expect(await thumbs.frameOf("${root.path}/a.mp4"), [1, 2, 3]);
    expect(asked, hasLength(1));
    final kept = folder.listSync().whereType<File>();
    expect(kept, hasLength(1));
    expect(await kept.single.readAsBytes(), [1, 2, 3]);
  });

  test("a content address loses the name it carries after a #", () async {
    final thumbs = thumbnails();
    expect(
      await thumbs.frameOf("content://media/external/video/7#Heat.mkv"),
      [1, 2, 3],
    );
    expect(asked, ["content://media/external/video/7"]);
    // The name is not part of the video: the same frame serves another.
    expect(
      await thumbs.frameOf("content://media/external/video/7#Alien.mkv"),
      [1, 2, 3],
    );
    expect(asked, hasLength(1));
  });

  test("a changed video is read again, and its old frame dropped", () async {
    final video = File("${root.path}/a.mp4")..writeAsBytesSync([0]);
    video.setLastModifiedSync(DateTime.fromMillisecondsSinceEpoch(1000));
    final thumbs = thumbnails();
    expect(await thumbs.frameOf(video.path), [1, 2, 3]);
    video.setLastModifiedSync(DateTime.fromMillisecondsSinceEpoch(2000));
    expect(await thumbs.frameOf(video.path), [1, 2, 3]);
    expect(asked, [video.path, video.path]);
    // The video itself, and the frame of its newer date.
    final kept = folder.listSync().whereType<File>();
    expect(kept, hasLength(1));
  });

  test("no frame read leaves nothing behind", () async {
    frame = null;
    final thumbs = thumbnails();
    expect(await thumbs.frameOf("${root.path}/a.mp4"), isNull);
    expect(folder.existsSync(), isFalse);
  });
}
