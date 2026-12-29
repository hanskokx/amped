import "dart:async";
import "dart:typed_data";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_skin/amped_skin.dart";
import "package:dart_mappable/dart_mappable.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../api/archive_skin_library.dart";
import "../api/skin_archive_api.dart";

part "skin_browser_bloc.mapper.dart";
part "skin_browser_event.dart";
part "skin_browser_state.dart";

/// Installs the downloaded skin archive and makes it the active skin.
typedef SkinInstallFn = Future<SkinInfo> Function(
  Uint8List bytes, {
  String? name,
  String? fileName,
  Uri? source,
});

/// The online skin browser: pages of the Internet Archive's skins, searched,
/// sorted and installed.
class SkinBrowserBloc extends Bloc<SkinBrowserEvent, SkinBrowserState> {
  SkinBrowserBloc({
    required this._api,
    required this._install,
    required this.classicOnly,
  }) : super(const SkinBrowserState()) {
    on<SkinBrowserLoaded>(_onLoaded);
    on<SkinBrowserSearched>(
      (event, emit) => _search(event.text, emit),
    );
    on<SkinBrowserSorted>(_onSorted);
    on<SkinBrowserFiltered>(_onFiltered);
    on<SkinBrowserDownloaded>(_onDownloaded);
  }

  final SkinArchiveApi _api;
  final SkinInstallFn _install;

  /// Whether modern skins are left out.
  final bool classicOnly;

  final Map<String, Future<Uint8List>> _shots = {};

  /// Bumped per new search so a slow, superseded reply is dropped.
  int _generation = 0;

  /// A picture of [skin], fetched once. One that does not arrive is asked for
  /// again, and a failure is not kept: the next look at it tries afresh.
  Future<Uint8List> screenshot(ArchiveSkin skin) =>
      _shots[skin.id] ??= _fetchShot(skin);

  Future<Uint8List> _fetchShot(ArchiveSkin skin) async {
    try {
      return await _api.screenshot(skin);
    } on Object {
      try {
        return await _api.screenshot(skin);
      } on Object {
        unawaited(_shots.remove(skin.id));
        rethrow;
      }
    }
  }

  /// Asks for a page, and completes when it is here (at once when a page is
  /// being fetched already and [reset] is false).
  Future<void> loadPage({required bool reset}) {
    if (!reset && (state.loading || !state.hasMore)) return Future.value();
    final done = stream.firstWhere((s) => !s.loading);
    add(SkinBrowserLoaded(reset: reset));
    return done;
  }

  Future<void> _onLoaded(
    SkinBrowserLoaded event,
    Emitter<SkinBrowserState> emit,
  ) => _load(emit, reset: event.reset);

  Future<void> _search(String text, Emitter<SkinBrowserState> emit) {
    return _load(emit, reset: true, query: text.trim());
  }

  Future<void> _onSorted(
    SkinBrowserSorted event,
    Emitter<SkinBrowserState> emit,
  ) {
    if (event.sort == state.sort) return Future.value();
    return _load(emit, reset: true, sort: event.sort);
  }

  Future<void> _onFiltered(
    SkinBrowserFiltered event,
    Emitter<SkinBrowserState> emit,
  ) {
    if (event.kind == state.kind) return Future.value();
    return _load(emit, reset: true, kind: event.kind);
  }

  Future<void> _load(
    Emitter<SkinBrowserState> emit, {
    required bool reset,
    String? query,
    SkinSort? sort,
    SkinKind? kind,
  }) async {
    // A request that was queued before the last page came in may find
    // there is nothing left.
    if (!reset && (state.loading || !state.hasMore)) return;
    if (reset) _generation++;
    final generation = _generation;
    // One change to loading, with what the new listing is for, so that a
    // listener sees no half-done state.
    emit(
      state.copyWith(
        skins: reset ? [] : state.skins,
        total: reset ? 0 : state.total,
        next: reset ? 0 : state.next,
        query: query ?? state.query,
        sort: sort ?? state.sort,
        kind: kind ?? state.kind,
        loading: true,
        error: null,
      ),
    );
    final from = state.next;
    final result = await _api.browse(
      query: state.query,
      sort: state.sort,
      kind: classicOnly ? SkinKind.classic : state.kind,
      offset: from,
    );
    if (generation != _generation) return;
    if (result.isFailure) {
      final online = await _api.isOnline();
      if (generation != _generation) return;
      final picked = classicOnly ? SkinKind.all : state.kind;
      // The picked kind's source is down: go back to the others.
      if (online && from == 0 && picked != SkinKind.all) {
        final down = {...state.down, picked};
        if (down.length < SkinKind.sources.length) {
          emit(state.copyWith(down: down));
          return _load(emit, reset: true, kind: SkinKind.all);
        }
      }
      emit(
        state.copyWith(
          loading: false,
          error: result.error,
          offline: !online,
          // With every source down, none is offered.
          down: online && from == 0 && picked == SkinKind.all && !classicOnly
              ? SkinKind.sources
              : state.down,
        ),
      );
      return;
    }
    final page = result.value;
    // A shuffled listing can repeat a skin from an earlier page.
    final seen = {for (final skin in state.skins) skin.id};
    final skins = [
      ...state.skins,
      for (final skin in page.skins)
        if ((!classicOnly || !skin.modern) && seen.add(skin.id)) skin,
    ];
    final next = page.next ?? from + page.skins.length;
    emit(
      state.copyWith(
        skins: skins,
        next: next,
        // A page that gets no further is the last, whatever the count says.
        total: next > from ? page.total : next,
        // A first page says which sources answer.
        down: from > 0
            ? state.down
            : !classicOnly && state.kind == SkinKind.all
            ? page.down
            : state.down.difference({
                classicOnly ? SkinKind.classic : state.kind,
              }),
        loading: false,
      ),
    );
  }

  Future<void> _onDownloaded(
    SkinBrowserDownloaded event,
    Emitter<SkinBrowserState> emit,
  ) async {
    final skin = event.skin;
    if (state.installing.contains(skin.id)) return;
    emit(
      state.copyWith(
        installing: {...state.installing, skin.id},
        failed: {...state.failed}..remove(skin.id),
      ),
    );
    final downloaded = await _api.download(skin);
    AppError? failure = downloaded.isFailure ? downloaded.error : null;
    if (failure != null) {
      Arcane.log(
        "Could not download the skin",
        metadata: {"skin": "${skin.pageUrl}", "error": "$failure"},
        level: Level.warning,
        module: "SkinBrowser",
      );
    }
    if (failure == null) {
      try {
        await _install(
          downloaded.value,
          name: skin.title,
          fileName: skin.installFileName,
          source: skin.pageUrl,
        );
      } on Object catch (error) {
        // Installing runs code of the app's, whatever it throws is a failure
        // to install.
        Arcane.log(
          "Could not install the skin",
          metadata: {"skin": "${skin.pageUrl}", "error": "$error"},
          level: Level.warning,
          module: "SkinBrowser",
        );
        failure = UnexpectedError("$error", cause: error);
      }
    }
    emit(
      state.copyWith(
        installing: {...state.installing}..remove(skin.id),
        installed: failure == null
            ? {...state.installed, skin.id}
            : state.installed,
        failed: failure == null
            ? state.failed
            : {...state.failed, skin.id: failure},
      ),
    );
  }
}
