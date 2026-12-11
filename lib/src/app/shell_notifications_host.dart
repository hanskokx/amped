import "dart:typed_data";

import "package:amped_library/amped_library.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_wasabi/amped_wasabi.dart";

import "../player/player_state.dart";
import "notification_view.dart" show NotificationText;

/// A modern skin's notifier options, which its scripts keep.
class ScriptsSkinNotifier implements SkinNotifierControl {
  const ScriptsSkinNotifier(this._scripts);

  final WasabiScriptRuntime _scripts;

  @override
  bool hasOption(String name) => _scripts.hasConfigAttribute(name);

  @override
  String? option(String name) => _scripts.configAttribute(name);

  @override
  void setOption(String name, String value) =>
      _scripts.setConfigAttribute(name, value);
}

/// What notifications ask of the player, the sources and the skin that is on.
class ShellNotificationsHost implements NotificationsHost {
  ShellNotificationsHost({
    required this.player,
    required this._scripts,
    required this._ownsNotifier,
    required this._readCover,
    required this._sourceTags,
  });

  final PlayerState player;
  final WasabiScriptRuntime? Function() _scripts;
  final bool Function() _ownsNotifier;
  final Future<Uint8List?> Function(String location) _readCover;

  /// What the loaded sources know of the item at a location.
  final TrackTags? Function(String location) _sourceTags;

  @override
  SkinNotifierControl? get skinNotifier {
    final scripts = _scripts();
    return scripts == null ? null : ScriptsSkinNotifier(scripts);
  }

  @override
  bool get ownsNotifier => _ownsNotifier();

  @override
  Future<SystemNotice> noticeFor(Object item) async {
    final entry = item as PlaylistEntry;
    final playlist = player.playlist;
    final text = NotificationText.of(
      entry,
      playlist.current,
      playlist.length,
      tags: _sourceTags(entry.location),
    );
    final artwork = entry.isUrl && !entry.isSource
        ? null
        : await _readCover(entry.location);
    return SystemNotice(
      title: text.title,
      body: [?text.artist, ?text.album].join("\n"),
      artwork: artwork,
    );
  }

  @override
  Future<void> openItems(List<String> locations, {required bool play}) async {
    final first = await player.playlist.add(locations);
    if (play && first >= 0) await player.playIndex(first);
  }
}
