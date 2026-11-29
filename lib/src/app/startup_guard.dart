import "dart:async";

import "package:shared_preferences/shared_preferences.dart";

/// Notices a start that didn't finish, such as a crash while a skin was being
/// put on: a mark is saved before anything risky, and taken away once the app
/// has stayed up for a while, or is quit.
class StartupGuard {
  StartupGuard({this.settleAfter = const Duration(seconds: 10)});

  static const _key = "amped.starting";

  /// How long the app has to stay up to count as started.
  final Duration settleAfter;

  Timer? _timer;

  /// Saves the mark, and gives whether the one before was never taken away.
  Future<bool> begin() async {
    _timer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    final unfinished = prefs.getBool(_key) ?? false;
    await prefs.setBool(_key, true);
    return unfinished;
  }

  /// Takes the mark away if the app is still up after [settleAfter].
  void settle() {
    _timer?.cancel();
    _timer = Timer(settleAfter, () => unawaited(finish()));
  }

  /// Takes the mark away now.
  Future<void> finish() async {
    _timer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
