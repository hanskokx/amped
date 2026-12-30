import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../api/remote_sources_api.dart";
import "../bloc/share_setup_bloc.dart";
import "../generated/remote_sources_localizations.dart";
import "../widgets/folder_kind_dialog.dart";
import "../widgets/preferences_subpage_header.dart";
import "../widgets/share_folder_browser.dart";
import "../widgets/source_cover.dart";
import "../widgets/source_panel.dart";
import "source_form.dart";

/// Adds a Samba or WebDAV share, or edits one, a step at a time: each step is
/// tested before the next one opens.
class ShareSetupPage extends StatefulWidget {
  const ShareSetupPage({
    required this.sources,
    required this.type,
    required this.onDone,
    this.onBack,
    this.editing,
    this.showBack = true,
    @visibleForTesting this.api,
    @visibleForTesting this.probe,
    super.key,
  });

  final LibrarySourceManager sources;

  /// [RemoteSourceType.smb] or [RemoteSourceType.webdav].
  final RemoteSourceType type;

  /// Called when the source is saved or removed, or the setup is cancelled.
  final VoidCallback onDone;

  /// Where going back from the first step leads; [onDone] when null.
  final VoidCallback? onBack;

  /// The source being edited; null adds a new one.
  final RemoteSourceConfig? editing;

  /// Whether the header draws a back arrow: not where the page has a back
  /// button of its own, which steps back the same way.
  final bool showBack;

  /// What the page saves with; the one for [sources] when null.
  final RemoteSourcesApi? api;

  /// What tests each step.
  final ShareProbe? probe;

  @override
  State<ShareSetupPage> createState() => _ShareSetupPageState();
}

class _ShareSetupPageState extends State<ShareSetupPage> {
  late final ShareSetupBloc _bloc = ShareSetupBloc(
    widget.api ?? RemoteSourcesApi(widget.sources),
    widget.probe ?? ShareProbe(),
    type: widget.type,
    editing: widget.editing,
  );

  bool get _samba => widget.type == RemoteSourceType.smb;

  /// The form the fields were last filled from.
  late ShareForm _filled = _bloc.state.form;

  late final _address = TextEditingController(text: _addressOf(_filled));
  late final _port = TextEditingController(text: _filled.port);
  late final _user = TextEditingController(text: _filled.user);
  late final _domain = TextEditingController(text: _filled.domain);
  late final _password = TextEditingController(text: _filled.password);
  late final _path = TextEditingController(text: _filled.path.join("/"));
  late final _name = TextEditingController(text: _filled.name);

  bool _showPassword = false;

  /// The settings as the user set them, or null while they are the usual ones.
  SourceSettings? _chosen;

  /// Whether [_chosen] was last changed while the share held podcasts.
  bool _chosenForPodcasts = false;

  /// The step on screen.
  late SetupStep _step = _bloc.state.step;

  @override
  void dispose() {
    for (final controller in [
      _address,
      _port,
      _user,
      _domain,
      _password,
      _path,
      _name,
    ]) {
      controller.dispose();
    }
    unawaited(_bloc.close());
    super.dispose();
  }

  /// WebDAV's address is the host and the path below it, in one field.
  String _addressOf(ShareForm form) =>
      _samba ? form.host : [form.host, ...form.path].join("/");

  /// Puts into the fields what the bloc changed of [form], such as a pasted
  /// address taken apart. What is being typed is left alone.
  void _fill(ShareForm form) {
    final before = _filled;
    _filled = form;
    void put(TextEditingController field, String was, String now) {
      if (was != now && field.text != now) field.text = now;
    }

    put(_address, _addressOf(before), _addressOf(form));
    put(_port, before.port, form.port);
    put(_path, before.path.join("/"), form.path.join("/"));
    put(_name, before.name, form.name);
  }

  /// Starts a step afresh: the password is hidden again, and the path field
  /// holds the folder chosen, not one typed and left.
  void _enter(SetupStep step) {
    if (step == _step) return;
    if (step == SetupStep.folder) {
      _path.text = _bloc.state.form.path.join("/");
    }
    setState(() {
      _step = step;
      _showPassword = false;
    });
  }

  /// Drops what was set for podcasts once the share holds something else.
  void _forgetPodcastSettings(FolderKind kind) {
    if (kind == FolderKind.podcasts || !_chosenForPodcasts) return;
    _chosen = null;
    _chosenForPodcasts = false;
  }

