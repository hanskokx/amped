import "package:amped_logging/amped_logging.dart";
import "package:flutter/foundation.dart";

/// Makes a control's handler say in the log that the control was used.
///
/// A control is named by its `logName`, a fixed identifier such as
/// `playlist.save`, never by its label. Without one nothing is logged.
abstract final class Logged {
  /// [onTap], logging [logName] first. It is [onTap] itself when there is no
  /// name, and null when there is no handler, so a control stays disabled.
  static VoidCallback? tap(String? logName, VoidCallback? onTap) {
    if (logName == null || onTap == null) return onTap;
    return () {
      _log(logName);
      onTap();
    };
  }

  /// As [tap], for a handler that is given a value. The value is logged only
  /// when it is a boolean, a number or an enum, which hold nothing the user
  /// typed. A drag is logged by passing its end handler, not each update.
  static ValueChanged<T>? change<T>(
    String? logName,
    ValueChanged<T>? onChanged,
  ) {
    if (logName == null || onChanged == null) return onChanged;
    return (value) {
      _log(logName, value);
      onChanged(value);
    };
  }

  static void _log(String control, [Object? value]) => Arcane.log(
    "A control was used",
    level: Level.info,
    module: "Logged",
    method: "use",
    skipAutodetection: true,
    metadata: {
      "control": control,
      "value": ?switch (value) {
        bool() || num() => value,
        Enum() => value.name,
        _ => null,
      },
    },
  );
}
