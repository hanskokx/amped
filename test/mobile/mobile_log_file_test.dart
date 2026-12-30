import "dart:io";

import "package:amped/src/mobile/mobile_log_file.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Directory folder;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync("amped_mobile_log");
    AppLogging.recent.clear();
    await Arcane.logger.registerInterface(AppLogging.recent);
  });

  tearDown(() {
    Arcane.logger.reset();
    folder.deleteSync(recursive: true);
  });

  Directory named(String name) => Directory("${folder.path}/$name");

  Future<void> open(
    HostPlatform platform, {
    String writer = "app",
    bool hasStorage = true,
    Error? bug,
  }) => MobileLogFile.open(
    platform,
    writer: writer,
    shared: () async => hasStorage ? named("shared") : null,
    support: () async => bug == null ? named("support") : throw bug,
  );

  bool logged(String parent, String writer) =>
      File("${folder.path}/$parent/logs/$writer.current.a.log").existsSync();

  test("Android's is on shared storage, where adb reads it", () async {
    await open(HostPlatform.android);
    expect(logged("shared", "app"), isTrue);
  });

  test("an iPhone's is in Application Support", () async {
    await open(HostPlatform.ios, writer: "background");
    expect(logged("support", "background"), isTrue);
  });

  test("without a folder the log stays in memory", () async {
    await open(HostPlatform.android, hasStorage: false);
    Arcane.log("kept");
    expect(AppLogging.report(environment: ""), contains("kept"));
    expect(folder.listSync(), isEmpty);
  });

  test("a bug while the folder is looked up does not stop the start", () async {
    await open(HostPlatform.ios, bug: StateError("broken"));
    expect(
      AppLogging.report(environment: ""),
      contains("Could not find the folder of the log file"),
    );
  });
}