  void _change(ShareForm Function(ShareForm form) edit) =>
      _bloc.add(ShareSetupChanged(edit(_bloc.state.form)));

  /// The path in the folder step's field.
  List<String> get _typedPath => [
    for (final part in _path.text.split(RegExp(r"[\\/]")))
      if (part.isNotEmpty) part,
  ];

  void _next() {
    final state = _bloc.state;
    if (state.step == SetupStep.folder &&
        !listEquals(_typedPath, state.form.path)) {
      _change((form) => form.copyWith(path: _typedPath));
    }
    _bloc.add(const ShareSetupNext());
  }

  void _openFolder(List<String> path) =>
      _bloc.add(ShareSetupFolderOpened(path));

  /// Goes one step back, and leaves the page from the first one, or while a
  /// test runs. A save can't be left.
  void _back() {
    final state = _bloc.state;
    if (state.saving) return;
    if (state.busy || state.step == SetupStep.server) {
      (widget.onBack ?? widget.onDone)();
    } else {
      _bloc.add(const ShareSetupBack());
    }
  }

  SourceSettings _settings(FolderKind kind) =>
      _chosen ??
      _bloc.settingsFor(
        kind,
        widget.editing?.settings ?? const SourceSettings.music(),
      );

  void _save() => _bloc.add(
    ShareSetupSaved(
      _settings(_bloc.state.form.kind),
      chosen: _chosen != null,
    ),
  );

  Future<void> _pickKind() async {
    final platform = Theme.of(context).platform;
    final kind = await pickFolderKind(
      context,
      kinds:
          platform == TargetPlatform.android || platform == TargetPlatform.iOS
          ? handheldFolderKinds
          : FolderKind.values,
      selected: _bloc.state.form.kind,
    );
    if (kind != null && mounted) _change((form) => form.copyWith(kind: kind));
  }

  Future<void> _remove(RemoteSourceConfig editing) async {
    final confirmed = await confirmSourceRemoval(
      context,
      widget.sources,
      editing,
    );
    if (confirmed && mounted) _bloc.add(const ShareSetupRemoved());
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<ShareSetupBloc, ShareSetupState>(
        bloc: _bloc,
        listenWhen: (previous, current) =>
            previous.form != current.form ||
            previous.step != current.step ||
            previous.saved != current.saved ||
            previous.saveError != current.saveError,
        listener: (context, state) {
          _fill(state.form);
          _forgetPodcastSettings(state.form.kind);
          _enter(state.step);
          if (state.saved) {
            ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
            widget.onDone();
          } else if (state.saveError case final error?) {
            showSourceError(context, error);
          }
        },
        builder: (context, state) {
          final localizations = AppLocalizations.of(context);
          final l10n = RemoteSourcesLocalizations.of(context);
          final editing = widget.editing;
          final page = CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): () {
                if (!state.saving) widget.onDone();
              },
            },
            child: Column(
              children: [
                ContentWidth(
                  maxWidth: sourceFormWidth,
                  child: PreferencesSubpageHeader(
                    title: editing == null
                        ? l10n.libraryAddSourceTitle(
                            widget.type.title(localizations),
                          )
                        : l10n.libraryEditSourceTitle(editing.name),
                    leading: SourceCover(type: widget.type),
                    showBack: widget.showBack,
                    onBack: state.saving ? null : _back,
                  ),
                ),
                Flexible(
                  child: FadedEdges(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: ContentWidth(
                        maxWidth: sourceFormWidth,
                        child: Column(
                          // Each step is a page of its own: its first field
                          // takes the focus.
                          key: ValueKey(state.step),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _StepTitle(state.step),
                            sourceGap,
                            switch (state.step) {
                              SetupStep.server => _ServerStep(
                                samba: _samba,
                                state: state,
                                editing: editing != null,
                                address: _address,
                                port: _port,
                                // The address field holds WebDAV's path too.
                                onAddress: (text) => _change(
                                  (form) => _samba
                                      ? form.copyWith(host: text)
                                      : form.copyWith(
                                          host: text,
                                          path: const [],
                                        ),
                                ),
                                onPort: (port) => _change(
                                  (form) => form.copyWith(port: port),
                                ),
                                onHttps: (https) => _change(
                                  (form) => form.copyWith(https: https),
                                ),
                                onSubmit: _next,
                              ),
                              SetupStep.signIn => _SignInStep(
                                samba: _samba,
                                state: state,
                                editing: editing != null,
                                savedPassword: _bloc.savedPasswordUsable(
                                  state.form,
                                ),
                                passwordChanged:
                                    (editing?.user.isNotEmpty ?? false) &&
                                    !_bloc.savedPasswordUsable(state.form),
                                user: _user,
                                domain: _domain,
                                password: _password,
                                showPassword: _showPassword,
                                onShowPassword: () => setState(
                                  () => _showPassword = !_showPassword,
                                ),
                                onChanged: _change,
                                onSubmit: _next,
                              ),
                              SetupStep.folder => _FolderStep(
                                samba: _samba,
                                state: state,
                                path: _path,
                                onOpen: _openFolder,
                                // Lists what was typed; Next chooses it.
                                onSubmit: () => _openFolder(_typedPath),
                              ),
                              SetupStep.finish => _FinishStep(
                                samba: _samba,
                                state: state,
                                name: _name,
                                onName: (name) => _change(
                                  (form) => form.copyWith(name: name),
                                ),
                                onKind: () => unawaited(_pickKind()),
                                onRetry: _next,
                                onSubmit: _save,
                                options: SourceOptions(
                                  settings: _settings(state.form.kind),
                                  episodes:
                                      state.form.kind == FolderKind.podcasts,
                                  sources: widget.sources,
                                  editingId: editing?.id,
                                  onChanged: (settings) => setState(() {
                                    _chosen = settings;
                                    _chosenForPodcasts =
                                        state.form.kind == FolderKind.podcasts;
                                  }),
                                ),
                              ),
                            },
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ContentWidth(
                    maxWidth: sourceFormWidth,
                    child: _Footer(
                      state: state,
                      editing: editing,
                      onRemove: _remove,
                      onCancel: widget.onDone,
                      onBack: _back,
                      onNext: _next,
                      onSave: _save,
                    ),
                  ),
                ),
              ],
            ),
          );
          if (widget.showBack) return page;
          // The page around this has the back button: it steps back here.
          return PopScope(
            canPop: state.step == SetupStep.server && widget.onBack == null,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _back();
            },
            child: page,
          );
        },
      );
}

