import "package:amped_core/amped_core.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../bloc/radio_bloc.dart";
import "../classes/radio_station.dart";
import "../generated/radio_localizations.dart";
import "station_tile.dart";

/// The stations of the list on show, or what stands in for them: a spinner
/// while the directory answers, why it did not, or that there are none.
class StationList extends StatelessWidget {
  const StationList({
    required this.state,
    required this.onPlay,
    required this.onAdd,
    this.stationItems,
    super.key,
  });

  final RadioState state;
  final ValueChanged<RadioStation> onPlay;
  final ValueChanged<RadioStation> onAdd;

  /// What the host adds to a station's menu.
  final List<NativeMenuItem> Function(RadioStation station)? stationItems;

  @override
  Widget build(BuildContext context) {
    final l10n = RadioLocalizations.of(context);
    final error = state.error;
    if (state.loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              error is NetworkError ? l10n.radioOffline : l10n.radioFailed,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            PlatformOutlinedButton(
              onPressed: () => context.read<RadioBloc>().add(
                const RadioRefreshed(),
              ),
              child: Text(l10n.radioRetry),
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
            state.list == RadioList.favorites
                ? l10n.radioNoFavorites
                : l10n.radioNoStations,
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
        stationItems: stationItems,
        onFavorite: (station) => context.read<RadioBloc>().add(
          RadioFavoriteToggled(station),
        ),
      ),
    );
  }
}
