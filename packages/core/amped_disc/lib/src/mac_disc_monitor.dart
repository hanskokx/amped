import "dart:async";
import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:flutter/foundation.dart";
import "package:path/path.dart" as p;
import "package:xml/xml.dart";

import "audio_toc.dart";
import "disc_monitor.dart";
import "inserted_disc.dart";

/// Finds the discs macOS has mounted under `/Volumes`. An audio CD is a
/// volume with a `.TOC.plist` file, which lists the start of every track.
class MacDiscMonitor extends ChangeNotifier implements DiscMonitor {
  MacDiscMonitor({
    this.volumes = "/Volumes",
    this.interval = const Duration(seconds: 3),
  });

  /// The folder the system mounts volumes in.
  final String volumes;

  final Duration interval;

  /// What the table of contents file is called.
  static const tocFile = ".TOC.plist";

  List<InsertedDisc> _discs = const [];
  Timer? _timer;
  bool _disposed = false;

  @override
  List<InsertedDisc> get value => _discs;

  @override
  void start() {
    _timer ??= Timer.periodic(interval, (_) => unawaited(refresh()));
    unawaited(refresh());
  }

  @override
  Future<void> refresh() async {
    final found = <InsertedDisc>[];
    try {
      final root = Directory(volumes);
      if (await root.exists()) {
        await for (final entry in root.list(followLinks: false)) {
          final disc = await _read(entry.path);
          if (disc != null) found.add(disc);
        }
      }
    } on FileSystemException catch (error) {
      Arcane.log(
        "Could not list the volumes",
        level: Level.warning,
        module: "MacDiscMonitor",
        metadata: {"error": "$error"},
      );
      return;
    }
    if (_disposed) return;
    found.sort((a, b) => a.mountPath.compareTo(b.mountPath));
    if (listEquals(found, _discs)) return;
    _discs = found;
    notifyListeners();
  }

  Future<InsertedDisc?> _read(String path) async {
    final file = File(p.join(path, tocFile));
    try {
      if (!await file.exists()) return null;
      final toc = parseToc(await file.readAsString());
      if (toc == null) return null;
      return InsertedDisc(
        mountPath: path,
        volumeName: p.basename(path),
        audio: toc,
      );
    } on FileSystemException {
      return null;
    }
  }

  /// The audio table of contents in the text of a `.TOC.plist`, or null when
  /// it holds no audio track.
  @visibleForTesting
  static AudioToc? parseToc(String plist) {
    final Object? root;
    try {
      root = _value(XmlDocument.parse(plist).rootElement.childElements.first);
    } on Object {
      return null;
    }
    if (root is! Map) return null;
    final sessions = root["Sessions"];
    if (sessions is! List || sessions.isEmpty) return null;
    final session = sessions.first;
    if (session is! Map) return null;
    final entries = session["Track Array"];
    final leadOut = session["Leadout Block"];
    if (entries is! List || leadOut is! int) return null;
    final tracks = <AudioTocTrack>[];
    for (final entry in entries) {
      if (entry is! Map || entry["Data"] == true) continue;
      final number = entry["Point"];
      final start = entry["Start Block"];
      if (number is int && start is int) {
        // The system counts blocks from the start of the lead-in's two
        // seconds, as disc IDs do.
        tracks.add(
          AudioTocTrack(number: number, startFrame: start - leadInFrames),
        );
      }
    }
    if (tracks.isEmpty) return null;
    tracks.sort((a, b) => a.number.compareTo(b.number));
    return AudioToc(tracks: tracks, leadOutFrame: leadOut - leadInFrames);
  }

  static Object? _value(XmlElement element) {
    switch (element.name.local) {
      case "dict":
        final children = element.childElements.toList();
        return {
          for (var i = 0; i + 1 < children.length; i += 2)
            children[i].innerText: _value(children[i + 1]),
        };
      case "array":
        return [for (final child in element.childElements) _value(child)];
      case "integer":
        return int.tryParse(element.innerText.trim());
      case "true":
        return true;
      case "false":
        return false;
      default:
        return element.innerText;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