class _StepTitle extends StatelessWidget {
  const _StepTitle(this.step);

  final SetupStep step;

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    return Text(
      l10n.shareStep(step.index + 1, switch (step) {
        SetupStep.server => l10n.shareStepServer,
        SetupStep.signIn => l10n.shareStepSignIn,
        SetupStep.folder => l10n.shareStepFolder,
        SetupStep.finish => l10n.shareStepFinish,
      }),
      style: Theme.of(context).textTheme.titleSmall,
    );
  }
}

/// Something that is wrong, with what the system said of it underneath.
class _Problem extends StatelessWidget {
  const _Problem(this.message, [this.detail = ""]);

  final String message;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PlatformGlyph(
          Icons.error_outline,
          size: 16,
          color: theme.colorScheme.error,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
              if (detail.isNotEmpty)
                PlatformSelectableText(
                  detail,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Why the step did not pass; nothing when it did.
class _Outcome extends StatelessWidget {
  const _Outcome(this.state, {required this.samba});

  final ShareSetupState state;
  final bool samba;

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    if (state.input case final input?) {
      return _Problem(switch (input) {
        ShareInputProblem.noHost => l10n.shareNoHost,
        ShareInputProblem.invalidPort => l10n.shareInvalidPort,
        ShareInputProblem.noUser => l10n.shareNoUser,
        ShareInputProblem.passwordNeeded => l10n.sharePasswordNeeded,
        ShareInputProblem.passwordUnreadable => l10n.sharePasswordUnreadable,
        ShareInputProblem.noShare => l10n.shareNoShare,
      });
    }
    final failure = state.failure;
    if (failure == null) return const SizedBox.shrink();
    return _Problem(switch (failure.problem) {
      ShareProblem.hostNotFound => l10n.shareProblemHostNotFound,
      ShareProblem.unreachable =>
        samba
            ? l10n.shareProblemUnreachableSamba
            : l10n.shareProblemUnreachable,
      ShareProblem.timedOut => l10n.shareProblemTimedOut,
      ShareProblem.badCertificate => l10n.shareProblemCertificate,
      ShareProblem.loginRefused => l10n.shareProblemLogin,
      ShareProblem.guestRefused => l10n.shareProblemGuest,
      ShareProblem.noCommonVersion => l10n.shareProblemVersion,
      ShareProblem.folderNotFound => l10n.shareProblemNoFolder,
      ShareProblem.folderForbidden => l10n.shareProblemForbidden,
      ShareProblem.other => l10n.shareProblemOther,
    }, failure.reason?.describe(AppLocalizations.of(context)) ?? "");
  }
}

class _ServerStep extends StatelessWidget {
  const _ServerStep({
    required this.samba,
    required this.state,
    required this.editing,
    required this.address,
    required this.port,
    required this.onAddress,
    required this.onPort,
    required this.onHttps,
    required this.onSubmit,
  });

  final bool samba;
  final ShareSetupState state;
  final bool editing;
  final TextEditingController address;
  final TextEditingController port;
  final ValueChanged<String> onAddress;
  final ValueChanged<String> onPort;
  final ValueChanged<bool> onHttps;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    final form = state.form;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          samba ? l10n.shareServerHintSamba : l10n.shareServerHintWebdav,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        sourceGap,
        PlatformFormBox(
          rows: [
            PlatformFormRow(
              l10n.librarySourceServer,
              PlatformTextField(
                key: const ValueKey("share-address"),
                controller: address,
                autofocus: true,
                enabled: !state.busy,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
                decoration: sourceDecoration(
                  hint: samba ? "nas.local" : "cloud.example.com/dav",
                ),
                onChanged: onAddress,
                onSubmitted: (_) => onSubmit(),
              ),
            ),
          ],
        ),
        if (!samba) ...[
          PlatformSwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: PlatformGlyph(
              form.https ? Icons.lock_outline : Icons.lock_open,
            ),
            title: Text(l10n.shareHttps),
            value: form.https,
            onChanged: state.busy ? null : onHttps,
          ),
          PlatformFormBox(
            rows: [
              PlatformFormRow(
                l10n.sharePort,
                PlatformTextField(
                  key: const ValueKey("share-port"),
                  controller: port,
                  enabled: !state.busy,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  decoration: sourceDecoration(
                    hint: form.https ? "443" : "80",
                  ),
                  onChanged: onPort,
                  onSubmitted: (_) => onSubmit(),
                ),
              ),
            ],
          ),
          if (_sendsOpenly(form, editing)) ...[
            sourceGap,
            SourceNote(
              Icons.warning_amber,
              AppLocalizations.of(context).shareUnencrypted,
              color: Theme.of(context).colorScheme.error,
            ),
          ],
        ],
        sourceGap,
        _Outcome(state, samba: samba),
      ],
    );
  }
}

