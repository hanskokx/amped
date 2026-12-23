import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:dart_mappable/dart_mappable.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../api/remote_sources_api.dart";
import "remote_source_form_bloc.dart";

part "share_setup_bloc.mapper.dart";
part "share_setup_event.dart";
part "share_setup_state.dart";

/// The saved password of the source being edited could not be read.
class _NoSavedPassword implements Exception {
  const _NoSavedPassword();
}

/// The guided setup of a network share: each step is tested before the next
/// one opens. While a test runs, further events are ignored.
class ShareSetupBloc extends Bloc<ShareSetupEvent, ShareSetupState> {
  ShareSetupBloc(
    this._api,
    this._probe, {
    required this.type,
    this.editing,
  }) : assert(type.isShare, "Only a share has a setup flow"),
       super(ShareSetupState(form: _formOf(editing))) {
    on<ShareSetupChanged>(_onChanged);
    on<ShareSetupNext>(_onNext);
    on<ShareSetupBack>(_onBack);
    on<ShareSetupFolderOpened>(_onFolderOpened);
    on<ShareSetupSaved>(_onSaved);
    on<ShareSetupRemoved>(_onRemoved);
  }

  final RemoteSourcesApi _api;
  final ShareProbe _probe;

  /// [RemoteSourceType.smb] or [RemoteSourceType.webdav].
  final RemoteSourceType type;

  /// The source being edited, or null for a new one.
  final RemoteSourceConfig? editing;

  /// The name last filled in, which another folder may replace.
  String _prefilled = "";

  /// What a pasted address set besides the host, which goes with that host.
  bool _portFromAddress = false;
  bool _pathFromAddress = false;
  bool _httpsFromAddress = false;

  bool get _isSamba => type == RemoteSourceType.smb;

  static ShareForm _formOf(RemoteSourceConfig? config) {
    if (config == null) return const ShareForm();
    final location = RemoteLocation.tryParse(config.server);
    final semicolon = config.user.indexOf(";");
    return ShareForm(
      host: location?.host ?? config.server,
      port: location?.port?.toString() ?? "",
      https:
          location == null ||
          location.scheme == RemoteScheme.smb ||
          location.secure,
      smb1Only: location?.smb1Only ?? false,
      guest: config.user.isEmpty,
      user: config.user.substring(semicolon + 1),
      domain: semicolon < 0 ? "" : config.user.substring(0, semicolon),
      path: location?.segments ?? const [],
      name: config.name,
      kind: config.kind,
    );
  }

  /// Takes what was typed. A change undoes the result of its step and of the
  /// ones after it; another kind of folder is searched for again.
  Future<void> _onChanged(
    ShareSetupChanged event,
    Emitter<ShareSetupState> emit,
  ) async {
    if (state.busy) return;
    final old = state.form;
    final form = _withoutPasted(old, event.form);
    final SetupStep? undone;
    if (form.host != old.host ||
        form.port != old.port ||
        form.https != old.https) {
      undone = SetupStep.server;
    } else if (form.guest != old.guest ||
        form.user != old.user ||
        form.domain != old.domain ||
        form.password != old.password ||
        form.smb1Only != old.smb1Only) {
      undone = SetupStep.signIn;
    } else if (!_samePath(form.path, old.path)) {
      undone = SetupStep.folder;
    } else {
      undone = null;
    }
    if (undone != null) {
      emit(
        state.copyWith(
          step: state.step.index < undone.index ? state.step : undone,
          form: form,
          input: null,
          failure: null,
          folders: null,
          playable: null,
          saveError: null,
        ),
      );
      return;
    }
    emit(state.copyWith(form: form, input: null, saveError: null));
    if (form.kind != old.kind && state.step == SetupStep.finish) {
      await _search(emit);
    }
  }

  /// [form] without what the pasted address of another host had set.
  ShareForm _withoutPasted(ShareForm old, ShareForm form) {
    if (form.port != old.port) _portFromAddress = false;
    if (form.https != old.https) _httpsFromAddress = false;
    if (!_samePath(form.path, old.path)) _pathFromAddress = false;
    String hostOf(ShareForm of) =>
        parseShareAddress(of.host).host.toLowerCase();
    if (form.host == old.host || hostOf(form) == hostOf(old)) return form;
    final without = form.copyWith(
      port: _portFromAddress ? "" : form.port,
      https: _httpsFromAddress || form.https,
      path: _pathFromAddress ? const [] : form.path,
    );
    _portFromAddress = _pathFromAddress = _httpsFromAddress = false;
    return without;
  }

