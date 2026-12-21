import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/shoutcast_bloc.dart";
import "../generated/shoutcast_localizations.dart";

/// The lists to pick from: the top stations, the favorites and the genres.
class ShoutcastSidebar extends StatelessWidget {
  const ShoutcastSidebar({
    required this.state,
    required this.onPick,
    super.key,
  });

  final ShoutcastState state;

  /// A list was picked, so the search text no longer describes the list.
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = ShoutcastLocalizations.of(context);
    final bloc = context.read<ShoutcastBloc>();
    return ListView(
      children: [
        ListTile(
          dense: true,
          leading: const Icon(Icons.trending_up),
          title: Text(l10n.shoutcastTopStations),
          selected: state.list == ShoutcastList.top,
          onTap: () {
            onPick();
            bloc.add(const ShoutcastTopChosen());
          },
        ),
        ListTile(
          dense: true,
          leading: const Icon(Icons.favorite_border),
          title: Text(l10n.shoutcastFavorites),
          selected: state.list == ShoutcastList.favorites,
          onTap: () {
            onPick();
            bloc.add(const ShoutcastFavoritesChosen());
          },
        ),
        if (state.genres.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              l10n.shoutcastGenres,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        for (final genre in state.genres)
          ListTile(
            dense: true,
            title: Text(genre),
            selected: state.list == ShoutcastList.genre && state.genre == genre,
            onTap: () {
              onPick();
              bloc.add(ShoutcastGenreChosen(genre));
            },
          ),
      ],
    );
  }
}
