import "dart:async";
import "dart:convert";

import "package:amped_core/amped_core.dart";
import "package:amped_storage/amped_storage.dart";
import "package:dart_mappable/dart_mappable.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../api/radio_browser_api.dart";
import "../classes/radio_station.dart";

part "radio_bloc.mapper.dart";
part "radio_event.dart";
part "radio_state.dart";

/// The radio explorer: the genres, the list on show (the top stations, a
/// genre, a search or the favorites) and the favorites.
/// The directory is asked only for the list the user looks at.
class RadioBloc extends Bloc<RadioEvent, RadioState> {
  RadioBloc({
    required this.directory,
    required this.store,
  }) : super(RadioState(favorites: _readFavorites(store))) {
    on<RadioStarted>(_onStarted);
    on<RadioTopChosen>((event, emit) => _show(emit, RadioList.top));
    on<RadioGenreChosen>(
      (event, emit) => _show(emit, RadioList.genre, genre: event.genre),
    );
    on<RadioSearched>(_onSearched);
    on<RadioFavoritesChosen>(
      (event, emit) => emit(
        state.copyWith(list: RadioList.favorites, loading: false),
      ),
    );
    on<RadioRefreshed>((event, emit) => _load(emit));
    on<RadioFavoriteToggled>(_onFavoriteToggled);
    on<RadioStationsKept>(_onKept);
    on<RadioStationsDropped>(_onDropped);
  }

  static const _favoritesKey = "amped.radio_favorites";

  /// The Radio Browser directory, which needs no key.
  final RadioBrowserApi directory;
  final KeyValueStore store;

  /// Tells a late answer from the one the user is waiting for.
  int _request = 0;

  Future<void> _onStarted(
    RadioStarted event,
    Emitter<RadioState> emit,
  ) async {
    emit(
      state.copyWith(favorites: _readFavorites(store), ready: true),
    );
    await _loadAll(emit);
  }

  Future<void> _loadAll(Emitter<RadioState> emit) async {
    await _loadGenres(emit);
    await _load(emit);
  }

  Future<void> _onSearched(
    RadioSearched event,
    Emitter<RadioState> emit,
  ) async {
    final query = event.query.trim();
    if (query.isEmpty) return _show(emit, RadioList.top);
    await _show(emit, RadioList.search, query: query);
  }

  Future<void> _show(
    Emitter<RadioState> emit,
    RadioList list, {
    String? genre,
    String? query,
  }) async {
    emit(
      state.copyWith(
        list: list,
        genre: genre,
        query: query ?? "",
        stations: const [],
        error: null,
      ),
    );
    await _load(emit);
  }

  Future<void> _loadGenres(Emitter<RadioState> emit) async {
    final result = await directory.genres();
    if (emit.isDone || result.isFailure) return;
    emit(state.copyWith(genres: result.value));
  }

  Future<void> _load(Emitter<RadioState> emit) async {
    if (state.list == RadioList.favorites) return;
    final request = ++_request;
    emit(state.copyWith(loading: true, error: null));
    final genre = state.genre ?? "";
    final result = switch (state.list) {
      RadioList.genre => await directory.byGenre(genre),
      RadioList.search => await directory.search(state.query),
      _ => await directory.top(),
    };
    if (emit.isDone || request != _request) return;
    if (result.isFailure) {
      emit(
        state.copyWith(
          loading: false,
          stations: const [],
          error: result.error,
        ),
      );
      return;
    }
    emit(state.copyWith(loading: false, stations: result.value));
  }

  Future<void> _onFavoriteToggled(
    RadioFavoriteToggled event,
    Emitter<RadioState> emit,
  ) async {
    final station = event.station;
    await _keep(
      emit,
      state.isFavorite(station)
          ? [
              for (final favorite in state.favorites)
                if (!favorite.sameAs(station)) favorite,
            ]
          : [...state.favorites, station],
    );
  }

  Future<void> _onKept(
    RadioStationsKept event,
    Emitter<RadioState> emit,
  ) async {
    final added = <RadioStation>[];
    for (final station in event.stations) {
      if (!state.isFavorite(station) && !added.any(station.sameAs)) {
        added.add(station);
      }
    }
    if (added.isEmpty) return;
    await _keep(emit, [...state.favorites, ...added]);
  }

  Future<void> _onDropped(
    RadioStationsDropped event,
    Emitter<RadioState> emit,
  ) async {
    await _keep(emit, [
      for (final favorite in state.favorites)
        if (!event.stations.any(favorite.sameAs)) favorite,
    ]);
  }

  Future<void> _keep(
    Emitter<RadioState> emit,
    List<RadioStation> favorites,
  ) async {
    emit(state.copyWith(favorites: favorites));
    await store.setStringList(_favoritesKey, [
      for (final favorite in favorites) jsonEncode(favorite.toJson()),
    ]);
  }

  /// The station the bloc knows by the stream address [location] — one of
  /// the favorites or of the list on show — or null when it knows none.
  RadioStation? knownStationFor(String location) {
    for (final known in [...state.favorites, ...state.stations]) {
      if (known.streamUrl == location) return known;
    }
    return null;
  }

  /// The station to keep for the stream at [location], as a playlist entry
  /// called [title] has it: the one the directory or the favorites know by
  /// that address, else one made from the address itself.
  RadioStation stationFor(String location, {String title = ""}) =>
      knownStationFor(location) ??
      RadioStation(
        id: "stream:$location",
        name: title.trim().isEmpty
            ? Uri.tryParse(location)?.host ?? location
            : title.trim(),
        streamUrl: location,
      );

  static List<RadioStation> _readFavorites(KeyValueStore store) => [
    for (final line in store.getStringList(_favoritesKey) ?? const <String>[])
      ?_decode(line),
  ];

  static RadioStation? _decode(String line) {
    try {
      return RadioStation.fromJson(jsonDecode(line));
    } on FormatException {
      return null;
    }
  }
}
