import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

/// Serves the base skin archive the classic loader needs from this package's
/// tests: it is the classic skin package's `Amped-Classic.wsz`.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Taps that would miss their widget fail the test, as they do everywhere
  // else; see the other packages' configs.
  WidgetController.hitTestWarningShouldBeFatal = true;

  TestWidgetsFlutterBinding.ensureInitialized();

  final base = File(
    "../amped_classic_skin/assets/skins/Amped-Classic.wsz",
  ).readAsBytesSync();
  final assets = <String, Uint8List>{
    "${AmpedClassicSkinLoader.assetFolder}Amped-Classic.wsz": base,
  };
  final manifest = <Object?, Object?>{
    for (final asset in assets.keys)
      asset: [
        <Object?, Object?>{"asset": asset},
      ],
  };
  final encodedManifest = const StandardMessageCodec().encodeMessage(
    manifest,
  )!;

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final delegate = messenger.delegate;
  final previous = messenger.allMessagesHandler;
  messenger.allMessagesHandler = (channel, handler, message) {
    if (channel == "flutter/assets" && message != null) {
      final key = utf8.decode(
        message.buffer.asUint8List(
          message.offsetInBytes,
          message.lengthInBytes,
        ),
      );
      if (key == "AssetManifest.bin") {
        return Future<ByteData?>.value(encodedManifest);
      }
      final asset = assets[key];
      if (asset != null) {
        return Future<ByteData?>.value(ByteData.sublistView(asset));
      }
    }
    if (previous != null) return previous(channel, handler, message);
    return handler?.call(message) ?? delegate.send(channel, message);
  };

  await testMain();
}