  Future<void> _onNext(
    ShareSetupNext event,
    Emitter<ShareSetupState> emit,
  ) async {
    if (state.busy) return;
    switch (state.step) {
      case SetupStep.server:
        await _reach(emit);
      case SetupStep.signIn:
        await _signIn(emit);
      case SetupStep.folder:
        await _chooseFolder(emit);
      case SetupStep.finish:
        if (state.playable == null) await _search(emit);
    }
  }

  Future<void> _reach(Emitter<ShareSetupState> emit) async {
    final typed = state.form;
    if (typed.host.trim().isEmpty) {
      emit(state.copyWith(input: ShareInputProblem.noHost, failure: null));
      return;
    }
    // A whole address can be pasted where the host goes. It is taken apart
    // here and not as it is typed, which would undo a half-typed one.
    final address = parseShareAddress(typed.host);
    // A whole URL says all there is: what an earlier one set does not fill its
    // gaps.
    final whole = typed.host.contains("://");
    final dropPort = whole && address.port == null && _portFromAddress;
    final dropPath = whole && address.path.isEmpty && _pathFromAddress;
    final form = typed.copyWith(
      host: address.host,
      // Samba is always spoken to on 445.
      port: _isSamba || dropPort
          ? ""
          : address.port?.toString() ?? typed.port.trim(),
      https: address.secure ?? typed.https,
      path: address.path.isNotEmpty
          ? address.path
          : dropPath
          ? const []
          : typed.path,
    );
    final port = int.tryParse(form.port);
    if (form.port.isNotEmpty && (port == null || port < 1 || port > 65535)) {
      emit(state.copyWith(input: ShareInputProblem.invalidPort, failure: null));
      return;
    }
    final location = address.host.isEmpty ? null : _location(form);
    if (location == null) {
      emit(
        state.copyWith(
          input: null,
          failure: const ShareFailure(
            ShareStep.server,
            ShareProblem.hostNotFound,
          ),
        ),
      );
      return;
    }
    _portFromAddress =
        !dropPort && (_portFromAddress || !_isSamba && address.port != null);
    _pathFromAddress =
        !dropPath && (_pathFromAddress || address.path.isNotEmpty);
    _httpsFromAddress |= address.secure != null;
    emit(state.copyWith(form: form, busy: true, input: null, failure: null));
    try {
      await _probe.reach(location);
      emit(state.copyWith(step: SetupStep.signIn, busy: false));
    } on ShareFailure catch (failure) {
      emit(state.copyWith(busy: false, failure: failure));
    }
  }

  Future<void> _signIn(Emitter<ShareSetupState> emit) async {
    final form = state.form;
    final ShareInputProblem? lacking;
    if (form.guest) {
      lacking = null;
    } else if (form.user.trim().isEmpty) {
      lacking = ShareInputProblem.noUser;
    } else if (form.password.isEmpty &&
        _hasSavedPassword &&
        !savedPasswordUsable(form)) {
      lacking = ShareInputProblem.passwordNeeded;
    } else {
      lacking = null;
    }
    if (lacking != null) {
      emit(state.copyWith(input: lacking, failure: null));
      return;
    }
    emit(state.copyWith(busy: true, input: null, failure: null));
    // A Samba login is tried against the server: what is wrong with a typed
    // path is for the folder step. A WebDAV server may answer only below its
    // base path.
    final path = _isSamba ? const <String>[] : form.path;
    final List<String>? found;
    try {
      found = await _probe.signIn(await _signedIn(form, path: path));
    } on ShareFailure catch (failure) {
      emit(state.copyWith(busy: false, failure: failure));
      return;
    } on _NoSavedPassword {
      _sayUnreadable(emit);
      return;
    }
    if (_samePath(path, form.path)) {
      emit(
        state.copyWith(step: SetupStep.folder, busy: false, folders: found),
      );
      return;
    }
    if (emit.isDone) return;
    emit(state.copyWith(step: SetupStep.folder, folders: null));
    await _list(emit, form.path);
  }

