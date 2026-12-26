import "dart:async";

import "package:amped_core/amped_core.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_radio/amped_radio.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

/// The Media Library's radio pages: the radio's stations, drawn by the
/// library's own station page. [favorites] lists the stations kept, and the
/// other page browses and searches the directory. Both read the same
/// [RadioBloc], so a favorite kept in one shows in the other.
class RadioLibraryPage extends StatefulWidget {
  const RadioLibraryPage({
    required this.bloc,
    required this.favorites,
    required this.text,
    required this.onPlay,
    required this.onAdd,
    this.stationItems,
    this.pinFavorites = false,
    super.key,
  });

  final RadioBloc bloc;
  final bool favorites;
  final RadioLocalizations text;
  final ValueChanged<RadioStation> onPlay;
  final ValueChanged<RadioStation> onAdd;

  /// Whether the favorites are a list at the top of the pane, in place of a
  /// page of their own.
  final bool pinFavorites;

  /// What the app adds to a station's menu.
  final List<NativeMenuItem> Function(RadioStation station)? stationItems;

  /// How long typing must pause before the directory is searched.
  static const searchDelay = Duration(milliseconds: 400);

  @override
  State<RadioLibraryPage> createState() => _RadioLibraryPageState();
}

class _RadioLibraryPageState extends State<RadioLibraryPage> {
  final _search = TextEditingController();
  Timer? _debounce;

  /// What was last searched for, to tell typing from a moved cursor.
  String _term = "";

  /// Whether the pinned favorites are the list picked.
  bool _pinned = false;

  bool get _favorites => widget.favorites || _pinned;

  @override
  void initState() {
    super.initState();
    final bloc = widget.bloc;
    if (!bloc.state.ready) bloc.add(const RadioStarted());
    // The favorites are a page of their own, so the browser never opens on
    // them.
    if (!widget.favorites && bloc.state.list == RadioList.favorites) {
      bloc.add(const RadioTopChosen());
    }
    _search.addListener(_typed);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  /// The directory is searched once the typing pauses; the favorites are
  /// filtered as they are typed.
  void _typed() {
    final term = _search.text.trim();
    if (term == _term) return;
    _term = term;
    if (_favorites) {
      setState(() {});
      return;
    }
    _debounce?.cancel();
    _debounce = Timer(
      RadioLibraryPage.searchDelay,
      () => widget.bloc.add(RadioSearched(term)),
    );
  }

  /// A list was picked, so the search text no longer describes the list.
  void _pick(RadioEvent list) {
    _term = "";
    _search.clear();
    _debounce?.cancel();
    setState(() => _pinned = false);
    widget.bloc.add(list);
  }

  void _pickFavorites() {
    _debounce?.cancel();
    setState(() => _pinned = true);
    _term = "";
    _search.clear();
  }

  Station _station(RadioState state, RadioStation station) => Station(
    id: station.id,
    name: station.name,
    genre: station.genre,
    quality: station.bitrate > 0
        ? widget.text.radioQuality(station.codec, station.bitrate).trim()
        : "",
    bitrate: station.bitrate,
    image: station.logo,
    favorite: state.isFavorite(station),
  );

  @override
  Widget build(BuildContext context) => BlocBuilder<RadioBloc, RadioState>(
    bloc: widget.bloc,
    builder: (context, state) {
      final text = widget.text;
      final favorites = _favorites;
      final listed = favorites
          ? [
              for (final station in state.favorites)
                if (station.name.toLowerCase().contains(_term.toLowerCase()))
                  station,
            ]
          : state.shown;
      final byId = {for (final station in listed) station.id: station};
      final error = favorites ? null : state.error;
      return StationPage(
        stations: [for (final station in listed) _station(state, station)],
        search: _search,
        searchHint: text.radioSearchHint,
        loading: !state.ready || (!favorites && state.loading),
        message: error != null
            ? (error is NetworkError ? text.radioOffline : text.radioFailed)
            : listed.isEmpty
            ? (favorites && state.favorites.isEmpty
                  // A station's heart is not there in every view, its
                  // menu is. Only the phone pins the favorites.
                  ? (widget.pinFavorites
                        ? text.radioNoFavoritesHold
                        : text.radioNoFavoritesRightClick)
                  : text.radioNoStations)
            : null,
        retryLabel: text.radioRetry,
        onRetry: error == null
            ? null
            : () => widget.bloc.add(const RadioRefreshed()),
        choices: widget.favorites
            ? const []
            : [
                if (widget.pinFavorites)
                  StationChoice(
                    text.radioFavorites,
                    icon: Icons.favorite_border,
                    selected: favorites,
                    onTap: _pickFavorites,
                  ),
                StationChoice(
                  text.radioTopStations,
                  icon: Icons.trending_up,
                  selected: !favorites && state.list == RadioList.top,
                  onTap: () => _pick(const RadioTopChosen()),
                ),
                if (state.genres.isNotEmpty) StationChoice(text.radioGenres),
                for (final genre in state.genres)
                  StationChoice(
                    genre,
                    selected:
                        !favorites &&
                        state.list == RadioList.genre &&
                        state.genre == genre,
                    onTap: () => _pick(RadioGenreChosen(genre)),
                  ),
              ],
        onPlay: (station) => widget.onPlay(byId[station.id]!),
        onAdd: (station) => widget.onAdd(byId[station.id]!),
        onFavorite: (station) =>
            widget.bloc.add(RadioFavoriteToggled(byId[station.id]!)),
        menuItems: (station) =>
            widget.stationItems?.call(byId[station.id]!) ?? const [],
        playLabel: text.radioPlay,
        addLabel: text.radioAddToPlaylist,
        favoriteLabel: text.radioAddFavorite,
        unfavoriteLabel: text.radioRemoveFavorite,
      );
    },
  );
}
