import "package:amped_core/amped_core.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/shoutcast_bloc.dart";
import "../classes/shoutcast_station.dart";
import "../generated/shoutcast_localizations.dart";
import "station_tile.dart";

/// The stations of the list on show, or what stands in for them: a spinner
/// while the directory answers, why it did not, or that there are none.
class StationList extends StatelessWidget {
  const StationList({
    required this.state,
    required this.onPlay,
    required this.onAdd,
    super.key,
  });

  final ShoutcastState state;
  final ValueChanged<ShoutcastStation> onPlay;
  final ValueChanged<ShoutcastStation> onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = ShoutcastLocalizations.of(context);
    final error = state.error;
    if (state.loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              error is NetworkError
                  ? l10n.shoutcastOffline
                  : l10n.shoutcastFailed,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => context.read<ShoutcastBloc>().add(
                const ShoutcastRefreshed(),
              ),
              child: Text(l10n.shoutcastRetry),
            ),
          ],
        ),
      );
    }
    final stations = state.shown;
    if (stations.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            state.list == ShoutcastList.favorites
                ? l10n.shoutcastNoFavorites
                : l10n.shoutcastNoStations,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: stations.length,
      itemBuilder: (context, index) => StationTile(
        station: stations[index],
        favorite: state.isFavorite(stations[index]),
        onPlay: onPlay,
        onAdd: onAdd,
        onFavorite: (station) => context.read<ShoutcastBloc>().add(
          ShoutcastFavoriteToggled(station),
        ),
      ),
    );
  }
}
