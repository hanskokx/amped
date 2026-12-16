import "dart:async";
import "dart:typed_data";
import "dart:ui" as ui;
import "dart:ui" show Locale;

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_logging/amped_logging.dart";
import "package:flutter/foundation.dart" show VoidCallback;
import "package:window_dock/window_dock.dart";

import "../generated/system_tray_localizations.dart";

/// The longest title or artist line the tray menu shows; a longer one would
/// make the whole menu as wide.
const int _maxLineLength = 48;

/// The width in pixels the cover is scaled to for the menu.
const int _artworkSize = 160;

/// [seconds] as `m:ss`, or `h:mm:ss` from an hour up.
String trayClock(int seconds) {
  final total = seconds < 0 ? 0 : seconds;
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final rest = (total % 60).toString().padLeft(2, "0");
  return hours > 0
      ? "$hours:${minutes.toString().padLeft(2, "0")}:$rest"
      : "$minutes:$rest";
}

/// A text progress bar: `1:24 ▰▰▰▰▱▱▱▱▱▱▱▱ 3:32`. Without a known
/// [durationSec] (a station) it is the elapsed time alone.
String trayProgressText(
  int elapsedSec,
  int? durationSec, {
  int cells = 12,
}) {
  if (durationSec == null || durationSec <= 0) return trayClock(elapsedSec);
  final filled = (elapsedSec / durationSec * cells).round().clamp(0, cells);
  final bar = "▰" * filled + "▱" * (cells - filled);
  return "${trayClock(elapsedSec)} $bar ${trayClock(durationSec)}";
}

String _shorten(String text) => text.length <= _maxLineLength
    ? text
    : "${text.substring(0, _maxLineLength - 1).trimRight()}…";

/// The now-playing and transport entries at the top of the tray menu, ending
/// in a separator: one [NativeMenuItem.card] when [asCard] (where the menu can
/// show a view), otherwise text rows.
///
/// [title] and [subtitle] describe the current track (both null when there
/// is none). The transport rows are disabled without a track to play
/// ([hasTracks]). The progress row is [NativeMenuItem.live]: it is updated
/// in place every second.
List<NativeMenuItem> trayMiniPlayerItems({
  required AppLocalizations localizations,
  required String? title,
  required String? subtitle,
  required Uint8List? artwork,
  required bool playing,
  required bool paused,
  required bool hasTracks,
  required bool shuffle,
  required int repeatMode,
  required int elapsedSec,
  required int? durationSec,
  required bool showProgress,
  required bool showArtwork,
  required bool asCard,
  required VoidCallback onTogglePlay,
  required VoidCallback onPrevious,
  required VoidCallback onNext,
  required VoidCallback onShuffle,
  required VoidCallback onRepeat,
  int? accent,
}) {
  final hasTrack = title != null;
  final l10n = lookupSystemTrayLocalizations(
    Locale(localizations.localeName.split("_").first),
  );
  if (asCard) {
    return [
      NativeMenuItem.card(
        NativePlayerCard(
          title: _shorten(hasTrack ? title : l10n.nothingPlaying),
          subtitle: hasTrack && subtitle != null && subtitle.isNotEmpty
              ? _shorten(subtitle)
              : null,
          artwork: showArtwork && hasTrack ? artwork : null,
          showArtwork: showArtwork,
          showProgress: showProgress,
          playing: playing,
          shuffle: shuffle,
          repeatMode: repeatMode,
          hasTracks: hasTracks,
          elapsedSec: hasTrack && (playing || paused) ? elapsedSec : 0,
          durationSec: hasTrack ? durationSec : null,
          accent: accent,
          onPrevious: onPrevious,
          onTogglePlay: onTogglePlay,
          onNext: onNext,
          onShuffle: onShuffle,
          onRepeat: onRepeat,
        ),
      ),
      const NativeMenuItem.separator(),
    ];
  }
  return [
    NativeMenuItem(
      label: _shorten(hasTrack ? title : l10n.nothingPlaying),
      icon: hasTrack ? artwork : null,
      enabled: false,
    ),
    if (subtitle != null && subtitle.isNotEmpty)
      NativeMenuItem(label: _shorten(subtitle), enabled: false),
    if (showProgress && hasTrack && (playing || paused))
      NativeMenuItem(
        label: trayProgressText(elapsedSec, durationSec),
        enabled: false,
        live: true,
      ),
    const NativeMenuItem.separator(),
    NativeMenuItem(
      label: playing ? localizations.pause : localizations.play,
      enabled: hasTracks,
      onSelected: onTogglePlay,
    ),
    NativeMenuItem(
      label: localizations.previous,
      enabled: hasTracks,
      onSelected: onPrevious,
    ),
    NativeMenuItem(
      label: localizations.next,
      enabled: hasTracks,
      onSelected: onNext,
    ),
    NativeMenuItem(
      label: localizations.shuffle,
      checkable: true,
      checked: shuffle,
      onSelected: onShuffle,
    ),
    NativeMenuItem(
      label: localizations.repeat,
      checkable: true,
      checked: repeatMode != 0,
      onSelected: onRepeat,
    ),
    const NativeMenuItem.separator(),
  ];
}

/// The cover of the current track, scaled down to a menu icon.
class TrayArtwork {
  TrayArtwork({required this.read, required this.changed});

  /// Reads the cover of the file or stream at a location.
  final Future<Uint8List?> Function(String location) read;

  /// Called when the cover of the current location has loaded.
  final VoidCallback changed;

  String? _location;
  Uint8List? _png;
  int _generation = 0;

  /// The scaled cover of [location] as PNG bytes, or null while it loads or
  /// when there is none. Asking for a new location starts loading its cover.
  Uint8List? of(String? location) {
    if (location != _location) {
      _location = location;
      _png = null;
      _generation++;
      if (location != null) unawaited(_load(location, _generation));
    }
    return _png;
  }

  Future<void> _load(String location, int generation) async {
    try {
      final bytes = await read(location);
      if (bytes == null || generation != _generation) return;
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: _artworkSize,
      );
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      frame.image.dispose();
      codec.dispose();
      if (data == null || generation != _generation) return;
      _png = data.buffer.asUint8List();
      changed();
    } on Object catch (error) {
      Arcane.log(
        "Could not prepare the cover for the tray menu",
        metadata: {"location": location, "error": "$error"},
        level: Level.warning,
        module: "Tray",
      );
    }
  }
}
