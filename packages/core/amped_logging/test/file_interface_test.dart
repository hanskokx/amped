import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final originalPrint = debugPrint;
  final originalOnError = PlatformDispatcher.instance.onError;
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync("amped_log"));

  tearDown(() {
    debugPrint = originalPrint;
    PlatformDispatcher.instance.onError = originalOnError;
    Arcane.logger.reset();
    folder.deleteSync(recursive: true);
  });

  String read(String name) => File("${folder.path}/$name").readAsStringSync();

  test("writes events at once, from info up", () {
    FileInterface(folder)
      ..log("noise", level: Level.debug)
      ..log("opened", level: Level.info, metadata: {"module": "M"});
    expect(read("amped.log"), contains("[M] opened"));
    expect(read("amped.log"), isNot(contains("noise")));
  });

  test("keeps one older file once the log is full", () {
    final log = FileInterface(folder, maxBytes: 100);
    for (var i = 0; i < 10; i++) {
      log.log("event $i ${"x" * 60}", level: Level.info);
    }
    expect(read("amped.log"), contains("event 9"));
    expect(read("amped.1.log"), contains("event 8"));
    expect(folder.listSync(), hasLength(2));
  });

  test("a folder that can't be written to doesn't throw", () {
    final file = File("${folder.path}/taken")..createSync();
    FileInterface(Directory(file.path)).log("lost", level: Level.error);
  });

  test("the app's file takes masked events and framework errors", () async {
    final original = FlutterError.onError;
    final shown = <FlutterErrorDetails>[];
    FlutterError.onError = shown.add;
    addTearDown(() => FlutterError.onError = original);

    await AppLogging.init();
    await AppLogging.keepFile(folder);
    Arcane.log("signed in token=abc123", level: Level.info);
    FlutterError.reportError(
      FlutterErrorDetails(exception: StateError("broken layout")),
    );

    final text = read("amped.log");
    expect(text, contains("signed in"));
    expect(text, isNot(contains("abc123")));
    expect(text, contains("broken layout"));
    expect(shown, hasLength(1));
  });
}
