import "dart:convert";
import "dart:typed_data";

import "package:amped_vis/amped_vis.dart";
import "package:flutter/widgets.dart";

import "../services/vis_host.dart";
import "vis_window.dart";

/// Runs one preset to look at, apart from the visualization the player shows:
/// it saves nothing, and never fills the screen. It follows what is playing,
/// and with nothing playing it plays itself a [demoSignal], under
/// [sampleTitle].
class VisPreviewHost extends VisHost {
  VisPreviewHost(
    super.source, {
    required super.store,
    this.sampleTitle = "Artist - Song",
  });

  /// The demo signal takes a moment to make, so every preview shares one.
  static final StereoSound _demo = demoSignal();

  final Stopwatch _demoTime = Stopwatch()..start();

  /// What stands for the song while the demo signal plays.
  Object _demoSong = Object();

  /// The song's name while the demo signal plays.
  String sampleTitle;

  /// Whether the picture is held as it is.
  bool get held => _held;
  bool _held = false;

  void setHeld(bool value) {
    if (_held == value) return;
    _held = value;
    value ? _demoTime.stop() : _demoTime.start();
    notifyListeners();
  }

  bool get _live => source.playing && !source.paused;

  /// What the running module was built from.
  String? _shown;

  /// Draws [plugin], starting it anew only when its code or settings are not
  /// the ones already running.
  void show(PresetVisPlugin plugin) {
    final shown =
        "${plugin.id}\n${jsonEncode(plugin.saveConfig())}\n"
        "${presetSignature(plugin.preset.source)}";
    if (isRunning && shown == _shown) return;
    _shown = shown;
    present(plugin);
    start();
  }

  /// Starts the preset from the beginning, and its song with it.
  void restart() {
    final plugin = this.plugin;
    if (plugin == null) return;
    _demoSong = Object();
    _demoTime.reset();
    stop();
    start();
    setHeld(false);
  }

  /// Shows the song's title again, as when a song starts.
  void replayTitle() {
    _demoSong = Object();
    _demoTime.reset();
    setHeld(false);
  }

  @override
  String get title => _live ? super.title : sampleTitle;

  @override
  int get positionSeconds =>
      _live ? super.positionSeconds : _demoTime.elapsed.inSeconds;

  @override
  int get lengthSeconds => _live ? super.lengthSeconds : 180;

  @override
  VisInput? input() {
    if (_held) return null;
    if (_live) return super.input();
    final length = _demo.left.length;
    const window = VisFrame.windowSize;
    final at =
        (_demoTime.elapsedMicroseconds * _demo.sampleRate ~/ 1000000) % length;
    Float32List latest(Float32List channel) => Float32List.fromList([
      for (var i = 0; i < window; i++) channel[(at - window + i) % length],
    ]);
    return (
      samples: (latest(_demo.left), latest(_demo.right)),
      song: _demoSong,
      elapsedSec: _demoTime.elapsed.inSeconds,
      playing: true,
      paused: false,
    );
  }

  @override
  bool get takesKeys => false;

  @override
  void setFullscreen(bool value) {}
}

/// [plugin] running in [host] while [active], and stopped otherwise.
class VisPreview extends StatefulWidget {
  const VisPreview({
    required this.host,
    required this.plugin,
    this.active = true,
    super.key,
  });

  final VisPreviewHost host;
  final PresetVisPlugin? plugin;
  final bool active;

  @override
  State<VisPreview> createState() => _VisPreviewState();
}

class _VisPreviewState extends State<VisPreview> {
  bool _due = false;

  /// Starts or stops the preview once the frame is built: doing so tells the
  /// host's listeners, which a build must not.
  void _follow() {
    if (_due) return;
    _due = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _due = false;
      if (!mounted) return;
      final plugin = widget.plugin;
      if (widget.active && plugin != null) {
        widget.host.show(plugin);
      } else {
        widget.host.stop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    _follow();
    return ClipRect(
      child: VisWindowContent(host: widget.host, fullscreen: false),
    );
  }
}
