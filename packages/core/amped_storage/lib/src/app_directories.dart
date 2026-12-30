import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:path_provider/path_provider.dart";

/// The folders the app writes in, asked of the platform once, at startup.
class AppDirectories {
  /// Holds folders that are already known, such as a test's.
  const AppDirectories({required this.support, required this.temporary});

  /// The platform's folder for what the app keeps between runs.
  final Directory support;

  /// The platform's folder for files that may be removed at any time.
  final Directory temporary;

  /// Amped's own folder under [support].
  Directory get amped =>
      Directory("${support.path}${Platform.pathSeparator}amped");

  /// Asks the platform for both folders, and gives an [AppError] when it
  /// cannot say.
  static FutureResult<AppDirectories, AppError> resolve({
    Future<Directory> Function() support = getApplicationSupportDirectory,
    Future<Directory> Function() temporary = getTemporaryDirectory,
  }) => Guard.run(
    () async => AppDirectories(
      support: await support(),
      temporary: await temporary(),
    ),
    module: "AppDirectories",
    method: "resolve",
  );
}
