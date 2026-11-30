import "dart:async";
import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:flutter/foundation.dart";
import "package:shared_preferences/shared_preferences.dart";

import "../mobile/device_bridge.dart";

/// What the system says about whether the user is an adult.
enum AgeSignal {
  /// At least 18.
  adult,

  /// Under 18: NSFW skins are not shown at all.
  minor,

  /// No signal: the system has none to give, the user didn't share it, or
  /// asking failed.
  unknown,
}

/// Asks the system for the user's age range. The reply holds a `status`
/// (`shared`, `declined`, `unverified`, `unavailable` or `error`) and, when
/// shared, the range's inclusive `lower` and `upper` ages, either of which
/// can be absent where the range is open.
typedef AgeRangeQuery = Future<Map<String, Object?>?> Function();

/// The age at which NSFW skins may be shown.
const _adultAge = 18;

/// What the [reply] to an [AgeRangeQuery] says. A range reaching both sides
/// of 18 confirms neither.
AgeSignal ageSignalOf(Map<String, Object?>? reply) {
  if (reply?["status"] != "shared") return AgeSignal.unknown;
  final lower = reply?["lower"];
  final upper = reply?["upper"];
  if (upper is int && upper < _adultAge) return AgeSignal.minor;
  if (lower is int && lower >= _adultAge) return AgeSignal.adult;
  return AgeSignal.unknown;
}

/// How skins the library marks NSFW are shown: blurred unless the user turns
/// that off, and not at all to someone the system says is under 18.
///
/// The system is asked only once an NSFW skin is about to be shown, as asking
/// can put up a prompt. The answer is kept for this run only, never saved.
class NsfwSkins extends ChangeNotifier {
  /// Without a [query] there is no age signal to wait for.
  NsfwSkins({AgeRangeQuery? query})
    : _query = query,
      _signal = query == null ? AgeSignal.unknown : null {
    unawaited(_load());
  }

  /// Asks through [bridge] where the system has an age signal: Android, iOS
  /// and macOS. Windows and Linux have none.
  factory NsfwSkins.platform([DeviceBridge? bridge]) => NsfwSkins(
    query: Platform.isAndroid || Platform.isIOS || Platform.isMacOS
        ? (bridge ?? DeviceBridge()).ageRange
        : null,
  );

  static const _blurKey = "blurNsfwSkins";

  final AgeRangeQuery? _query;
  AgeSignal? _signal;
  Future<void>? _checking;

  /// Whether the system has given its final answer for this run.
  bool _settled = false;
  bool _blur = true;
  bool _chosen = false;
  bool _revealed = false;

  /// Whether the saved setting blurs NSFW skins. True until it is read.
  bool get blurSetting => _blur;

  /// Whether NSFW skins are blurred now: the setting says so, and the user
  /// hasn't asked to see them for this run.
  bool get blur => _blur && !_revealed;

  /// Shows NSFW skins sharp until the app quits, leaving the setting alone.
  void reveal() {
    if (!blur) return;
    _revealed = true;
    notifyListeners();
  }

  /// The age signal, or null until the system has been asked and answered.
  AgeSignal? get signal => _signal;

  /// Whether NSFW skins are hidden because the user is under 18.
  bool get underAge => _signal == AgeSignal.minor;

  /// Whether NSFW skins must not show, even blurred: the user is under 18,
  /// or that isn't known yet because the system hasn't answered.
  bool get withheld => _signal == null || underAge;

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_blurKey);
      if (saved == null || _chosen || saved == _blur) return;
      _blur = saved;
      notifyListeners();
    } on Object catch (error) {
      Arcane.log(
        "Could not read the NSFW skin setting",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "NsfwSkins",
      );
    }
  }

  Future<void> setBlur(bool value) async {
    _chosen = true;
    // The switch shows what is on screen, so using it ends a reveal.
    if (value == blur && value == _blur) return;
    _revealed = false;
    _blur = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_blurKey, value);
  }

  /// Asks the system for the age signal, unless it has answered for good. An
  /// answer that could change, after a network failure or while the user has
  /// yet to verify their age, is asked for again by the next call.
  Future<void> checkAge() {
    final query = _query;
    if (query == null || _settled) return Future.value();
    return _checking ??= _ask(query);
  }

  Future<void> _ask(AgeRangeQuery query) async {
    Map<String, Object?>? reply;
    try {
      reply = await query();
    } on Object catch (error) {
      Arcane.log(
        "Could not ask for the age range",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "NsfwSkins",
      );
      reply = const {"status": "error"};
    }
    final status = reply?["status"];
    _settled = status != "error" && status != "unverified";
    _checking = null;
    // A confirmed minor stays one for the rest of the run.
    if (underAge) return;
    final signal = ageSignalOf(reply);
    if (signal == _signal) return;
    _signal = signal;
    notifyListeners();
  }
}
