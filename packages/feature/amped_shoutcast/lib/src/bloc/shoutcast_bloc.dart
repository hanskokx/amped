import "dart:async";
import "dart:convert";

import "package:amped_core/amped_core.dart";
import "package:amped_storage/amped_storage.dart";
import "package:dart_mappable/dart_mappable.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../api/radio_browser_api.dart";
import "../api/shoutcast_api.dart";
import "../classes/radio_station.dart";

part "shoutcast_bloc.mapper.dart";
part "shoutcast_event.dart";
part "shoutcast_state.dart";

/// The radio explorer: which directory is asked, the Shoutcast developer key, the genres, the list on show
/// (the top stations, a genre, a search or the favorites) and the favorites.
/// The directory is asked only for the list the user looks at, so what is
/// playing now comes with it and nothing is polled.
class ShoutcastBloc extends Bloc<ShoutcastEvent, ShoutcastState> {
  ShoutcastBloc({
    required this.api,
    required this.radioBrowser,
    required this.store,
    required this.secrets,
  }) : super(const ShoutcastState()) {
    on<ShoutcastStarted>(_onStarted);
    on<ShoutcastSourceChosen>(_onSourceChosen);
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

  static const _sourceKey = "amped.radio_source";
  static const _keyName = "amped.shoutcast_key";
  static const _favoritesKey = "amped.shoutcast_favorites";

  /// The Shoutcast directory, which answers to the user's key.
  final ShoutcastApi api;

  /// The Radio Browser directory, which needs no key.
  final RadioBrowserApi radioBrowser;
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
    final source =
        ShoutcastSource.values.asNameMap()[store.getString(
          _sourceKey,
        )];
    emit(
      state.copyWith(
        favorites: favorites,
        key: key ?? "",
        source: source ?? ShoutcastSource.radioBrowser,
        ready: true,
      ),
    );
    await _loadAll(emit);
  }

  Future<void> _loadAll(Emitter<ShoutcastState> emit) async {
    if (!state.usable) return;
    await _loadGenres(emit);
    await _load(emit);
  }

  Future<void> _onSourceChosen(
    ShoutcastSourceChosen event,
    Emitter<ShoutcastState> emit,
  ) async {
    if (event.source == state.source) return;
    _request++;
    await store.setString(_sourceKey, event.source.name);
    emit(
      state.copyWith(
        source: event.source,
        genres: const [],
        stations: const [],
        list: ShoutcastList.top,
        genre: null,
        query: "",
        error: null,
        loading: false,
      ),
    );
    await _loadAll(emit);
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
    await _loadAll(emit);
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
    final result = switch (state.source) {
      ShoutcastSource.shoutcast => await api.genres(state.key),
      ShoutcastSource.radioBrowser => await radioBrowser.genres(),
    };
    if (emit.isDone || result.isFailure) return;
    emit(state.copyWith(genres: result.value));
  }

  Future<void> _load(Emitter<ShoutcastState> emit) async {
    final key = state.key;
    if (!state.usable || state.list == ShoutcastList.favorites) return;
    final request = ++_request;
    emit(state.copyWith(loading: true, error: null));
    final genre = state.genre ?? "";
    final result = switch ((state.source, state.list)) {
      (ShoutcastSource.shoutcast, ShoutcastList.genre) => await api.byGenre(
        key,
        genre,
      ),
      (ShoutcastSource.shoutcast, ShoutcastList.search) => await api.search(
        key,
        state.query,
      ),
      (ShoutcastSource.shoutcast, _) => await api.top(key),
      (ShoutcastSource.radioBrowser, ShoutcastList.genre) =>
        await radioBrowser.byGenre(genre),
      (ShoutcastSource.radioBrowser, ShoutcastList.search) =>
        await radioBrowser.search(state.query),
      (ShoutcastSource.radioBrowser, _) => await radioBrowser.top(),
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

  static RadioStation? _decode(String line) {
    try {
      return RadioStation.fromJson(jsonDecode(line));
    } on FormatException {
      return null;
    }
  }
}
