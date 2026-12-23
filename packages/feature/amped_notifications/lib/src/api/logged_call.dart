import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";

/// [call] as a `Result`. When it fails, [message] is logged for [module] too.
Future<Result<T, AppError>> loggedCall<T>(
  String module,
  String message,
  Future<T> Function() call,
) async {
  final result = await guard(call);
  if (result.isFailure) {
    Arcane.log(
      message,
      metadata: {"error": result.error.message},
      level: Level.warning,
      module: module,
    );
  }
  return result;
}
