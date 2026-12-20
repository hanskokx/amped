import "package:flutter/widgets.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../bloc/shoutcast_bloc.dart";
import "../classes/shoutcast_station.dart";
import "../generated/shoutcast_localizations.dart";
import "../screens/shoutcast_screen.dart";

/// The Shoutcast explorer, the way into the window that browses the
/// directory. The host owns [bloc], and decides what playing a station and
/// adding it to the playlist mean.
class ShoutcastFlow extends StatelessWidget {
  const ShoutcastFlow({
    required this.bloc,
    required this.onPlay,
    required this.onAdd,
    super.key,
  });

  final ShoutcastBloc bloc;

  /// The user chose to listen to [station] now.
  final ValueChanged<ShoutcastStation> onPlay;

  /// The user chose to add [station] to the playlist.
  final ValueChanged<ShoutcastStation> onAdd;

  @override
  Widget build(BuildContext context) => Localizations.override(
    context: context,
    delegates: const [ShoutcastLocalizations.delegate],
    child: Builder(
      builder: (context) => BlocProvider.value(
        value: bloc,
        child: ShoutcastScreen(onPlay: onPlay, onAdd: onAdd),
      ),
    ),
  );
}
