import "dart:async";
import "dart:io";

import "package:amped_storage/amped_storage.dart";
import "package:dart_mappable/dart_mappable.dart";
import "package:flutter/foundation.dart" show ValueChanged;
import "package:flutter_bloc/flutter_bloc.dart";

import "../api/updates_api.dart";
import "../install_target.dart";
import "../update_checker.dart";
import "../update_info.dart";

part "updates_bloc.mapper.dart";
part "updates_event.dart";
part "updates_state.dart";

/// New releases: finding them, as the mode allows, and downloading and
/// opening the one that suits how Amped was installed. It lives as long as
/// the app, so the dialog, Preferences and the shell all see one state.
class UpdatesBloc extends Bloc<UpdatesEvent, UpdatesState> {
  UpdatesBloc({
    required this.checker,
    required this.api,
    required this._store,
    required this.announce,
  }) : super(const UpdatesState()) {
    on<UpdatesStarted>(_onStarted);
    on<UpdatesModeChanged>(_onModeChanged);
    on<UpdatesReleaseFound>((event, emit) => _found(event.release, emit));
    on<UpdatesFetchRequested>((event, emit) => _fetch(emit));
    on<UpdatesOpenRequested>((event, emit) => _openDownload());
    on<UpdatesInstallRequested>((event, emit) async {
      await _fetch(emit);
      await _openDownload();
    });
    on<UpdatesWebsiteRequested>(
      (event, emit) => unawaited(api.open(UpdatesApi.website)),
    );
  }

  static const _modeKey = "amped.update_mode";

  /// The release whose installer automatic updating last opened.
  static const _openedKey = "amped.update_opened";

  final UpdateChecker checker;
  final UpdatesApi api;

  /// Shows the user a release.
  final ValueChanged<UpdateInfo> announce;

  final KeyValueStore _store;
  StreamSubscription<UpdateInfo>? _foundSubscription;

  Future<void> _onStarted(
    UpdatesStarted event,
    Emitter<UpdatesState> emit,
  ) async {
    final mode = UpdateMode.fromName(_store.getString(_modeKey));
    final target = await api.detectTarget();
    if (emit.isDone) return;
    emit(state.copyWith(mode: mode, target: target));
    _foundSubscription = checker.updates.listen(
      (release) => add(UpdatesReleaseFound(release)),
    );
    if (mode != UpdateMode.off) checker.start();
  }

  Future<void> _onModeChanged(
    UpdatesModeChanged event,
    Emitter<UpdatesState> emit,
  ) async {
    final before = state.mode;
    final mode = event.mode;
    if (mode == before) return;
    emit(state.copyWith(mode: mode));
    await _store.setString(_modeKey, mode.name);
    if (mode == UpdateMode.off) {
      checker.stop();
    } else if (before == UpdateMode.off) {
      checker.start();
    }
    // A release already found is not found again.
    final release = state.release;
    if (mode == UpdateMode.automatic &&
        release != null &&
        state.download == UpdateDownload.none) {
      await _found(release, emit);
    }
  }

  /// A release newer than the running app: announces it, in automatic mode
  /// once it is downloaded, and then opens it too.
  Future<void> _found(UpdateInfo release, Emitter<UpdatesState> emit) async {
    if (state.mode == UpdateMode.off) return;
    if (state.release?.version != release.version) {
      emit(
        state.copyWith(
          release: release,
          download: UpdateDownload.none,
          file: null,
        ),
      );
    } else {
      emit(state.copyWith(release: release));
    }
    if (state.mode != UpdateMode.automatic || state.asset == null) {
      announce(release);
      return;
    }
    await _fetch(emit);
    if (emit.isDone || !identical(state.release, release)) return;
    announce(release);
    if (state.download != UpdateDownload.done ||
        state.mode != UpdateMode.automatic) {
      return;
    }
    // Once for each release: it is announced again on every start until it
    // is installed.
    if (_store.getString(_openedKey) == release.version) return;
    await _store.setString(_openedKey, release.version);
    await _openDownload();
  }

  /// Downloads the file of the release to the Downloads folder.
  Future<void> _fetch(Emitter<UpdatesState> emit) async {
    final asset = state.asset;
    final release = state.release;
    if (asset == null || state.download == UpdateDownload.running) return;
    emit(state.copyWith(download: UpdateDownload.running, progress: 0));
    final result = await api.download(
      asset,
      kind: state.target?.kind,
      onProgress: (progress) {
        // Whole percents are all that show.
        if (emit.isDone ||
            state.release?.version != release?.version ||
            (progress * 100).floor() == (state.progress * 100).floor()) {
          return;
        }
        emit(state.copyWith(progress: progress));
      },
    );
    // A newer release has taken this one's place.
    if (emit.isDone || state.release?.version != release?.version) return;
    emit(
      state.copyWith(
        file: result.isSuccess ? result.value : null,
        download: result.isSuccess
            ? UpdateDownload.done
            : UpdateDownload.failed,
      ),
    );
  }

  /// Opens the downloaded installer; the folder it is in for an AppImage,
  /// which would only hand over to the running Amped, and when nothing opens
  /// the file.
  Future<void> _openDownload() async {
    final file = state.file;
    if (file == null) return;
    // Nothing else opens an APK, and its folder is the app's own.
    if (state.target?.kind == InstallKind.androidApk) {
      await api.install(file);
      return;
    }
    if (state.target?.kind != InstallKind.appImage &&
        await api.open(Uri.file(file.path))) {
      return;
    }
    await api.open(Uri.directory(file.parent.path));
  }

  @override
  Future<void> close() async {
    await _foundSubscription?.cancel();
    checker.dispose();
    return super.close();
  }
}
