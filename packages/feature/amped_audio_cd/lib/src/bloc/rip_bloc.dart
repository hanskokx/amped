import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:bloc_concurrency/bloc_concurrency.dart";
import "package:dart_mappable/dart_mappable.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../classes/audio_disc.dart";
import "../rip/rip_api.dart";
import "../rip/rip_step.dart";
import "../settings/rip_settings.dart";

part "rip_bloc.mapper.dart";
part "rip_event.dart";
part "rip_state.dart";

/// Ripping one disc: the user picks a folder, starts and may stop. One Bloc
/// per window.
class RipBloc extends Bloc<RipEvent, RipState> {
  RipBloc({required this.disc, required this.api, this.options})
    : super(const RipState()) {
    on<RipFolderChosen>(
      (event, emit) =>
          emit(state.copyWith(folder: event.folder, phase: RipPhase.idle)),
    );
    // Stopping must be heard while a rip is running.
    on<RipStarted>(_onStarted, transformer: concurrent());
    on<RipStopped>((event, emit) => _stop = true, transformer: concurrent());
  }

  final AudioDisc disc;
  final RipApi api;

  /// How this rip is made; null for as the user's settings say.
  final RipOptions? options;
  bool _stop = false;

  Future<void> _onStarted(RipStarted event, Emitter<RipState> emit) async {
    final folder = state.folder;
    if (folder == null || state.phase == RipPhase.ripping) return;
    _stop = false;
    emit(state.copyWith(phase: RipPhase.ripping, track: 0, fraction: 0));
    final result = await api.rip(
      disc,
      Directory(folder),
      onProgress: (progress) {
        if (emit.isDone) return;
        emit(
          state.copyWith(
            track: progress.index,
            total: progress.total,
            fraction: progress.fraction,
            step: progress.step,
          ),
        );
      },
      isCancelled: () => _stop,
      options: options,
    );
    if (emit.isDone) return;
    if (result.isSuccess) {
      final summary = result.value;
      emit(
        state.copyWith(
          phase: RipPhase.done,
          written: summary.written.length,
          failed: summary.failed,
          outputFolder: summary.folder.path,
        ),
      );
    } else {
      emit(
        state.copyWith(
          phase: result.error is CancelledError
              ? RipPhase.stopped
              : RipPhase.folderFailed,
        ),
      );
    }
  }
}
