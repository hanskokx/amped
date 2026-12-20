import "package:flutter/widgets.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../bloc/rip_bloc.dart";
import "../generated/audio_cd_localizations.dart";
import "../screens/rip_screen.dart";
import "../settings/rip_settings.dart";

/// The way into the window that rips a disc. The host owns [bloc] (one per
/// disc it opens the window for), asks the user for a folder with
/// [chooseFolder], and decides what closing the window means.
class RipFlow extends StatelessWidget {
  const RipFlow({
    required this.bloc,
    required this.settings,
    required this.title,
    required this.chooseFolder,
    required this.onClose,
    super.key,
  });

  final RipBloc bloc;

  /// What the quality is now, which the window says.
  final RipSettings settings;

  /// What the disc is called.
  final String title;

  /// Asks the user for a folder; null when they decline.
  final Future<String?> Function() chooseFolder;

  /// The window has done its work.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Localizations.override(
    context: context,
    delegates: const [AudioCdLocalizations.delegate],
    child: Builder(
      builder: (context) => BlocProvider.value(
        value: bloc,
        child: RipScreen(
          title: title,
          settings: settings,
          chooseFolder: chooseFolder,
          onClose: onClose,
        ),
      ),
    ),
  );
}
