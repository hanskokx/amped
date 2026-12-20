import "dart:async";
import "dart:convert";

import "package:amped_core/amped_core.dart";
import "package:amped_storage/amped_storage.dart";
import "package:dart_mappable/dart_mappable.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../api/shoutcast_api.dart";
import "../classes/shoutcast_station.dart";

part "shoutcast_bloc.mapper.dart";
part "shoutcast_event.dart";
part "shoutcast_state.dart";

/// The Shoutcast explorer: the developer key, the genres, the list on show
/// (the top stations, a genre, a search or the favorites) and the favorites.
/// The directory is asked only for the list the user looks at, so what is
/// playing now comes with it and nothing is polled.
class ShoutcastBloc extends Bloc<ShoutcastEvent, ShoutcastState> {
  ShoutcastBloc({
    required this.api,
    required this.store,
    required this.secrets,
  }) : super(const ShoutcastState()) {
    on<ShoutcastStarted>(_onStarted);
    on<ShoutcastKeySaved>(_onKeySaved);
    on<ShoutcastKeyForgotten>(_onKeyForgotten);
    on<ShoutcastTopChosen>((event, emit) => _show(emit, ShoutcastList.top));
    on<ShoutcastGenreChosen>(
      (event, emit) => _show(emit, ShoutcastList.genre, genre: event.genre),
    );
    on<ShoutcastSearched>(_onSearched);
    on<ShoutcastFavoritesChosen>(
      (event, emit) => emit(
        state.copyWith(list: ShoutcastList.favorites, loading: false),
      ),
    );
    on<ShoutcastRefreshed>((event, emit) => _load(emit));
    on<ShoutcastFavoriteToggled>(_onFavoriteToggled);
  }

  static const _keyName = "amped.shoutcast_key";
  static const _favoritesKey = "amped.shoutcast_favorites";

  final ShoutcastApi api;
  final KeyValueStore store;
  final SecureStore secrets;

  /// Tells a late answer from the one the user is waiting for.
  int _request = 0;

  Future<void> _onStarted(
    ShoutcastStarted event,
    Emitter<ShoutcastState> emit,
  ) async {
    final favorites = [
      for (final line in store.getStringList(_favoritesKey) ?? const <String>[])
        ?_decode(line),
    ];
    String? key;
    try {
      key = await secrets.read(_keyName);
    } on Object {
      // The system's storage is not there; the user is asked for a key.
    }
    if (emit.isDone) return;
    emit(state.copyWith(favorites: favorites, key: key ?? "", ready: true));
    if (key != null && key.isNotEmpty) {
      await _loadGenres(emit);
      await _load(emit);
    }
  }

  Future<void> _onKeySaved(
    ShoutcastKeySaved event,
    Emitter<ShoutcastState> emit,
  ) async {
    final key = event.key.trim();
    if (key.isEmpty) return;
    try {
      await secrets.write(_keyName, key);
    } on Object {
      // Not kept; it still works until the window closes.
    }
    emit(state.copyWith(key: key, error: null, genres: const []));
    await _loadGenres(emit);
    await _load(emit);
  }

  Future<void> _onKeyForgotten(
    ShoutcastKeyForgotten event,
    Emitter<ShoutcastState> emit,
  ) async {
    try {
      await secrets.delete(_keyName);
    } on Object {
      // Nothing was kept.
    }
    _request++;
    emit(
      state.copyWith(
        key: "",
        genres: const [],
        stations: const [],
        error: null,
        loading: false,
        list: ShoutcastList.top,
        genre: null,
        query: "",
      ),
    );
  }

  Future<void> _onSearched(
    ShoutcastSearched event,
    Emitter<ShoutcastState> emit,
  ) async {
    final query = event.query.trim();
    if (query.isEmpty) return _show(emit, ShoutcastList.top);
    await _show(emit, ShoutcastList.search, query: query);
  }

  Future<void> _show(
    Emitter<ShoutcastState> emit,
    ShoutcastList list, {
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

  Future<void> _loadGenres(Emitter<ShoutcastState> emit) async {
    final result = await api.genres(state.key);
    if (emit.isDone || result.isFailure) return;
    emit(state.copyWith(genres: result.value));
  }

  Future<void> _load(Emitter<ShoutcastState> emit) async {
    final key = state.key;
    if (key.isEmpty || state.list == ShoutcastList.favorites) return;
    final request = ++_request;
    emit(state.copyWith(loading: true, error: null));
    final result = switch (state.list) {
      ShoutcastList.genre => await api.byGenre(key, state.genre ?? ""),
      ShoutcastList.search => await api.search(key, state.query),
      _ => await api.top(key),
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
    ShoutcastFavoriteToggled event,
    Emitter<ShoutcastState> emit,
  ) async {
    final station = event.station;
    final favorites = state.isFavorite(station)
        ? [
            for (final favorite in state.favorites)
              if (favorite != station) favorite,
          ]
        : [...state.favorites, station];
    emit(state.copyWith(favorites: favorites));
    await store.setStringList(_favoritesKey, [
      for (final favorite in favorites) jsonEncode(favorite.toJson()),
    ]);
  }

  static ShoutcastStation? _decode(String line) {
    try {
      return ShoutcastStation.fromJson(jsonDecode(line));
    } on FormatException {
      return null;
    }
  }
}