/// Whether a password goes over a connection that is not encrypted. An edit
/// may send the saved one, which the field does not show.
bool _sendsOpenly(ShareForm form, bool editing) =>
    !form.https && !form.guest && (form.password.isNotEmpty || editing);

class _SignInStep extends StatelessWidget {
  const _SignInStep({
    required this.samba,
    required this.state,
    required this.editing,
    required this.savedPassword,
    required this.passwordChanged,
    required this.user,
    required this.domain,
    required this.password,
    required this.showPassword,
    required this.onShowPassword,
    required this.onChanged,
    required this.onSubmit,
  });

  final bool samba;
  final ShareSetupState state;
  final bool editing;

  /// Whether an empty password stands for the saved one.
  final bool savedPassword;

  /// Whether there is a saved password that may not be used here.
  final bool passwordChanged;
  final TextEditingController user;
  final TextEditingController domain;
  final TextEditingController password;
  final bool showPassword;
  final VoidCallback onShowPassword;
  final void Function(ShareForm Function(ShareForm form) edit) onChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = RemoteSourcesLocalizations.of(context);
    final form = state.form;
    final busy = state.busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlatformSwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const PlatformGlyph(Icons.no_accounts_outlined),
          title: Text(l10n.shareGuest),
          value: form.guest,
          onChanged: busy
              ? null
              : (guest) => onChanged((form) => form.copyWith(guest: guest)),
        ),
        if (!form.guest) ...[
          sourceGap,
          PlatformFormBox(
            rows: [
              PlatformFormRow(
                l10n.librarySourceUser,
                PlatformTextField(
                  key: const ValueKey("share-user"),
                  controller: user,
                  autofocus: true,
                  enabled: !busy,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.next,
                  decoration: sourceDecoration(),
                  onChanged: (text) =>
                      onChanged((form) => form.copyWith(user: text)),
                ),
              ),
            ],
          ),
          sourceGap,
          PlatformFormBox(
            rows: [
              PlatformFormRow(
                localizations.remoteLoginPassword,
                PlatformTextField(
                  key: const ValueKey("share-password"),
                  controller: password,
                  enabled: !busy,
                  obscureText: !showPassword,
                  autocorrect: false,
                  enableSuggestions: false,
                  // Samba's domain comes after it.
                  textInputAction: samba
                      ? TextInputAction.next
                      : TextInputAction.done,
                  decoration: sourceDecoration(
                    helper: savedPassword
                        ? l10n.librarySourcePasswordKeep
                        : null,
                    suffix: ExcludeFocus(
                      child: PlatformIconButton(
                        icon: PlatformGlyph(
                          showPassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        tooltip: showPassword
                            ? l10n.sourcePasswordHide
                            : l10n.sourcePasswordShow,
                        onPressed: onShowPassword,
                      ),
                    ),
                  ),
                  onChanged: (text) =>
                      onChanged((form) => form.copyWith(password: text)),
                  onSubmitted: samba ? null : (_) => onSubmit(),
                ),
              ),
            ],
          ),
          if (passwordChanged &&
              form.password.isEmpty &&
              state.input == null) ...[
            sourceGap,
            SourceNote(Icons.info_outline, l10n.sharePasswordNeeded),
          ],
          if (samba) ...[
            sourceGap,
            PlatformFormBox(
              rows: [
                PlatformFormRow(
                  l10n.shareDomain,
                  PlatformTextField(
                    key: const ValueKey("share-domain"),
                    controller: domain,
                    enabled: !busy,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    decoration: sourceDecoration(),
                    onChanged: (text) =>
                        onChanged((form) => form.copyWith(domain: text)),
                    onSubmitted: (_) => onSubmit(),
                  ),
                ),
              ],
            ),
          ],
          if (!samba && _sendsOpenly(form, editing)) ...[
            sourceGap,
            SourceNote(
              Icons.warning_amber,
              AppLocalizations.of(context).shareUnencrypted,
              color: Theme.of(context).colorScheme.error,
            ),
          ],
        ],
        if (samba) ...[
          sourceGap,
          PlatformFormBox(
            rows: [
              PlatformFormRow(
                l10n.shareSmbVersion,
                PlatformDropdownFormField<bool>(
                  initialValue: form.smb1Only,
                  isExpanded: true,
                  decoration: sourceDecoration(
                    helper: l10n.shareSmbVersionHelp,
                  ),
                  items: [
                    PlatformDropdownMenuItem(
                      value: false,
                      child: Text(l10n.shareSmbAutomatic),
                    ),
                    PlatformDropdownMenuItem(
                      value: true,
                      child: Text(l10n.shareSmb1),
                    ),
                  ],
                  onChanged: busy
                      ? null
                      : (value) => onChanged(
                          (form) => form.copyWith(smb1Only: value ?? false),
                        ),
                ),
              ),
            ],
          ),
        ],
        sourceGap,
        _Outcome(state, samba: samba),
      ],
    );
  }
}

