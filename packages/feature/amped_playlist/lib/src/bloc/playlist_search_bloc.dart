import "dart:async";

import "package:dart_mappable/dart_mappable.dart";
import "package:flutter/foundation.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../classes/playlist.dart";
import "../classes/playlist_search.dart";

part "playlist_search_bloc.mapper.dart";
part "playlist_search_event.dart";
part "playlist_search_state.dart";

/// Jump to file: the entries of a playlist that match what is typed, and
/// which of them is highlighted. It searches again when the playlist
/// changes.
class PlaylistSearchBloc
    extends Bloc<PlaylistSearchEvent, PlaylistSearchState> {
  PlaylistSearchBloc(this._playlist) : super(const PlaylistSearchState()) {
    on<PlaylistSearchQueryChanged>(
      (event, emit) => emit(
        PlaylistSearchState(
          query: event.query,
          matches: PlaylistSearch.search(_playlist, event.query),
        ),
      ),
    );
    on<PlaylistSearchPlaylistChanged>(
      (event, emit) => emit(
        state.copyWith(
          matches: PlaylistSearch.search(_playlist, state.query),
          highlight: 0,
        ),
      ),
    );
    on<PlaylistSearchHighlightMoved>((event, emit) {
      if (state.matches.isEmpty) return;
      final row = event.to ?? state.highlight + event.delta;
      emit(state.copyWith(highlight: row.clamp(0, state.matches.length - 1)));
    });
    _playlist.addListener(_changed);
  }

  final Playlist _playlist;

  /// Searches again, unless that would show the same: the playlist also
  /// changes per drag update of a selection.
  void _changed() {
    if (state.highlight == 0 &&
        listEquals(
          PlaylistSearch.search(_playlist, state.query),
          state.matches,
        )) {
      return;
    }
    add(const PlaylistSearchPlaylistChanged());
  }

  @override
  Future<void> close() {
    _playlist.removeListener(_changed);
    return super.close();
  }
}
