import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/radio_bloc.dart";
import "../generated/radio_localizations.dart";

/// The lists to pick from: the top stations, the favorites and the genres.
class RadioSidebar extends StatelessWidget {
  const RadioSidebar({
    required this.state,
    required this.onPick,
    this.showFavorites = true,
    super.key,
  });

  final RadioState state;

  /// A list was picked, so the search text no longer describes the list.
  final VoidCallback onPick;

  /// Whether the favorites are one of the lists, or are somewhere else.
  final bool showFavorites;

  @override
  Widget build(BuildContext context) {
    final l10n = RadioLocalizations.of(context);
    final bloc = context.read<RadioBloc>();
    return ListView(
      children: [
        PlatformListTile(
          dense: true,
          leading: const PlatformGlyph(Icons.trending_up),
          title: Text(l10n.radioTopStations),
          selected: state.list == RadioList.top,
          onTap: () {
            onPick();
            bloc.add(const RadioTopChosen());
          },
        ),
        if (showFavorites)
          PlatformListTile(
            dense: true,
            leading: const PlatformGlyph(Icons.favorite_border),
            title: Text(l10n.radioFavorites),
            selected: state.list == RadioList.favorites,
            onTap: () {
              onPick();
              bloc.add(const RadioFavoritesChosen());
            },
          ),
        if (state.genres.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              l10n.radioGenres,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        for (final genre in state.genres)
          PlatformListTile(
            dense: true,
            title: Text(genre),
            selected: state.list == RadioList.genre && state.genre == genre,
            onTap: () {
              onPick();
              bloc.add(RadioGenreChosen(genre));
            },
          ),
      ],
    );
  }
}