class _FolderStep extends StatelessWidget {
  const _FolderStep({
    required this.samba,
    required this.state,
    required this.path,
    required this.onOpen,
    required this.onSubmit,
  });

  final bool samba;
  final ShareSetupState state;
  final TextEditingController path;
  final ValueChanged<List<String>> onOpen;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    final unlisted =
        samba &&
        !state.busy &&
        state.folders == null &&
        state.failure == null &&
        state.input == null &&
        state.form.path.isEmpty;
    return ShareFolderBrowser(
      controller: path,
      hint: samba ? "Media/Music" : "Music/Albums",
      path: state.form.path,
      folders: state.folders,
      busy: state.busy,
      onOpen: onOpen,
      onSubmit: onSubmit,
      problem: unlisted
          ? SourceNote(Icons.info_outline, l10n.shareNoList)
          : state.failure == null && state.input == null
          ? null
          : _Outcome(state, samba: samba),
    );
  }
}

class _FinishStep extends StatelessWidget {
  const _FinishStep({
    required this.samba,
    required this.state,
    required this.name,
    required this.onName,
    required this.onKind,
    required this.onRetry,
    required this.onSubmit,
    required this.options,
  });

  final bool samba;
  final ShareSetupState state;
  final TextEditingController name;
  final ValueChanged<String> onName;
  final VoidCallback onKind;
  final VoidCallback onRetry;
  final VoidCallback onSubmit;

