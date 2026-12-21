import "package:amped_core/amped_core.dart";
import "package:bloc_concurrency/bloc_concurrency.dart";
import "package:dart_mappable/dart_mappable.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../classes/movie_match.dart";

part "dvd_match_bloc.mapper.dart";
part "dvd_match_event.dart";
part "dvd_match_state.dart";

/// Searching for the film a disc holds: the user types a title and the
/// candidates show. One Bloc per window.
class DvdMatchBloc extends Bloc<DvdMatchEvent, DvdMatchState> {
  DvdMatchBloc({
    required this.search,
    List<MovieMatch> candidates = const [],
  }) : super(DvdMatchState(results: candidates)) {
    // A newer search replaces one that is still waiting.
    on<DvdMatchSearched>(_onSearched, transformer: restartable());
  }

  final Future<Result<List<MovieMatch>, AppError>> Function(String query)
  search;

  Future<void> _onSearched(
    DvdMatchSearched event,
    Emitter<DvdMatchState> emit,
  ) async {
    final query = event.query.trim();
    if (query.isEmpty) return;
    emit(state.copyWith(phase: DvdMatchPhase.searching));
    final result = await search(query);
    emit(
      result.isSuccess
          ? state.copyWith(
              phase: DvdMatchPhase.done,
              results: result.value,
            )
          : state.copyWith(phase: DvdMatchPhase.failed, results: const []),
    );
  }
}
