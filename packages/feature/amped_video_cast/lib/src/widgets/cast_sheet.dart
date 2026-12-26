import "dart:async";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "../generated/video_cast_localizations.dart";
import "../services/video_cast.dart";
import "cast_button.dart";

/// The words for a cast that did not come about, in [locale]'s language.
String castFailureText(Locale locale, CastFailure failure) {
  final l = lookupVideoCastLocalizations(Locale(locale.languageCode));
  return switch (failure) {
    CastFailure.unsupported => l.videoCastUnsupported,
    CastFailure.failed => l.videoCastFailed,
  };
}

/// The cast devices as a sheet of a phone: it looks for them when it opens,
/// follows what it finds, and stays open to say what it casts to, set its level
/// and stop.
class CastSheet extends StatefulWidget {
  const CastSheet({
    required this.cast,
    required this.onCast,
    required this.onVolume,
    this.header,
    super.key,
  });

  final VideoCastController cast;

  /// Plays what is playing on the chosen device.
  final Future<void> Function(CastTarget target) onCast;

  /// Sets the level, 0..1, of the device in use.
  final ValueChanged<double> onVolume;

  /// What is shown over the list.
  final Widget? header;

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
      if (mounted && !cast.connecting) cast.discover();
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
          final theme = Theme.of(context);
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
                // What plays heads the list with the title.
                if (widget.header case final header?)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: header,
                  ),
                const PlatformDivider(height: 1, indent: 16, endIndent: 16),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [
                        CastDeviceList(
                          width: double.infinity,
                          // The sheet is the surface.
                          boxed: false,
                          targets: cast.targets,
                          searching: cast.discovering,
                          casting: device,
                          connecting: cast.connecting && !cast.active,
                          status: cast.paused
                              ? l.videoCastPaused
                              : l.videoCastPlaying,
                          volume: cast.volume,
                          onVolume: widget.onVolume,
                          onPhone: true,
                          failure: cast.failure,
                          onSelected: widget.onCast,
                          onStop: cast.stop,
                          onSearch: cast.discover,
                        ),
                        if (device != null) ...[
                          PlatformFilledButton.tonal(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: () => unawaited(cast.stop()),
                            child: Text(l.videoCastStop),
                          ),
                          Text(
                            l.videoCastKeepsGoing,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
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
