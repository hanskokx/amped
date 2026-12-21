import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/radio_bloc.dart";
import "../classes/radio_station.dart";
import "../generated/radio_localizations.dart";
import "radio_sidebar.dart";
import "station_list.dart";

/// The search field, the lists to pick from and the stations of the one on
/// show.
class RadioExplorer extends StatelessWidget {
  const RadioExplorer({
    required this.state,
    required this.search,
    required this.onPlay,
    required this.onAdd,
    this.showFavorites = true,
    super.key,
  });

  final RadioState state;

  /// What is typed in the search field, which the screen clears when the
  /// list changes.
  final TextEditingController search;
  final ValueChanged<RadioStation> onPlay;
  final ValueChanged<RadioStation> onAdd;

  /// Whether the favorites are one of the lists to pick from.
  final bool showFavorites;

  @override
  Widget build(BuildContext context) {
    final l10n = RadioLocalizations.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: search,
            decoration: InputDecoration(
              hintText: l10n.radioSearchHint,
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              border: const OutlineInputBorder(),
            ),
            textInputAction: TextInputAction.search,
            onSubmitted: (query) =>
                context.read<RadioBloc>().add(RadioSearched(query)),
          ),
        ),
        Expanded(
          child: Row(
            children: [
              SizedBox(
                width: 190,
                child: RadioSidebar(
                  state: state,
                  onPick: search.clear,
                  showFavorites: showFavorites,
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: StationList(
                  state: state,
                  onPlay: onPlay,
                  onAdd: onAdd,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
