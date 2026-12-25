import "package:amped_classic_skin/amped_classic_skin.dart" show skipJump;
import "package:amped_visualization/amped_visualization.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "amped_shell.dart";
import "amped_shortcuts.dart";
import "fullscreen_video_controls.dart";
import "idle_controls.dart";

/// The visualization filling the screen, with the video's controls fading in
/// when the mouse moves and out when it rests, plus buttons that change the
/// visualization. The
/// app's playback keys work here; Space also shows the controls as it pauses,
/// and hides them as it resumes.
class FullscreenVisualizer extends StatefulWidget {
  const FullscreenVisualizer({required this.shell, super.key});

  final AmpedShell shell;

  /// How long the controls stay after the mouse last moved.
  static const Duration idleTime = Duration(seconds: 3);

  @override
  State<FullscreenVisualizer> createState() => _FullscreenVisualizerState();
}

class _FullscreenVisualizerState extends State<FullscreenVisualizer> {
  final IdleControls _controls = IdleControls(
    idleTime: FullscreenVisualizer.idleTime,
  );

  @override
  void initState() {
    super.initState();
    _controls.wake();
  }

  @override
  void dispose() {
    _controls.dispose();
    super.dispose();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final player = widget.shell.player;
    if (event.logicalKey == LogicalKeyboardKey.space) {
      // Held down, it would flicker.
      if (event is KeyRepeatEvent) return KeyEventResult.handled;
      if (player.playing) {
        player.pause();
        _controls.show();
      } else {
        player.paused ? player.pause() : player.togglePlay();
        _controls.hide();
      }
      return KeyEventResult.handled;
    }
    for (final entry in transportKeys(widget.shell).entries) {
      if (!entry.key.accepts(event, HardwareKeyboard.instance)) continue;
      entry.value();
      _controls.wake();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final vis = shell.vis;
    return Focus(
      autofocus: true,
      onKeyEvent: _key,
      child: MouseRegion(
        onHover: (_) => _controls.wake(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ValueListenableBuilder(
              valueListenable: _controls,
              builder: (context, shown, _) =>
                  VisFlow(host: vis, fullscreen: true, showPointer: shown),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: IgnorePointer(
                child: IdleFade(
                  controls: _controls,
                  child: VideoTitleOverlay(shell: shell, fontSize: 22),
                ),
              ),
            ),
            Center(
              child: IdleFade(
                controls: _controls,
                child: VideoPlayButton(shell: shell, size: 120),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IdleFade(
                controls: _controls,
                child: VideoControls(
                  shell: shell,
                  visualizer: vis,
                  jump: skipJump,
                  onStop: shell.player.stop,
                  onExit: () => vis.setFullscreen(false),
                  onActivity: _controls.wake,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
