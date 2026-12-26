import "dart:async";

import "package:material_ui/material_ui.dart";

import "../generated/video_cast_localizations.dart";
import "../services/video_cast.dart";

/// The words for a cast that did not come about, in [locale]'s language.
String castFailureText(Locale locale, CastFailure failure) {
  final l = lookupVideoCastLocalizations(Locale(locale.languageCode));
  return switch (failure) {
    CastFailure.unsupported => l.videoCastUnsupported,
    CastFailure.failed => l.videoCastFailed,
  };
}

/// The cast devices as a sheet of a phone: it looks for them when it opens,
/// follows what it finds, and stays open to say what it casts to and to stop.
class CastSheet extends StatefulWidget {
  const CastSheet({required this.cast, required this.onCast, super.key});

  final VideoCastController cast;

  /// Plays what is playing on the chosen device.
  final Future<void> Function(CastTarget target) onCast;

  @override
  State<CastSheet> createState() => _CastSheetState();
}

class _CastSheetState extends State<CastSheet> {
  @override
  void initState() {
    super.initState();
    final cast = widget.cast;
    // Searching tells the listeners, which must wait for the frame to be done.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !cast.active && !cast.connecting) cast.discover();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cast = widget.cast;
    return Localizations.override(
      context: context,
      delegates: const [VideoCastLocalizations.delegate],
      child: ListenableBuilder(
        listenable: cast,
        builder: (context, _) {
          final l = VideoCastLocalizations.of(context);
          final device = cast.active || cast.connecting ? cast.current : null;
          return SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // As the main menu's sheet heads a list.
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text(
                    device == null ? l.videoCast : l.videoCastSheetCasting,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: device == null
                        ? _Devices(cast: cast, onCast: widget.onCast)
                        : _Casting(cast: cast, device: device),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The devices found, to pick one.
class _Devices extends StatelessWidget {
  const _Devices({required this.cast, required this.onCast});

  final VideoCastController cast;
  final Future<void> Function(CastTarget target) onCast;

  @override
  Widget build(BuildContext context) {
    final l = VideoCastLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (cast.failure case final failure?)
          ListTile(
            dense: true,
            leading: const Icon(Icons.error_outline),
            title: Text(switch (failure) {
              CastFailure.unsupported => l.videoCastUnsupported,
              CastFailure.failed => l.videoCastFailed,
            }),
          ),
        for (final target in cast.targets)
          ListTile(
            dense: true,
            leading: const Icon(Icons.cast),
            title: Text(target.name),
            onTap: () => unawaited(onCast(target)),
          ),
        if (cast.targets.isEmpty)
          ListTile(
            dense: true,
            enabled: false,
            leading: const Icon(Icons.cast),
            title: Text(
              cast.discovering ? l.videoCastSearching : l.videoCastNone,
            ),
          ),
        if (!cast.discovering)
          ListTile(
            dense: true,
            leading: const Icon(Icons.refresh),
            title: Text(l.videoCastSearchAgain),
            onTap: cast.discover,
          ),
      ],
    );
  }
}

/// The device playing, and the way to end the cast. Closing the sheet leaves
/// the cast on, which it says.
class _Casting extends StatelessWidget {
  const _Casting({required this.cast, required this.device});

  final VideoCastController cast;
  final CastTarget device;

  @override
  Widget build(BuildContext context) {
    final l = VideoCastLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: Icon(Icons.cast_connected, color: theme.colorScheme.primary),
          title: Text(
            device.name,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Text(
            cast.connecting
                ? l.videoCastConnecting
                : cast.paused
                ? l.videoCastPaused
                : l.videoCastPlaying,
          ),
          trailing: Icon(Icons.check, color: theme.colorScheme.primary),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: FilledButton.tonal(
            onPressed: () => unawaited(cast.stop()),
            child: Text(l.videoCastStop),
          ),
        ),
        Text(
          l.videoCastKeepsGoing,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