  /// The source's refreshing and episode settings.
  final Widget options;

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    final form = state.form;
    final kind = form.kind;
    final searched =
        !state.busy && state.failure == null && state.input == null;
    // The host and the path hold no login: a pasted one is left out of them.
    final server = form.port.isEmpty ? form.host : "${form.host}:${form.port}";
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SourceNote(
          Icons.dns_outlined,
          form.path.isEmpty
              ? server
              : l10n.shareTarget(server, form.path.join("/")),
        ),
        sourceGap,
        PlatformFormBox(
          rows: [
            PlatformFormRow(
              l10n.librarySourceNameOptional,
              PlatformTextField(
                key: const ValueKey("share-name"),
                controller: name,
                enabled: !state.busy,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                decoration: sourceDecoration(),
                onChanged: onName,
                onSubmitted: (_) => onSubmit(),
              ),
            ),
          ],
        ),
        sourceGap,
        SourcePanel(
          key: const ValueKey("folder-kind"),
          onTap: state.busy ? null : onKind,
          child: PlatformListTile(
            leading: PlatformGlyph(folderKindIcon(kind)),
            title: Text(l10n.libraryFolderKind),
            subtitle: Text(folderKindName(l10n, kind)),
            trailing: const PlatformGlyph(Icons.edit_outlined, size: 20),
          ),
        ),
        sourceGap,
        if (searched)
          switch (state.playable) {
            true => SourceNote(Icons.check_circle_outline, l10n.shareFound),
            false => SourceNote(Icons.warning_amber, l10n.shareNothing),
            null => SourceNote(Icons.help_outline, l10n.shareUnchecked),
          },
        _Outcome(state, samba: samba),
        if (!state.busy && state.playable == null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PlatformTextButton.icon(
              onPressed: onRetry,
              icon: const PlatformGlyph(Icons.refresh, size: 18),
              label: Text(l10n.shareRetry),
            ),
          ),
        sourceGap,
        options,
      ],
    );
  }
}

/// Remove, cancel, back and the step's own button, under its fields.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.state,
    required this.editing,
    required this.onRemove,
    required this.onCancel,
    required this.onBack,
    required this.onNext,
    required this.onSave,
  });

  final ShareSetupState state;
  final RemoteSourceConfig? editing;
  final ValueChanged<RemoteSourceConfig> onRemove;
  final VoidCallback onCancel;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final VoidCallback onSave;

  /// Narrow enough for all four buttons to share a line on a phone.
  static const _buttonPadding = EdgeInsets.symmetric(horizontal: 12);

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = RemoteSourcesLocalizations.of(context);
    final busy = state.busy;
    final last = state.step == SetupStep.finish;
    final doing = state.saving
        ? l10n.librarySourceChecking
        : switch (state.step) {
            SetupStep.server => l10n.shareReaching(state.form.host),
            SetupStep.signIn => l10n.shareSigningIn,
            SetupStep.folder => l10n.shareReading,
            SetupStep.finish => l10n.shareSearching,
          };
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 16),
      child: Row(
        children: [
          if (editing case final editing?)
            PlatformTextButton(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
                padding: _buttonPadding,
              ),
              onPressed: busy ? null : () => onRemove(editing),
              child: Text(localizations.libraryRemoveSource),
            ),
          // Where they don't fit on one line, they stack.
          Expanded(
            child: OverflowBar(
              alignment: MainAxisAlignment.end,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: 8,
              overflowSpacing: 4,
              children: [
                PlatformTextButton(
                  style: TextButton.styleFrom(padding: _buttonPadding),
                  onPressed: state.saving ? null : onCancel,
                  child: Text(localizations.cancel),
                ),
                if (state.step != SetupStep.server)
                  PlatformTextButton(
                    style: TextButton.styleFrom(padding: _buttonPadding),
                    onPressed: busy ? null : onBack,
                    child: Text(l10n.libraryBack),
                  ),
                PlatformFilledButton.icon(
                  key: const ValueKey("share-next"),
                  style: FilledButton.styleFrom(padding: _buttonPadding),
                  onPressed: busy
                      ? null
                      : last
                      ? onSave
                      : onNext,
                  icon: busy ? const SourceSpinner() : null,
                  label: Text(
                    busy
                        ? doing
                        : state.step == SetupStep.folder
                        ? l10n.shareUseFolder
                        : !last
                        ? l10n.shareNext
                        : editing != null
                        ? l10n.librarySourceSave
                        : l10n.shareAdd,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
