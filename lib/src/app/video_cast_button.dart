import "package:amped_media_source/amped_media_source.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:flutter/widgets.dart";

import "amped_shell.dart";

/// The [CastButton] over the shell's video. An item of a network share cannot
/// be cast, so there is no button for one, except to end a cast that is on.
class VideoCastButton extends StatelessWidget {
  const VideoCastButton({
    required this.shell,
    this.size = 28,
    this.onActivity,
    super.key,
  });

  final AmpedShell shell;
  final double size;

  /// Called when something is pressed, so the controls stay shown.
  final VoidCallback? onActivity;

  @override
  Widget build(BuildContext context) {
    final cast = shell.chromecast;
    final player = shell.player;
    return ListenableBuilder(
      listenable: Listenable.merge([player, cast]),
      builder: (context, _) {
        final location = player.playlist.currentEntry?.location ?? "";
        if (SourceLocation.isShare(location) &&
            !cast.active &&
            !cast.connecting) {
          return const SizedBox.shrink();
        }
        return CastButton(
          cast: cast,
          onCast: shell.casting.castTo,
          onVolume: (level) => player.setVolume((level * 255).round()),
          size: size,
          onActivity: onActivity,
        );
      },
    );
  }
}
