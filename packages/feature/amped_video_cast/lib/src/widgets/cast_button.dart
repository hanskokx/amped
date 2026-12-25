import "dart:async";

import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;

import "../generated/video_cast_localizations.dart";
import "../services/video_cast.dart";

/// The cast button of the video: it opens the list of devices to play
/// the video on, and, while it plays on one, the way back.
class CastButton extends StatefulWidget {
  const CastButton({
    required this.cast,
    required this.onCast,
    this.size = 28,
    this.onActivity,
    super.key,
  });

  /// The cast the button shows and starts.
  final VideoCastController cast;

  /// Plays what is playing on the chosen device.
  final Future<void> Function(CastTarget target) onCast;
  final double size;

  /// Called when something is pressed, so the controls stay shown.
  final VoidCallback? onActivity;

  @override
  State<CastButton> createState() => _CastButtonState();
}

class _CastButtonState extends State<CastButton> {
  bool _open = false;

  void _toggle() {
    setState(() => _open = !_open);
    if (_open) widget.cast.discover();
    widget.onActivity?.call();
  }

  void _cast(CastTarget target) {
    setState(() => _open = false);
    widget.onActivity?.call();
    unawaited(widget.onCast(target));
  }

  void _stop() {
    setState(() => _open = false);
    unawaited(widget.cast.stop());
    widget.onActivity?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      delegates: const [VideoCastLocalizations.delegate],
      child: Builder(
        builder: (context) {
          final l = VideoCastLocalizations.of(context);
          final cast = widget.cast;
          return ListenableBuilder(
            listenable: cast,
            builder: (context, _) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  VideoButton(
                    icon: cast.active ? Icons.cast_connected : Icons.cast,
                    label: l.videoCast,
                    size: widget.size,
                    onPressed: _toggle,
                  ),
                  if (_open)
                    CastDeviceList(
                      targets: cast.targets,
                      searching: cast.discovering,
                      casting: cast.active || cast.connecting
                          ? cast.current
                          : null,
                      failure: cast.failure,
                      onSelected: _cast,
                      onStop: _stop,
                      onSearch: cast.discover,
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// The list of devices to choose from, and the way to stop casting.
class CastDeviceList extends StatelessWidget {
  const CastDeviceList({
    required this.targets,
    required this.searching,
    required this.casting,
    required this.failure,
    required this.onSelected,
    required this.onStop,
    required this.onSearch,
    this.width = 260,
    super.key,
  });

  final double width;
  final List<CastTarget> targets;
  final bool searching;

  /// The device the video plays on, if any.
  final CastTarget? casting;
  final CastFailure? failure;
  final ValueChanged<CastTarget> onSelected;
  final VoidCallback onStop;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final l = VideoCastLocalizations.of(context);
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xE6101010),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (casting != null) ...[
            TrackChoice(
              text: l.videoCastingTo(casting!.name),
              selected: true,
              onPressed: null,
            ),
            TrackChoice(
              text: l.videoCastStop,
              selected: false,
              onPressed: onStop,
            ),
          ] else ...[
            if (failure == CastFailure.unsupported)
              TrackChoice(
                text: l.videoCastUnsupported,
                selected: false,
                onPressed: null,
              ),
            if (failure == CastFailure.failed)
              TrackChoice(
                text: l.videoCastFailed,
                selected: false,
                onPressed: null,
              ),
            for (final target in targets)
              TrackChoice(
                text: target.name,
                selected: false,
                onPressed: () => onSelected(target),
              ),
            if (targets.isEmpty)
              TrackChoice(
                text: searching ? l.videoCastSearching : l.videoCastNone,
                selected: false,
                onPressed: null,
              ),
            if (!searching)
              TrackChoice(
                text: l.videoCastSearchAgain,
                selected: false,
                onPressed: onSearch,
              ),
          ],
        ],
      ),
    );
  }
}