  /// Lists [path] in the folder step's browser, and makes it the chosen
  /// folder. On failure both stay as they were.
  Future<void> _list(
    Emitter<ShareSetupState> emit,
    List<String> path,
  ) async {
    emit(state.copyWith(busy: true, input: null, failure: null));
    try {
      final folders = await _probe.folders(
        await _signedIn(state.form, path: path),
      );
      emit(
        state.copyWith(
          form: state.form.copyWith(path: path),
          folders: folders,
          busy: false,
        ),
      );
    } on ShareFailure catch (failure) {
      emit(state.copyWith(busy: false, failure: failure));
    } on _NoSavedPassword {
      _sayUnreadable(emit);
    }
  }

  Future<void> _onFolderOpened(
    ShareSetupFolderOpened event,
    Emitter<ShareSetupState> emit,
  ) async {
    if (state.busy || state.step != SetupStep.folder) return;
    await _list(emit, event.path);
  }

  Future<void> _chooseFolder(Emitter<ShareSetupState> emit) async {
    final path = [
      for (final part in state.form.path)
        if (part.isNotEmpty) part,
    ];
    if (_isSamba && path.isEmpty && state.folders == null) {
      emit(state.copyWith(input: ShareInputProblem.noShare, failure: null));
      return;
    }
    await _list(emit, path);
    // Nothing is left to test for once the page has been left.
    if (emit.isDone || state.failure != null || state.input != null) return;
    var form = state.form;
    if (form.name.isEmpty || form.name == _prefilled) {
      _prefilled = path.lastOrNull ?? form.host;
      form = form.copyWith(name: _prefilled);
    }
    emit(state.copyWith(step: SetupStep.finish, form: form));
    await _search(emit);
  }

  /// Looks for something to play in the chosen folder.
  Future<void> _search(Emitter<ShareSetupState> emit) async {
    emit(
      state.copyWith(busy: true, input: null, failure: null, playable: null),
    );
    try {
      final playable = await _probe.hasPlayable(
        await _signedIn(state.form, path: state.form.path),
        state.form.kind,
      );
      emit(state.copyWith(busy: false, playable: playable));
    } on ShareFailure catch (failure) {
      emit(state.copyWith(busy: false, failure: failure));
    } on _NoSavedPassword {
      _sayUnreadable(emit);
    }
  }

  void _onBack(ShareSetupBack event, Emitter<ShareSetupState> emit) {
    if (state.busy || state.step == SetupStep.server) return;
    emit(
      state.copyWith(
        step: SetupStep.values[state.step.index - 1],
        input: null,
        failure: null,
        saveError: null,
      ),
    );
  }

  Future<void> _onSaved(
    ShareSetupSaved event,
    Emitter<ShareSetupState> emit,
  ) async {
    if (state.busy || state.step != SetupStep.finish) return;
    final form = state.form;
    final server = _location(form)!.uri.toString();
    final source = editing;
    final settings = event.chosen
        ? event.settings
        : settingsFor(form.kind, event.settings);
    emit(state.copyWith(busy: true, saving: true, saveError: null));
    final result = await _api.save(
      source == null
          ? AddShare(
              type: type,
              name: form.name.trim(),
              url: server,
              user: form.login,
              password: form.guest ? "" : form.password,
              kind: form.kind,
              settings: settings,
            )
          : EditSource(
              id: source.id,
              name: form.name.trim().isEmpty ? source.name : form.name.trim(),
              server: server,
              user: form.login,
              password: _newPassword(form, source),
              kind: form.kind,
              settings: settings,
            ),
    );
    emit(
      result.isFailure
          ? state.copyWith(
              busy: false,
              saving: false,
              saveError: RemoteSourceFormBloc.failureOf(result.error),
            )
          : state.copyWith(busy: false, saving: false, saved: true),
    );
  }

