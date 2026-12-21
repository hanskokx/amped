import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/shoutcast_bloc.dart";
import "../classes/radio_station.dart";
import "../generated/shoutcast_localizations.dart";
import "shoutcast_sidebar.dart";
import "station_list.dart";

/// The search field, the lists to pick from and the stations of the one on
/// show.
class ShoutcastExplorer extends StatelessWidget {
  const ShoutcastExplorer({
    required this.state,
    required this.search,
    required this.onPlay,
    required this.onAdd,
    super.key,
  });

  final ShoutcastState state;

  /// What is typed in the search field, which the screen clears when the
  /// list changes.
  final TextEditingController search;
  final ValueChanged<RadioStation> onPlay;
  final ValueChanged<RadioStation> onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = ShoutcastLocalizations.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: search,
            decoration: InputDecoration(
              hintText: l10n.shoutcastSearchHint,
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              border: const OutlineInputBorder(),
            ),
            textInputAction: TextInputAction.search,
            onSubmitted: (query) =>
                context.read<ShoutcastBloc>().add(ShoutcastSearched(query)),
          ),
        ),
        Expanded(
          child: Row(
            children: [
              SizedBox(
                width: 190,
                child: ShoutcastSidebar(state: state, onPick: search.clear),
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
