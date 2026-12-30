import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:path_provider/path_provider.dart";

/// The folder the app writes in, asked of the platform once, at startup.
class AppDirectories {
  /// Holds a folder that is already known, such as a test's.
  const AppDirectories({required this.support});

  /// The platform's folder for what the app keeps between runs.
  final Directory support;

  /// Amped's own folder under [support].
  Directory get amped =>
      Directory("${support.path}${Platform.pathSeparator}amped");

  /// Asks the platform for the folder, and gives an [AppError] when it
  /// cannot say.
  static FutureResult<AppDirectories, AppError> resolve({
    Future<Directory> Function() support = getApplicationSupportDirectory,
  }) => Guard.run(
    () async => AppDirectories(support: await support()),
    module: "AppDirectories",
    method: "resolve",
  );
}
