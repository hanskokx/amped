import "package:amped/src/mobile/device_bridge.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel("amped/device");
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test("stages, commits and discards an Android tag write", () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == "prepareTagWrite") {
        return {"path": "/cache/tag-writes/edit.flac", "needsCommit": true};
      }
      return null;
    });
    final bridge = DeviceBridge(channel);

    final staged = await bridge.prepareTagWrite("/music/edit.flac");
    await bridge.commitTagWrite("/music/edit.flac", staged.path);
    await bridge.cancelTagWrite(staged.path);

    expect(staged.path, "/cache/tag-writes/edit.flac");
    expect(staged.needsCommit, isTrue);
    expect(calls.map((call) => call.method), [
      "prepareTagWrite",
      "commitTagWrite",
      "cancelTagWrite",
    ]);
    expect(calls[1].arguments, {
      "path": "/music/edit.flac",
      "stagedPath": staged.path,
    });
    expect(calls[2].arguments, {"stagedPath": staged.path});
  });
}
