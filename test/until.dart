import "dart:async";

import "package:flutter/foundation.dart";

/// Waits until [done], asked now and each time [source] tells of a change.
///
/// For what files, the database or the start of the app hold up:
/// `pumpEventQueue` waits for none of them.
Future<void> until(Listenable source, bool Function() done) async {
  if (done()) return;
  final completer = Completer<void>();
  void check() {
    if (!completer.isCompleted && done()) completer.complete();
  }

  source.addListener(check);
  try {
    await completer.future;
  } finally {
    source.removeListener(check);
  }
}
