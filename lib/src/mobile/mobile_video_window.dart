import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter/widgets.dart";

import "../app/video_view.dart";
import "mobile_fullscreen_video.dart";
import "mobile_shell.dart";

/// How tall the phone's Video window [width] skin pixels wide is: the frame
/// around a picture in the shape of [picture] (16:9 while unknown), which is
/// never taller than it is wide.
double mobileVideoHeight(double width, Size? picture) {
  final inner = width - videoWindowInsets.horizontal;
  final aspect = picture == null ? 16 / 9 : picture.width / picture.height;
  return videoWindowInsets.vertical +
      min(inner / aspect, inner).roundToDouble();
}

/// The classic Video window as the phone shows it.
class MobileVideoWindow extends StatelessWidget {
  const MobileVideoWindow({required this.shell, super.key});

  final MobileShell shell;

  @override
  Widget build(BuildContext context) {
    final player = shell.player;
    final video = player.video;
    return ListenableBuilder(
      listenable: Listenable.merge([?video, player]),
      builder: (context, _) {
        final size = video?.videoSize;
        final shown = (video?.active ?? false) && size != null;
        final entry = player.playlist.currentEntry;
        return VideoWindow(
          host: shell,
          title: shown ? entry?.playingTitle ?? "" : "",
          time: shown
              ? ClassicVideoWindow.playbackTime(
                  Duration(seconds: player.elapsedSec),
                  Duration(seconds: player.durationSec),
                )
              : "",
          badge: shown ? VideoSizeClass.of(size).label : "",
          onFullscreen: shown ? shell.showFullscreenVideo : null,
          // A phone's screen sets the size, so there is no 1x or 2x.
          zoomButtons: false,
          onTv: shell.showLibrary,
          onMisc: shell.showVideoTracks,
          content: MobileVideoGestures(
            shell: shell,
            child: ColoredBox(
              color: const Color(0xFF000000),
              child: VideoPicture(
                video: video,
                soundOnly: player.videoSoundOnly,
              ),
            ),
          ),
        );
      },
    );
  }
}
