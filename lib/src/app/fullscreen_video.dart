import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "../common/amped_dialog.dart";
import "amped_shell.dart";
import "fullscreen_video_controls.dart";
import "idle_controls.dart";
import "video_cast_button.dart";
import "video_view.dart";

/// The video filling the screen, with Plex-style controls that fade in when
/// the mouse moves and out when it rests. Space pauses and resumes, Escape
/// or a double-click leaves.
class FullscreenVideo extends StatefulWidget {
  const FullscreenVideo({required this.shell, super.key});

  final AmpedShell shell;

  /// How long the controls stay after the mouse last moved.
  static const Duration idleTime = Duration(seconds: 3);

  @override
  State<FullscreenVideo> createState() => _FullscreenVideoState();
}

class _FullscreenVideoState extends State<FullscreenVideo> {
  late final IdleControls _controls = IdleControls(
    idleTime: FullscreenVideo.idleTime,
    held: () => _picker != VideoPicker.none,
  );
  VideoPicker _picker = VideoPicker.none;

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

  void _pick(VideoPicker picker) {
    setState(() => _picker = picker);
    _controls.wake();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final player = widget.shell.player;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape && event is KeyDownEvent) {
      widget.shell.videoWindow.toggleFullscreen();
    } else if (key == LogicalKeyboardKey.space && event is KeyDownEvent) {
      player.pause();
    } else if (key == LogicalKeyboardKey.keyX && event is KeyDownEvent) {
      // Stop, and leave the fullscreen window if stopping left it open.
      player.stop();
      if (widget.shell.dialogManager.windows[AmpedDialog.video] != null) {
        widget.shell.videoWindow.toggleFullscreen();
      }
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      player.seekBy(-videoJump);
    } else if (key == LogicalKeyboardKey.arrowRight) {
      player.seekBy(videoJump);
    } else {
      return KeyEventResult.ignored;
    }
    _controls.wake();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: _key,
      child: ValueListenableBuilder(
        valueListenable: _controls,
        builder: (context, shown, child) => MouseRegion(
          cursor: shown ? MouseCursor.defer : SystemMouseCursors.none,
          onHover: (_) => _controls.wake(),
          child: child,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            VideoView(shell: widget.shell),
            // A press outside the open list closes it.
            if (_picker != VideoPicker.none)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _pick(VideoPicker.none),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: IgnorePointer(
                child: IdleFade(
                  controls: _controls,
                  child: VideoTitleOverlay(shell: widget.shell, fontSize: 22),
                ),
              ),
            ),
            Positioned(
              right: 16,
              top: 12,
              child: IdleFade(
                controls: _controls,
                child: VideoCastButton(
                  shell: widget.shell,
                  onActivity: _controls.wake,
                ),
              ),
            ),
            Center(
              child: IdleFade(
                controls: _controls,
                child: VideoPlayButton(shell: widget.shell, size: 120),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IdleFade(
                controls: _controls,
                child: VideoControls(
                  shell: widget.shell,
                  picker: _picker,
                  onPickerChanged: _pick,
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
