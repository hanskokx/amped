import "dart:async";
import "dart:convert";

import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";

/// How downloads behave, for every source: when they may run, and what a
/// podcast subscribed to from now on starts with.
class DownloadSettings extends ChangeNotifier {
  DownloadSettings(this.store) {
    try {
      final saved = store.getString(storeKey);
      if (saved == null) return;
      final json = jsonDecode(saved) as Map<String, dynamic>;
      _wifiOnly = json["wifiOnly"] as bool? ?? _wifiOnly;
      _limitBytes = json["limitBytes"] as int? ?? _limitBytes;
      _autoDownload = json["autoDownload"] as bool? ?? _autoDownload;
      _keepEpisodes = json["keepEpisodes"] as int? ?? _keepEpisodes;
      _deletePlayed = json["deletePlayed"] as bool? ?? _deletePlayed;
    } on Object {
      // Unreadable settings are the usual ones.
    }
  }

  final KeyValueStore store;

  static const storeKey = "downloads.settings";

  /// The limits offered, in bytes; 0 is none.
  static const limitChoices = [
    0,
    1 << 30,
    2 << 30,
    5 << 30,
    10 << 30,
    25 << 30,
  ];

  bool _wifiOnly = false;
  int _limitBytes = 0;
  bool _autoDownload = false;
  int _keepEpisodes = 5;
  bool _deletePlayed = false;

  /// Whether downloads wait while the connection is a metered one.
  bool get wifiOnly => _wifiOnly;

  /// How much the downloads may take before automatic ones wait; 0 is no
  /// limit. A download asked for by hand is never held by it.
  int get limitBytes => _limitBytes;

  /// Whether a new podcast subscription downloads its new episodes.
  bool get autoDownload => _autoDownload;

  /// How many of them it keeps; 0 keeps them all.
  int get keepEpisodes => _keepEpisodes;

  /// Whether it deletes an episode once played.
  bool get deletePlayed => _deletePlayed;

  void change({
    bool? wifiOnly,
    int? limitBytes,
    bool? autoDownload,
    int? keepEpisodes,
    bool? deletePlayed,
  }) {
    _wifiOnly = wifiOnly ?? _wifiOnly;
    _limitBytes = limitBytes ?? _limitBytes;
    _autoDownload = autoDownload ?? _autoDownload;
    _keepEpisodes = keepEpisodes ?? _keepEpisodes;
    _deletePlayed = deletePlayed ?? _deletePlayed;
    unawaited(
      store.setString(
        storeKey,
        jsonEncode({
          "wifiOnly": _wifiOnly,
          "limitBytes": _limitBytes,
          "autoDownload": _autoDownload,
          "keepEpisodes": _keepEpisodes,
          "deletePlayed": _deletePlayed,
        }),
      ),
    );
    notifyListeners();
  }
}
