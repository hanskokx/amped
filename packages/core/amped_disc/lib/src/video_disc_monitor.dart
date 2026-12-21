import "dart:async";

import "package:amped_logging/amped_logging.dart";
import "package:flutter/foundation.dart";
import "package:path/path.dart" as p;

import "dvd_mounts.dart";
import "dvd_reader.dart";
import "inserted_disc.dart";

/// Finds the video DVDs the system has mounted: the optical volumes that have
/// a `VIDEO_TS` folder. Each disc is read once while it stays mounted.
class VideoDiscMonitor extends ChangeNotifier
    implements ValueListenable<List<InsertedDisc>> {
  VideoDiscMonitor({
    required this.mounts,
    this.reader = const VideoDvdReader(),
    this.interval = const Duration(seconds: 3),
  });

  /// The monitor of this platform, or null where Amped does not play video
  /// discs (the phones and the web).
  static VideoDiscMonitor? forPlatform() {
    if (kIsWeb) return null;
    return switch (defaultTargetPlatform) {
      TargetPlatform.macOS => VideoDiscMonitor(mounts: macOpticalMounts),
      TargetPlatform.linux => VideoDiscMonitor(mounts: linuxOpticalMounts),
      TargetPlatform.windows => VideoDiscMonitor(mounts: windowsOpticalMounts),
      _ => null,
    };
  }

  /// The optical volumes that are mounted now.
  final Future<List<DiscMount>> Function() mounts;
  final VideoDvdReader reader;
  final Duration interval;

  final Map<String, InsertedDisc?> _known = {};
  List<InsertedDisc> _discs = const [];
  Timer? _timer;
  bool _disposed = false;
  bool _busy = false;

  @override
  List<InsertedDisc> get value => _discs;

  /// Looks for discs now and then at intervals, until [dispose]d.
  void start() {
    _timer ??= Timer.periodic(interval, (_) => unawaited(refresh()));
    unawaited(refresh());
  }

  /// Looks for discs now.
  Future<void> refresh() async {
    if (_busy) return;
    _busy = true;
    try {
      final present = await mounts();
      final keys = {for (final m in present) _key(m)};
      _known.removeWhere((key, _) => !keys.contains(key));
      final found = <InsertedDisc>[];
      for (final mount in present) {
        final key = _key(mount);
        if (!_known.containsKey(key)) {
          final dvd = await reader.read(mount.path);
          _known[key] = dvd == null
              ? null
              : InsertedDisc(
                  mountPath: mount.path,
                  volumeName: mount.label.isEmpty
                      ? p.basename(mount.path)
                      : mount.label,
                  video: dvd,
                );
        }
        final disc = _known[key];
        if (disc != null) found.add(disc);
      }
      if (_disposed) return;
      if (listEquals(
        [for (final d in found) d.video?.id],
        [
          for (final d in _discs) d.video?.id,
        ],
      )) {
        return;
      }
      _discs = found;
      notifyListeners();
    } on Object catch (error) {
      Arcane.log(
        "Could not look for video discs",
        level: Level.warning,
        module: "VideoDiscMonitor",
        metadata: {"error": "$error"},
      );
    } finally {
      _busy = false;
    }
  }

  static String _key(DiscMount mount) => "${mount.path}\u0000${mount.label}";

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
