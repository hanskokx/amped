import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:dart_mappable/dart_mappable.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../api/system_tray_api.dart";
import "../classes/tray_mini_player_prefs.dart";
import "../classes/tray_mode.dart";

part "system_tray_bloc.mapper.dart";
part "system_tray_event.dart";
part "system_tray_state.dart";

/// How the user wants the system tray: the mode, and what the tray menu's
/// mini-player shows. A change is remembered at once and saved.
///
/// Starting and stopping the tray icon itself is the app's business: it is
/// bound up with hiding the windows, so the app does it when the state
/// changes.
class SystemTrayBloc extends Bloc<SystemTrayEvent, SystemTrayState> {
  SystemTrayBloc(this._api, {SystemTrayState? initial})
    : super(initial ?? const SystemTrayState()) {
    on<SystemTrayModeChanged>((event, emit) async {
      if (event.mode == state.mode) return;
      emit(state.copyWith(mode: event.mode));
      _logged(await _api.saveMode(event.mode));
    });
    on<SystemTrayMiniPlayerChanged>((event, emit) async {
      if (event.miniPlayer == state.miniPlayer) return;
      emit(state.copyWith(miniPlayer: event.miniPlayer));
      _logged(await _api.saveMiniPlayer(event.miniPlayer));
    });
    on<SystemTrayMissingChanged>(
      (event, emit) => emit(state.copyWith(missing: event.missing)),
    );
  }

  final SystemTrayApi _api;

  void _logged(Result<void, AppError> result) {
    if (result.isFailure) {
      Arcane.log(
        "Could not save the system tray settings",
        metadata: {"error": result.error.message},
        level: Level.warning,
        module: "SystemTrayBloc",
      );
    }
  }
}
