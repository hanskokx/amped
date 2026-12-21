import "package:amped_media_source/amped_media_source.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:dart_mappable/dart_mappable.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../api/remote_sources_api.dart";
import "remote_source_form_bloc.dart";

part "add_podcast_bloc.mapper.dart";
part "add_podcast_event.dart";
part "add_podcast_state.dart";

/// The dialog that searches for podcasts and subscribes to them.
class AddPodcastBloc extends Bloc<AddPodcastEvent, AddPodcastState> {
  AddPodcastBloc(this._api) : super(const AddPodcastState()) {
    on<AddPodcastSearched>(_onSearched);
    on<AddPodcastSubscribed>(_onSubscribed);
  }

  final RemoteSourcesApi _api;

  Future<void> _onSearched(
    AddPodcastSearched event,
    Emitter<AddPodcastState> emit,
  ) async {
    final term = event.term.trim();
    if (term.isEmpty || state.searching) return;
    emit(state.copyWith(searching: true, error: null));
    final result = await _api.searchPodcasts(term);
    emit(
      result.isFailure
          ? state.copyWith(
              searching: false,
              error: RemoteSourceFormBloc.failureOf(result.error),
            )
          : state.copyWith(searching: false, results: result.value),
    );
  }

  Future<void> _onSubscribed(
    AddPodcastSubscribed event,
    Emitter<AddPodcastState> emit,
  ) async {
    if (state.subscribing != null) return;
    final feed = event.feed;
    emit(state.copyWith(subscribing: feed, error: null));
    final result = await _api.save(event.request);
    emit(
      result.isFailure
          ? state.copyWith(
              subscribing: null,
              error: RemoteSourceFormBloc.failureOf(result.error),
            )
          : state.copyWith(
              subscribing: null,
              subscribed: [...state.subscribed, feed],
            ),
    );
  }
}
