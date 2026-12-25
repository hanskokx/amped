import "package:flutter/widgets.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../bloc/radio_bloc.dart";
import "../classes/radio_station.dart";
import "../generated/radio_localizations.dart";
import "../screens/radio_screen.dart";

/// The Radio explorer, the way into the window that browses the
/// directory. The host owns [bloc], and decides what playing a station and
/// adding it to the playlist mean.
class RadioFlow extends StatelessWidget {
  const RadioFlow({
    required this.bloc,
    required this.onPlay,
    required this.onAdd,
    this.stationItems,
    super.key,
  });

  final RadioBloc bloc;

  /// The user chose to listen to [station] now.
  final ValueChanged<RadioStation> onPlay;

  /// The user chose to add [station] to the playlist.
  final ValueChanged<RadioStation> onAdd;

  /// What the host adds to a station's menu.
  final List<NativeMenuItem> Function(RadioStation station)? stationItems;

  @override
  Widget build(BuildContext context) => Localizations.override(
    context: context,
    delegates: const [RadioLocalizations.delegate],
    child: Builder(
      builder: (context) => BlocProvider.value(
        value: bloc,
        child: RadioScreen(
          onPlay: onPlay,
          onAdd: onAdd,
          stationItems: stationItems,
        ),
      ),
    ),
  );
}
