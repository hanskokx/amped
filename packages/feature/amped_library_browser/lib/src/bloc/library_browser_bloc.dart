import "package:amped_logging/amped_logging.dart";
import "package:dart_mappable/dart_mappable.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../api/library_browser_api.dart";
import "../classes/library_view_settings.dart";

part "library_browser_bloc.mapper.dart";
part "library_browser_event.dart";
part "library_browser_state.dart";

/// Keeps how the Media Library was left, and saves it as it changes.
class LibraryBrowserBloc
    extends Bloc<LibraryBrowserEvent, LibraryBrowserState> {
  LibraryBrowserBloc(this._api, {LibraryBrowserState? initial})
    : super(initial ?? const LibraryBrowserState()) {
    on<LibraryBrowserStarted>(_onStarted);
    on<LibraryBrowserSettingsChanged>(
      (event, emit) => _change(event.settings, emit, preferences: false),
    );
    on<LibraryBrowserPreferencesChanged>(
      (event, emit) => _change(event.settings, emit, preferences: true),
    );
  }

  final LibraryBrowserApi _api;

  Future<void> _onStarted(
    LibraryBrowserStarted event,
    Emitter<LibraryBrowserState> emit,
  ) async {
    if (state.read) return;
    final result = await _api.read();
    final saved = result.isSuccess ? result.value : null;
    emit(
      saved == null || state.saved
          ? state.copyWith(read: true)
          : state.copyWith(read: true, saved: true, settings: saved),
    );
  }

  Future<void> _change(
    LibraryViewSettings settings,
    Emitter<LibraryBrowserState> emit, {
    required bool preferences,
  }) async {
    emit(
      state.copyWith(
        settings: settings,
        saved: true,
        preferencesRevision: state.preferencesRevision + (preferences ? 1 : 0),
      ),
    );
    final result = await _api.save(settings);
    if (result.isFailure) {
      Arcane.log(
        "Could not save the Media Library settings",
        metadata: {"error": result.error.message},
        level: Level.warning,
        module: "LibraryBrowserBloc",
      );
    }
  }
}