  Future<void> _onRemoved(
    ShareSetupRemoved event,
    Emitter<ShareSetupState> emit,
  ) async {
    final source = editing;
    if (state.busy || source == null) return;
    emit(state.copyWith(busy: true, saving: true, saveError: null));
    final result = await _api.remove(source.id);
    emit(
      result.isFailure
          ? state.copyWith(
              busy: false,
              saving: false,
              saveError: RemoteSourceFormBloc.failureOf(result.error),
            )
          : state.copyWith(busy: false, saving: false, saved: true),
    );
  }

  /// The password an edit saves: null keeps the saved one, and a guest has
  /// none.
  String? _newPassword(ShareForm form, RemoteSourceConfig source) {
    if (form.guest) return source.user.isEmpty ? null : "";
    if (form.password.isNotEmpty) return form.password;
    return savedPasswordUsable(form) ? null : "";
  }

  bool get _hasSavedPassword => editing?.user.isNotEmpty ?? false;

  /// Whether an empty password in [form] stands for the saved one: only while
  /// it points at the server that one was saved for, with the same encryption
  /// and port. It is never sent anywhere else.
  bool savedPasswordUsable(ShareForm form) {
    final source = editing;
    if (source == null || !_hasSavedPassword) return false;
    final saved = RemoteLocation.tryParse(source.server);
    final now = _location(form, path: const []);
    if (saved == null || now == null) return false;
    int portOf(RemoteLocation of) => switch (of.scheme) {
      RemoteScheme.smb => 445,
      RemoteScheme.webdav => of.port ?? (of.secure ? 443 : 80),
    };
    return saved.scheme == now.scheme &&
        (saved.scheme == RemoteScheme.smb || saved.secure == now.secure) &&
        saved.host.toLowerCase() == now.host.toLowerCase() &&
        portOf(saved) == portOf(now);
  }

  void _sayUnreadable(Emitter<ShareSetupState> emit) => emit(
    state.copyWith(busy: false, input: ShareInputProblem.passwordUnreadable),
  );

  /// [settings] as given, unless the kind makes them wrong: a podcast share
  /// has to refresh by itself, so it gets the usual podcast settings where
  /// they were left alone, and what was set for podcasts does not stay with
  /// another kind.
  SourceSettings settingsFor(FolderKind kind, SourceSettings settings) {
    final wasPodcast = editing?.kind == FolderKind.podcasts;
    final isPodcast = kind == FolderKind.podcasts;
    if (wasPodcast && !isPodcast) {
      return SourceSettings.usualFor(podcast: false);
    }
    final usual = SourceSettings.usualFor(podcast: wasPodcast);
    final untouched =
        settings == usual && (editing == null || editing!.settings == usual);
    return !wasPodcast && isPodcast && untouched
        ? SourceSettings.usualFor(podcast: true)
        : settings;
  }

  /// The folder [path] on the server of [form], without a login; null when
  /// that makes no address.
  RemoteLocation? _location(ShareForm form, {List<String>? path}) =>
      RemoteLocation.tryParse(
        shareUrl(
          scheme: _isSamba ? RemoteScheme.smb : RemoteScheme.webdav,
          host: form.host,
          port: _isSamba ? null : int.tryParse(form.port),
          path: [
            for (final part in path ?? form.path)
              if (part.isNotEmpty) part,
          ],
          secure: form.https,
          smb1Only: form.smb1Only,
        ),
      );

  /// [_location] with the login of [form]; an empty password stands for the
  /// saved one where that may be used (see [savedPasswordUsable]). Throws
  /// [_NoSavedPassword] when it can't be read.
  Future<RemoteLocation> _signedIn(
    ShareForm form, {
    required List<String> path,
  }) async {
    final location = _location(form, path: path)!;
    if (form.guest) return location;
    var password = form.password;
    final source = editing;
    if (password.isEmpty && source != null && savedPasswordUsable(form)) {
      final saved = await _api.savedPassword(source.id);
      final value = saved.isFailure ? null : saved.value;
      if (value == null) throw const _NoSavedPassword();
      password = value;
    }
    return location.withLogin(form.login, password);
  }

  static bool _samePath(List<String> a, List<String> b) =>
      a.length == b.length &&
      Iterable<int>.generate(a.length).every((i) => a[i] == b[i]);
}
