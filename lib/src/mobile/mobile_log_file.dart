import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:path_provider/path_provider.dart";

/// The log file of the phone and tablet app and of its background refresh.
/// It is where it can be copied off the device when the app can't be used: on
/// Android in the app's folder on shared storage, which `adb` reads.
abstract final class MobileLogFile {
  /// Opens it for [writer], as [AppLogging.openFile] does. When there is no
  /// folder to put it in, whatever the reason, the log says so and stays in
  /// memory.
  static Future<void> open(
    HostPlatform platform, {
    required String writer,
    Future<Directory?> Function() shared = getExternalStorageDirectory,
    Future<Directory> Function() support = getApplicationSupportDirectory,
  }) async {
    try {
      final Directory folder = platform == HostPlatform.android
          ? await shared() ??
                (throw const FileSystemException("No shared storage"))
          : await support();
      AppLogging.openFile(Directory("${folder.path}/logs"), writer: writer);
    } on Object catch (error, stackTrace) {
      // Not even a bug here may keep the app from starting.
      Arcane.log(
        "Could not find the folder of the log file",
        metadata: {"writer": writer, "error": "$error"},
        level: Level.warning,
        module: "MobileLogFile",
        method: "open",
        stackTrace: stackTrace,
      );
    }
  }
}
