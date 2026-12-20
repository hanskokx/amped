import "package:amped_core/amped_core.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_plex/amped_plex.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:dart_mappable/dart_mappable.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../api/remote_sources_api.dart";

part "remote_source_form_bloc.mapper.dart";
part "remote_source_form_event.dart";
part "remote_source_form_state.dart";

/// The form that adds a remote source or edits one: contacting the server,
/// signing in to Plex, and searching for podcasts.
class RemoteSourceFormBloc
    extends Bloc<RemoteSourceFormEvent, RemoteSourceFormState> {
  RemoteSourceFormBloc(this._api) : super(const RemoteSourceFormState()) {
    on<RemoteSourceFormSaved>(_onSaved);
    on<RemoteSourceFormPlexSignInRequested>(_onPlexSignIn);
    on<RemoteSourceFormPlexUsersRequested>(_onPlexUsers);
    on<RemoteSourceFormPlexUserSwitched>(_onPlexUserSwitched);
    on<RemoteSourceFormPodcastsSearched>(_onPodcastsSearched);
    on<RemoteSourceFormPodcastResultsCleared>(
      (event, emit) => emit(state.copyWith(results: null)),
    );
    on<RemoteSourceFormRemoved>(_onRemoved);
  }

  final RemoteSourcesApi _api;

  /// What the form shows of a failed call: the words of the source type's
  /// own exception, or what the error says.
  static SourceFailure failureOf(AppError error) => switch (error.cause) {
    final Object cause => sourceFailureOf(cause),
    null => SourceFailure.text(error.message),
  };

  Future<void> _onSaved(
    RemoteSourceFormSaved event,
    Emitter<RemoteSourceFormState> emit,
  ) async {
    if (state.saving) return;
    emit(state.copyWith(saving: true, error: null));
    final result = await _api.save(event.request);
    emit(
      result.isFailure
          ? state.copyWith(saving: false, error: failureOf(result.error))
          : state.copyWith(saving: false, saved: true),
    );
  }

  Future<void> _onPlexSignIn(
    RemoteSourceFormPlexSignInRequested event,
    Emitter<RemoteSourceFormState> emit,
  ) async {
    emit(state.copyWith(signingIn: true, error: null));
    final result = await _api.signInToPlex();
    emit(
      result.isFailure
          ? state.copyWith(signingIn: false, error: failureOf(result.error))
          : state.copyWith(
              signingIn: false,
              plexSignIn: result.value,
              plexSignIns: state.plexSignIns + 1,
            ),
    );
  }

  Future<void> _onPlexUsers(
    RemoteSourceFormPlexUsersRequested event,
    Emitter<RemoteSourceFormState> emit,
  ) async {
    if (!event.silent) emit(state.copyWith(signingIn: true, error: null));
    final result = await _api.plexHomeUsers(event.id);
    emit(
      result.isFailure
          ? state.copyWith(
              signingIn: false,
              error: event.silent ? state.error : failureOf(result.error),
            )
          : state.copyWith(
              signingIn: false,
              plexSignIn: result.value,
              plexSignIns: state.plexSignIns + 1,
            ),
    );
  }

  Future<void> _onPlexUserSwitched(
    RemoteSourceFormPlexUserSwitched event,
    Emitter<RemoteSourceFormState> emit,
  ) async {
    emit(state.copyWith(saving: true, error: null));
    final result = await _api.switchPlexUser(
      event.token,
      event.user,
      pin: event.pin,
    );
    emit(
      result.isFailure
          ? state.copyWith(saving: false, error: failureOf(result.error))
          : state.copyWith(
              saving: false,
              plexToken: result.value,
              switches: state.switches + 1,
            ),
    );
  }

  Future<void> _onPodcastsSearched(
    RemoteSourceFormPodcastsSearched event,
    Emitter<RemoteSourceFormState> emit,
  ) async {
    emit(state.copyWith(searching: true, error: null));
    final result = await _api.searchPodcasts(event.term);
    emit(
      result.isFailure
          ? state.copyWith(searching: false, error: failureOf(result.error))
          : state.copyWith(searching: false, results: result.value),
    );
  }

  Future<void> _onRemoved(
    RemoteSourceFormRemoved event,
    Emitter<RemoteSourceFormState> emit,
  ) async {
    await _api.remove(event.id);
    emit(state.copyWith(saved: true));
  }
}
