import "dart:async";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../app/video_view.dart";
import "mobile_shell.dart";

/// Whether a drag of [travel] ending at [velocity], both counted in the
/// swipe's direction, is a swipe.
bool isSwipe(double travel, double velocity) => travel >= 48 || velocity >= 300;

/// The gestures on the phone's windowed video: a swipe up or a double tap
/// fills the screen, a long press lists the tracks.
class MobileVideoGestures extends StatefulWidget {
  const MobileVideoGestures({
    required this.shell,
    required this.child,
    super.key,
  });

  final MobileShell shell;
  final Widget child;

  @override
  State<MobileVideoGestures> createState() => _MobileVideoGesturesState();
}

class _MobileVideoGesturesState extends State<MobileVideoGestures> {
  double _travel = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onVerticalDragStart: (_) => _travel = 0,
    onVerticalDragUpdate: (details) => _travel += details.delta.dy,
    onVerticalDragEnd: (details) {
      if (isSwipe(-_travel, -(details.primaryVelocity ?? 0))) {
        widget.shell.showFullscreenVideo();
      }
    },
    onDoubleTap: widget.shell.showFullscreenVideo,
    onLongPress: widget.shell.showVideoTracks,
    child: widget.child,
  );
}

/// The playing video on the whole screen, turned to suit its shape. A swipe
/// down, or going back, returns to the window.
class MobileFullscreenVideo extends StatefulWidget {
  const MobileFullscreenVideo({required this.shell, super.key});

  final MobileShell shell;

  /// How long the controls stay after a touch.
  static const controlsTime = Duration(seconds: 3);

  @override
  State<MobileFullscreenVideo> createState() => _MobileFullscreenVideoState();
}

class _MobileFullscreenVideoState extends State<MobileFullscreenVideo> {
  double _travel = 0;
  bool _controls = false;
  bool _leaving = false;
  bool? _wide;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    widget.shell.player.addListener(_changed);
    widget.shell.player.video?.addListener(_changed);
    unawaited(
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
    );
    _turn();
  }

  @override
  void dispose() {
    _hide?.cancel();
    widget.shell.player.removeListener(_changed);
    widget.shell.player.video?.removeListener(_changed);
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    unawaited(SystemChrome.setPreferredOrientations(const []));
    super.dispose();
  }

  /// Turns the screen to the picture's shape, once it is known.
  void _turn() {
    final size = widget.shell.player.video?.videoSize;
    if (size == null) return;
    final wide = size.width > size.height;
    if (wide == _wide) return;
    _wide = wide;
    unawaited(
      SystemChrome.setPreferredOrientations(
        wide
            ? const [
                DeviceOrientation.landscapeLeft,
                DeviceOrientation.landscapeRight,
              ]
            : const [DeviceOrientation.portraitUp],
      ),
    );
  }

  void _changed() {
    final player = widget.shell.player;
    final entry = player.playlist.currentEntry;
    if (!(player.playing || player.paused) ||
        entry == null ||
        !Playlist.isVideo(entry.location)) {
      _leave();
      return;
    }
    _turn();
    setState(() {});
  }

  void _leave() {
    if (_leaving || !mounted) return;
    final route = ModalRoute.of(context)!;
    // Already on its way out, by Back.
    if (!route.isActive) return;
    _leaving = true;
    // A sheet may be open above this page.
    Navigator.of(context)
      ..popUntil((other) => other == route)
      ..pop();
  }

  void _showControls() {
    _hide?.cancel();
    _hide = Timer(MobileFullscreenVideo.controlsTime, () {
      if (mounted) setState(() => _controls = false);
    });
    setState(() => _controls = true);
  }

  void _act(VoidCallback action) {
    action();
    _showControls();
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final player = shell.player;
    final text = shell.localizations;
    final length = player.durationSec.toDouble();
    // The subtitles button only when the video has subtitles to pick.
    final subtitles = player.video?.subtitles ?? const [];
    return ColoredBox(
      color: Colors.black,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _showControls,
        onVerticalDragStart: (_) => _travel = 0,
        onVerticalDragUpdate: (details) => _travel += details.delta.dy,
        onVerticalDragEnd: (details) {
          if (isSwipe(_travel, details.primaryVelocity ?? 0)) _leave();
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            VideoPicture(
              video: player.video,
              soundOnly: player.videoSoundOnly,
            ),
            if (_controls)
              Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(
                  child: PlatformMaterial(
                    color: Colors.black54,
                    child: IconTheme(
                      data: const IconThemeData(color: Colors.white),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (length > 0)
                            PlatformSlider(
                              max: length,
                              value: player.elapsedSec.toDouble().clamp(
                                0,
                                length,
                              ),
                              onChanged: (value) => _act(
                                () => player.seekTo(
                                  Duration(seconds: value.round()),
                                ),
                              ),
                            ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              PlatformIconButton(
                                tooltip: text.previous,
                                icon: const PlatformGlyph(Icons.skip_previous),
                                onPressed: () => _act(player.prev),
                              ),
                              PlatformIconButton(
                                tooltip: player.playing
                                    ? text.pause
                                    : text.play,
                                icon: PlatformGlyph(
                                  player.playing
                                      ? Icons.pause
                                      : Icons.play_arrow,
                                ),
                                // The Play button restarts a playing track.
                                onPressed: () => _act(
                                  player.playing
                                      ? player.pause
                                      : player.togglePlay,
                                ),
                              ),
                              PlatformIconButton(
                                tooltip: text.next,
                                icon: const PlatformGlyph(Icons.skip_next),
                                onPressed: () => _act(player.next),
                              ),
                              if (subtitles.isNotEmpty)
                                PlatformIconButton(
                                  tooltip: text.videoSubtitles,
                                  icon: const PlatformGlyph(Icons.subtitles),
                                  onPressed: shell.showVideoSubtitles,
                                ),
                              PlatformIconButton(
                                tooltip: text.mobileExitFullScreen,
                                icon: const PlatformGlyph(
                                  Icons.fullscreen_exit,
                                ),
                                onPressed: _leave,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
