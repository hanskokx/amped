import "package:flutter/widgets.dart";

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
/// follows what it finds, and stays open to say what it casts to.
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
        builder: (context, _) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: CastDeviceList(
              width: double.infinity,
              targets: cast.targets,
              searching: cast.discovering,
              casting: cast.active || cast.connecting ? cast.current : null,
              failure: cast.failure,
              onSelected: widget.onCast,
              onStop: cast.stop,
              onSearch: cast.discover,
            ),
          ),
        ),
      ),
    );
  }
}
