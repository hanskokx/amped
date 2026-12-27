import "dart:async";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:dart_cast/dart_cast.dart" show CastProtocol;
import "package:flutter_svg/flutter_svg.dart";
import "package:material_ui/material_ui.dart";

import "../generated/video_cast_localizations.dart";
import "../services/video_cast.dart";
import "cast_device_row.dart";

/// The cast button of the video: it opens the list of devices to play
/// the video on, and, while it plays on one, the way back.
class CastButton extends StatefulWidget {
  const CastButton({
    required this.cast,
    required this.onCast,
    required this.onVolume,
    this.size = 28,
    this.onActivity,
    super.key,
  });

  /// The cast the button shows and starts.
  final VideoCastController cast;

  /// Plays what is playing on the chosen device.
  final Future<void> Function(CastTarget target) onCast;

  /// Sets the level, 0..1, of the device in use.
  final ValueChanged<double> onVolume;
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
                    // Over the video, so dark whatever the app's theme.
                    PlatformTheme(
                      data: ThemeData.dark(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.sizeOf(context).height * 0.6,
                        ),
                        child: SingleChildScrollView(
                          child: CastDeviceList(
                            targets: cast.targets,
                            searching: cast.discovering,
                            casting: cast.active || cast.connecting
                                ? cast.current
                                : null,
                            connecting: cast.connecting && !cast.active,
                            volume: cast.volume,
                            onVolume: widget.onVolume,
                            onPhone: false,
                            failure: cast.failure,
                            onSelected: _cast,
                            onStop: _stop,
                            onSearch: cast.discover,
                            onActivity: widget.onActivity,
                          ),
                        ),
                      ),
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

/// The devices to play on, this one among them: choosing one casts to it, and
/// the row of the one in use sets its volume.
class CastDeviceList extends StatelessWidget {
  const CastDeviceList({
    required this.targets,
    required this.searching,
    required this.casting,
    required this.connecting,
    required this.volume,
    required this.onVolume,
    required this.onPhone,
    required this.failure,
    required this.onSelected,
    required this.onStop,
    required this.onSearch,
    this.onActivity,
    this.status,
    this.boxed = true,
    this.width = 260,
    super.key,
  });

  final double width;

  /// Whether the list draws a surface of its own, as a dropdown needs.
  final bool boxed;
  final List<CastTarget> targets;
  final bool searching;

  /// The device the video plays on, or is going to, if any.
  final CastTarget? casting;

  /// Whether [casting] is still being connected to.
  final bool connecting;

  /// The level of [casting], 0..1, or null until it has said.
  final double? volume;
  final ValueChanged<double> onVolume;

  /// Whether this list is on a phone, rather than a computer.
  final bool onPhone;
  final CastFailure? failure;
  final ValueChanged<CastTarget> onSelected;
  final VoidCallback onStop;
  final VoidCallback onSearch;

  /// Called while the volume is being set.
  final VoidCallback? onActivity;

  /// What [casting] is doing once connected, in place of its protocol.
  final String? status;

  void _setVolume(double level) {
    onActivity?.call();
    onVolume(level);
  }

  @override
  Widget build(BuildContext context) {
    final l = VideoCastLocalizations.of(context);
    final current = casting;
    final listed = [
      if (current != null && targets.every((t) => t.id != current.id)) current,
      ...targets,
    ];
    return SizedBox(
      width: width,
      child: PlatformMaterial(
        type: boxed ? MaterialType.canvas : MaterialType.transparency,
        color: boxed ? Theme.of(context).colorScheme.surfaceContainer : null,
        borderRadius: boxed ? BorderRadius.circular(16) : null,
        child: Padding(
          padding: boxed ? const EdgeInsets.all(8) : EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              CastDeviceRow(
                icon: PlatformGlyph(
                  onPhone ? Icons.smartphone : Icons.computer,
                ),
                name: onPhone ? l.videoCastThisPhone : l.videoCastThisComputer,
                selected: current == null,
                level: current == null ? 1 : null,
                onTap: current == null ? null : onStop,
              ),
              for (final target in listed)
                if (target.id == current?.id)
                  CastDeviceRow(
                    key: ValueKey(target.id),
                    icon: _CastDeviceIcon(target.kind),
                    name: target.name,
                    detail: connecting
                        ? l.videoCastConnecting
                        : status ?? _protocolName(l, target),
                    selected: true,
                    level: connecting ? null : volume,
                    onLevel: _setVolume,
                    levelLabel: l.videoCastVolume(target.name),
                  )
                else
                  CastDeviceRow(
                    key: ValueKey(target.id),
                    icon: _CastDeviceIcon(target.kind),
                    name: target.name,
                    detail: _protocolName(l, target),
                    onTap: () => onSelected(target),
                  ),
              if (failure == CastFailure.unsupported)
                _CastNote(l.videoCastUnsupported),
              if (failure == CastFailure.failed) _CastNote(l.videoCastFailed),
              if (listed.isEmpty)
                _CastNote(
                  searching ? l.videoCastSearching : l.videoCastNone,
                ),
              if (!searching)
                _CastNote(l.videoCastSearchAgain, onTap: onSearch),
            ],
          ),
        ),
      ),
    );
  }

  static String _protocolName(VideoCastLocalizations l, CastTarget target) =>
      target.protocol == CastProtocol.fcast
      ? l.videoCastFcast
      : l.videoCastChromecast;
}

/// The picture of what a device is. An FCast receiver does not say, so it
/// shows the foreground of FCast's logo, in the color of the other icons.
class _CastDeviceIcon extends StatelessWidget {
  const _CastDeviceIcon(this.kind);

  final CastDeviceKind kind;

  @override
  Widget build(BuildContext context) => switch (kind) {
    CastDeviceKind.tv => const PlatformGlyph(Icons.tv),
    CastDeviceKind.speaker => const PlatformGlyph(Icons.speaker),
    CastDeviceKind.group => const PlatformGlyph(Icons.speaker_group),
    CastDeviceKind.receiver => SvgPicture.asset(
      "assets/fcast_logo.svg",
      package: "amped_video_cast",
      colorFilter: ColorFilter.mode(
        IconTheme.of(context).color!,
        BlendMode.srcIn,
      ),
    ),
  };
}

/// A line of the list that is no device: a message, or with [onTap] an action.
class _CastNote extends StatelessWidget {
  const _CastNote(this.text, {this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => onTap == null
      ? Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        )
      : Align(
          alignment: AlignmentDirectional.centerStart,
          child: PlatformTextButton(onPressed: onTap, child: Text(text)),
        );
}
