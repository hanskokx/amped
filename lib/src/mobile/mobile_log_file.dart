import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:path_provider/path_provider.dart";

/// The log file of the phone and tablet app and of its background refresh.
/// It is where it can be copied off the device when the app can't be used: on
/// Android in the app's folder on shared storage, which `adb` reads.
abstract final class MobileLogFile {
  /// Opens it for [writer], as [AppLogging.openFile] does. Without a folder to
  /// put it in, the log says so and stays in memory.
  static Future<void> open(
    HostPlatform platform, {
    required String writer,
    Future<Directory?> Function() shared = getExternalStorageDirectory,
    Future<Directory> Function() support = getApplicationSupportDirectory,
  }) async {
    final Result<Directory, AppError> folder = await Guard.run(
      () async => platform == HostPlatform.android
          ? await shared() ??
                (throw const FileSystemException("No shared storage"))
          : await support(),
      module: "MobileLogFile",
      method: "open",
    );
    if (folder.isFailure) return;
    await AppLogging.openFile(
      Directory("${folder.value.path}/logs"),
      writer: writer,
    );
  }
}
