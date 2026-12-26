import "dart:async";
import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_plex/amped_plex.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_soundcloud/amped_soundcloud.dart";
import "package:flutter/services.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../api/remote_sources_api.dart";
import "../bloc/remote_source_form_bloc.dart";
import "../generated/remote_sources_localizations.dart";
import "../widgets/podcast_cover.dart";
import "../widgets/podcast_subscription_target.dart";
import "../widgets/preferences_subpage_header.dart";
import "../widgets/source_cover.dart";
import "../widgets/source_panel.dart";

/// The form that adds a remote source, or edits one. The server is contacted
/// before it is saved.
class SourceForm extends StatefulWidget {
  const SourceForm({
    required this.sources,
    required this.onDone,
    this.onBack,
    this.type = RemoteSourceType.navidrome,
    this.editing,
    this.showBack = true,
    @visibleForTesting this.api,
    super.key,
  }) : assert(
         type != RemoteSourceType.smb && type != RemoteSourceType.webdav,
         "A share is added and edited in ShareSetupPage",
       );

  final LibrarySourceManager sources;

  /// What the form saves and searches with; the one for [sources] when null.
  final RemoteSourcesApi? api;

  /// Whether the header draws a back arrow: not where the page has a back
  /// button of its own.
  final bool showBack;

  /// The source being edited; null adds a new one.
  final RemoteSourceConfig? editing;

  /// What kind of source the form is for.
  final RemoteSourceType type;

  /// Called when the form is saved or cancelled.
  final VoidCallback onDone;

  /// Where the back arrow goes; [onDone] when null.
  final VoidCallback? onBack;

  @override
  State<SourceForm> createState() => _SourceFormState();
}

class _SourceFormState extends State<SourceForm> {
  /// The window's width on a desktop, a readable column on a phone or tablet
  /// (which has no back arrow of its own here).

  late final TextEditingController _name = TextEditingController(
    text: widget.editing?.name ?? "",
  );
  late final TextEditingController _server = TextEditingController(
    text: widget.editing?.server ?? "",
  );
  late final TextEditingController _user = TextEditingController(
    text: widget.editing?.user ?? "",
  );
  final TextEditingController _password = TextEditingController();

  /// Whether the password is shown as typed.
  bool _showPassword = false;
  bool _browserSignIn = false;

  /// The source's refreshing and completion settings, as set so far.
  late SourceSettings _settings =
      widget.editing?.settings ??
      widget.sources.newSettings(
        podcast:
            widget.type == RemoteSourceType.podcast ||
            widget.type == RemoteSourceType.audiobookshelf,
      );

  @override
  void initState() {
    super.initState();
    // A saved Plex source asks its account for its Home users at once, so the
    // picker is there only when there is someone to change to.
    if (widget.editing case final editing? when _plex) {
      _plexQuiet = true;
      _bloc.add(RemoteSourceFormPlexUsersRequested(editing.id, silent: true));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _server.dispose();
    _user.dispose();
    _password.dispose();
    _term.dispose();
    _plexPin.dispose();
    unawaited(_bloc.close());
    super.dispose();
  }

  bool get _soundCloud => widget.type == RemoteSourceType.soundcloud;
  bool get _plex => widget.type == RemoteSourceType.plex;
  bool get _jellyfin => widget.type == RemoteSourceType.jellyfin;
  bool get _podcast => widget.type == RemoteSourceType.podcast;
  bool get _audiobookshelf => widget.type == RemoteSourceType.audiobookshelf;

  /// Sources that sign in with a token alone, or not at all.
  bool get _tokenOnly => _plex || _audiobookshelf || _podcast;

  final TextEditingController _term = TextEditingController();

  /// What the last search found; null when there is none to show.

  late final RemoteSourcesApi _api =
      widget.api ?? RemoteSourcesApi(widget.sources);

  late final RemoteSourceFormBloc _bloc = RemoteSourceFormBloc(_api);

  bool get _busy => _bloc.state.saving;

  /// Whether a podcast's destination is being asked: a second Save then would
  /// ask again.
  bool _asking = false;
  bool get _searching => _bloc.state.searching;
  bool get _signingIn => _bloc.state.signingIn;
  List<PodcastSearchResult>? get _results => _bloc.state.results;

  void _search() => _bloc.add(RemoteSourceFormPodcastsSearched(_term.text));

  bool _plexSignedIn = false;

  /// The users of the signed-in Plex Home, and the one to present as.
  List<PlexUser> _plexUsers = const [];
  PlexUser? _plexUser;

  /// Whether the next Home users found were looked up on opening, with the
  /// token saved, and so are not a sign-in.
  bool _plexQuiet = false;

  /// The token the Home users were found with, when [_password] is empty.
  String? _plexToken;
  final TextEditingController _plexPin = TextEditingController();

  /// Opens plex.tv in the browser and waits for the user to approve; the
  /// token fills the form, and so does the server when none was typed.
  void _signInWithPlex() =>
      _bloc.add(const RemoteSourceFormPlexSignInRequested());

  /// Fills the form with what signing in to Plex found.
  void _applyPlexSignIn(PlexSignInResult result) {
    if (_plexQuiet) {
      _plexQuiet = false;
      _plexToken = result.token;
      _plexUsers = result.users;
      return;
    }
    _password.text = result.token;
    _plexSignedIn = true;
    _plexUsers = result.users;
    _plexUser = null;
    _plexPin.clear();
    if (_server.text.trim().isEmpty && result.server != null) {
      _server.text = result.server!;
    }
  }

  /// Whether the fields that are needed are filled in.
  bool get _complete =>
      (_browserSignIn || _server.text.trim().isNotEmpty) &&
      (_tokenOnly || _user.text.trim().isNotEmpty) &&
      (widget.editing != null || _podcast || _password.text.isNotEmpty);

  Future<void> _save() async {
    final editing = widget.editing;
    if (_busy || _asking || !_complete) return;
    final user = _plexUser;
    String? account;
    if (_plex && user != null) {
      account = user.name;
      final before = _bloc.state.switches;
      _bloc.add(
        RemoteSourceFormPlexUserSwitched(
          _password.text.isEmpty ? _plexToken ?? "" : _password.text,
          user,
          _plexPin.text,
        ),
      );
      final after = await _bloc.stream.firstWhere(
        (state) => state.switches > before || state.error != null,
      );
      if (!mounted || after.switches == before) return;
      setState(() {
        _password.text = after.plexToken!;
        _plexUsers = const [];
        _plexUser = null;
      });
    }
    final name = _name.text;
    final settings = _settings;
    final SourceSave? request = editing != null
        ? EditSource(
            id: editing.id,
            name: name.trim().isEmpty ? editing.name : name,
            server: _server.text,
            user: _podcast
                ? LibrarySourceManager.podcastUser
                : _tokenOnly
                ? LibrarySourceManager.plexUser
                : _user.text,
            account: account,
            password: _password.text.isEmpty ? null : _password.text,
            settings: settings,
            browserSignIn: _soundCloud && _browserSignIn,
          )
        : _podcast
        ? await _podcastRequest(name, settings)
        : _audiobookshelf
        ? AddAudiobookshelf(
            name: name,
            server: _server.text,
            token: _password.text,
            settings: settings,
          )
        : _plex
        ? AddPlex(
            name: name,
            server: _server.text,
            token: _password.text,
            account: account,
            settings: settings,
          )
        : _jellyfin
        ? AddJellyfin(
            name: name,
            server: _server.text,
            user: _user.text,
            password: _password.text,
            settings: settings,
          )
        : _soundCloud
        ? AddSoundCloud(
            name: name,
            profile: _server.text,
            clientId: _user.text,
            clientSecret: _password.text,
            browserSignIn: _browserSignIn,
            settings: settings,
          )
        : AddNavidrome(
            name: name,
            server: _server.text,
            user: _user.text,
            password: _password.text,
            settings: settings,
          );
    if (request == null) return;
    _bloc.add(RemoteSourceFormSaved(request));
  }

  /// What adding a podcast becomes (see [podcastSubscriptionRequest]).
  Future<SourceSave?> _podcastRequest(
    String name,
    SourceSettings settings,
  ) async {
    _asking = true;
    try {
      return await podcastSubscriptionRequest(
        context,
        _api,
        name: name,
        feed: _server.text,
        settings: settings,
        onError: (error) => showSourceError(context, error),
      );
    } finally {
      _asking = false;
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocListener<RemoteSourceFormBloc, RemoteSourceFormState>(
    bloc: _bloc,
    listenWhen: (previous, current) =>
        previous.plexSignIns != current.plexSignIns ||
        previous.saved != current.saved ||
        previous.error != current.error,
    listener: (context, state) {
      if (state.saved) {
        ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
        widget.onDone();
      } else if (state.error case final error?) {
        showSourceError(context, error);
      } else if (state.plexSignIn case final result?) {
        setState(() => _applyPlexSignIn(result));
      }
    },
    child: BlocBuilder<RemoteSourceFormBloc, RemoteSourceFormState>(
      bloc: _bloc,
      builder: (context, _) {
        final localizations = AppLocalizations.of(context);
        final l10n = RemoteSourcesLocalizations.of(context);
        final editing = widget.editing;
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () {
              if (!_busy) widget.onDone();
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
                  leading: SourceCover(
                    type: widget.type,
                    cover: editing == null
                        ? null
                        : () => widget.sources.sourceCover(editing.id),
                  ),
                  showBack: widget.showBack,
                  onBack: _busy ? null : widget.onBack ?? widget.onDone,
                ),
              ),
              Flexible(
                child: FadedEdges(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: ContentWidth(
                      maxWidth: sourceFormWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_soundCloud) const _SoundCloudIntro(),
                          if (_plex)
                            _PlexSignIn(
                              signingIn: _signingIn,
                              busy: _busy,
                              signedIn: _plexSignedIn,
                              users: _plexUsers,
                              user: _plexUser,
                              pin: _plexPin,
                              onSignIn: _signInWithPlex,
                              onUser: (user) => setState(() {
                                _plexUser = user;
                                _plexPin.clear();
                              }),
                            ),
                          if (_podcast && editing == null)
                            _PodcastSearch(
                              term: _term,
                              searching: _searching,
                              results: _results,
                              onSearch: _search,
                              onPick: (result) => setState(() {
                                _server.text = result.feed;
                                _name.text = result.name;
                                _bloc.add(
                                  const RemoteSourceFormPodcastResultsCleared(),
                                );
                              }),
                            ),
                          _SourceFields(
                            type: widget.type,
                            editing: editing != null,
                            name: _name,
                            server: _server,
                            user: _user,
                            password: _password,
                            busy: _busy,
                            browserSignIn: _browserSignIn,
                            showPassword: _showPassword,
                            onBrowserSignIn: (value) =>
                                setState(() => _browserSignIn = value),
                            onShowPassword: () => setState(
                              () => _showPassword = !_showPassword,
                            ),
                            onSubmit: () => unawaited(_save()),
                          ),
                          sourceGap,
                          SourceOptions(
                            settings: _settings,
                            podcast: _podcast,
                            episodes: _podcast || _audiobookshelf,
                            sources: widget.sources,
                            editingId: editing?.id,
                            onChanged: (settings) =>
                                setState(() => _settings = settings),
                          ),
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
                  child: _SourceFooter(
                    editing: editing,
                    busy: _busy,
                    type: widget.type,
                    browserSignIn: _browserSignIn,
                    listenable: Listenable.merge([
                      _server,
                      _user,
                      _password,
                    ]),
                    complete: () => _complete,
                    onDone: widget.onDone,
                    onRemove: _remove,
                    onSave: () => unawaited(_save()),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  /// Asks before removing [editing], and removes it once confirmed.
  Future<void> _remove(RemoteSourceConfig editing) async {
    final confirmed = await confirmSourceRemoval(
      context,
      widget.sources,
      editing,
    );
    if (confirmed && mounted) _bloc.add(RemoteSourceFormRemoved(editing.id));
  }
}

/// Asks in a dialog whether [source] is to be removed.
Future<bool> confirmSourceRemoval(
  BuildContext context,
  LibrarySourceManager sources,
  RemoteSourceConfig source,
) async {
  final localizations = AppLocalizations.of(context);
  final text = removeConfirmation(localizations, sources, source);
  final confirmed = await showPlatformDialog<bool>(
    context: context,
    builder: (context) => PlatformDialog(
      content: Text(text),
      actions: [
        PlatformDialogButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(localizations.cancel),
        ),
        PlatformDialogButton(
          primary: true,
          key: const Key("source-remove-confirm"),
          destructive: true,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(localizations.libraryRemoveSource),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Tells why saving failed in a message at the bottom, which is swiped or
/// closed away, and which stays until then.
void showSourceError(BuildContext context, SourceFailure error) {
  final theme = Theme.of(context);
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          error.describe(AppLocalizations.of(context)),
          style: TextStyle(color: theme.colorScheme.onErrorContainer),
        ),
        backgroundColor: theme.colorScheme.errorContainer,
        closeIconColor: theme.colorScheme.onErrorContainer,
        showCloseIcon: true,
        persist: true,
        behavior: SnackBarBehavior.floating,
      ),
    );
}

/// The look of the text fields of a source's form. A row names each one.
InputDecoration sourceDecoration({
  String? hint,
  String? helper,
  Widget? suffix,
}) => InputDecoration(
  hintText: hint,
  helperText: helper,
  helperMaxLines: 3,
  suffixIcon: suffix,
  border: const OutlineInputBorder(),
  isDense: true,
);

/// How wide a source's form gets.
const sourceFormWidth = 560.0;

/// The space between the fields of a source's form.
const sourceGap = SizedBox(height: 12);

/// What is downloaded for the podcast [id], with a way to delete it.
class _DownloadedEpisodes extends StatelessWidget {
  const _DownloadedEpisodes(this.sources, this.id);

  final LibrarySourceManager sources;
  final String id;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = RemoteSourcesLocalizations.of(context);
    final service = sources.downloads;
    if (service == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final used = sources.downloadsOf(id);
        if (used.count == 0) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.sourceDownloadsUsage(
                  used.count,
                  formatBytes(used.bytes),
                ),
              ),
              const SizedBox(height: 8),
              PlatformOutlinedButton.icon(
                icon: const PlatformGlyph(Icons.delete_outline),
                label: Text(l10n.sourceDeleteDownloads),
                onPressed: () async {
                  final confirmed = await showPlatformDialog<bool>(
                    context: context,
                    builder: (context) => PlatformDialog(
                      content: Text(
                        l10n.sourceDeleteDownloadsConfirm(
                          used.count,
                          formatBytes(used.bytes),
                        ),
                      ),
                      actions: [
                        PlatformDialogButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: Text(localizations.cancel),
                        ),
                        PlatformDialogButton(
                          primary: true,
                          onPressed: () => Navigator.of(context).pop(true),
                          child: Text(l10n.sourceDeleteDownloads),
                        ),
                      ],
                    ),
                  );
                  if (confirmed ?? false) {
                    await sources.removeSourceDownloads(id);
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A line of explanation with a small icon in front.
class SourceNote extends StatelessWidget {
  const SourceNote(this.icon, this.text, {this.color, super.key});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PlatformGlyph(
          icon,
          size: 16,
          color: color ?? theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
      ],
    );
  }
}

class _SoundCloudIntro extends StatelessWidget {
  const _SoundCloudIntro();

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The steps are long, so they open on demand.
        SourcePanel(
          child: PlatformExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            leading: PlatformGlyph(
              Icons.info_outline,
              color: theme.colorScheme.primary,
            ),
            title: Text(
              l10n.librarySoundCloudProOnly,
              style: theme.textTheme.titleSmall,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(
                l10n.librarySoundCloudInstructions,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        sourceGap,
      ],
    );
  }
}

const _plexYellow = Color(0xFFE5A00D);

/// The Plex sign-in button, and the Home user to present as.
class _PlexSignIn extends StatelessWidget {
  const _PlexSignIn({
    required this.signingIn,
    required this.busy,
    required this.signedIn,
    required this.users,
    required this.user,
    required this.pin,
    required this.onSignIn,
    required this.onUser,
  });

  final bool signingIn;
  final bool busy;
  final bool signedIn;
  final List<PlexUser> users;
  final PlexUser? user;
  final TextEditingController pin;
  final VoidCallback onSignIn;
  final ValueChanged<PlexUser?> onUser;

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: PlatformOutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: _plexYellow,
              backgroundColor: const Color(0xFF1F2326),
              side: const BorderSide(color: _plexYellow, width: 2),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
              textStyle: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: signingIn || busy ? null : onSignIn,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (signingIn)
                  const SourceSpinner()
                else
                  const SourceTypeLogo(
                    RemoteSourceType.plex,
                    width: 44,
                    textColor: Colors.white,
                    iconColor: Colors.white,
                  ),
                const SizedBox(width: 12),
                Text(
                  signingIn
                      ? l10n.librarySourcePlexWaiting
                      : l10n.librarySourcePlexSignIn,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        signedIn
            ? SourceNote(
                Icons.check_circle,
                l10n.libraryPlexSignedIn,
                color: theme.colorScheme.primary,
              )
            : SourceNote(
                Icons.vpn_key_outlined,
                l10n.libraryPlexOrToken,
              ),
        sourceGap,
        if (users.length > 1) ...[
          PlatformFormBox(
            rows: [
              PlatformFormRow(
                l10n.librarySourcePlexUser,
                PlatformDropdownFormField<PlexUser>(
                  initialValue: user,
                  isExpanded: true,
                  decoration: sourceDecoration(),
                  items: [
                    for (final each in users)
                      DropdownMenuItem(value: each, child: Text(each.name)),
                  ],
                  onChanged: busy ? null : onUser,
                ),
              ),
              if (user?.protected ?? false)
                PlatformFormRow(
                  l10n.librarySourcePlexPin,
                  PlatformTextField(
                    controller: pin,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    decoration: sourceDecoration(),
                  ),
                ),
            ],
          ),
          sourceGap,
        ],
      ],
    );
  }
}

/// The search for a podcast, and what it found.
class _PodcastSearch extends StatelessWidget {
  const _PodcastSearch({
    required this.term,
    required this.searching,
    required this.results,
    required this.onSearch,
    required this.onPick,
  });

  final TextEditingController term;
  final bool searching;
  final List<PodcastSearchResult>? results;
  final VoidCallback onSearch;
  final ValueChanged<PodcastSearchResult> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    final results = this.results;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlatformFormBox(
          rows: [
            PlatformFormRow(
              l10n.librarySourcePodcastSearch,
              PlatformTextField(
                controller: term,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: sourceDecoration(
                  hint: l10n.libraryPodcastSearchHint,
                  suffix: searching
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SourceSpinner(),
                        )
                      : PlatformIconButton(
                          icon: const PlatformGlyph(Icons.search),
                          tooltip: l10n.librarySourcePodcastSearch,
                          onPressed: onSearch,
                        ),
                ),
                onSubmitted: (_) {
                  if (!searching) onSearch();
                },
              ),
            ),
          ],
        ),
        if (results != null) ...[
          const SizedBox(height: 8),
          if (results.isEmpty)
            SourceNote(Icons.search_off, l10n.libraryPodcastNoResults)
          else
            SourcePanel(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: results.length,
                  separatorBuilder: (context, index) =>
                      const PlatformDivider(height: 1, indent: 64),
                  itemBuilder: (context, index) {
                    final result = results[index];
                    return PlatformListTile(
                      leading: PodcastCover(result.image),
                      title: Text(
                        result.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const PlatformGlyph(Icons.add_circle_outline),
                      onTap: () => onPick(result),
                    );
                  },
                ),
              ),
            ),
        ],
        sourceGap,
        SourceNote(Icons.rss_feed, l10n.libraryPodcastOrFeed),
        sourceGap,
      ],
    );
  }
}

/// Where the source is and how to sign in to it, then what to call it.
class _SourceFields extends StatelessWidget {
  const _SourceFields({
    required this.type,
    required this.editing,
    required this.name,
    required this.server,
    required this.user,
    required this.password,
    required this.busy,
    required this.browserSignIn,
    required this.showPassword,
    required this.onBrowserSignIn,
    required this.onShowPassword,
    required this.onSubmit,
  });

  final RemoteSourceType type;
  final bool editing;
  final TextEditingController name;
  final TextEditingController server;
  final TextEditingController user;
  final TextEditingController password;
  final bool busy;
  final bool browserSignIn;
  final bool showPassword;
  final ValueChanged<bool> onBrowserSignIn;
  final VoidCallback onShowPassword;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = RemoteSourcesLocalizations.of(context);
    final theme = Theme.of(context);
    final soundCloud = type == RemoteSourceType.soundcloud;
    final plex = type == RemoteSourceType.plex;
    final jellyfin = type == RemoteSourceType.jellyfin;
    final podcast = type == RemoteSourceType.podcast;
    final audiobookshelf = type == RemoteSourceType.audiobookshelf;
    final tokenOnly = plex || audiobookshelf || podcast;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (soundCloud) ...[
          PlatformSwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const PlatformGlyph(Icons.open_in_browser),
            value: browserSignIn,
            title: Text(l10n.librarySoundCloudBrowserSignIn),
            onChanged: busy ? null : onBrowserSignIn,
          ),
          if (browserSignIn)
            SourcePanel(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        l10n.librarySoundCloudRedirectHint(
                          SoundCloudClient.redirectUriText(),
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    PlatformIconButton(
                      icon: const PlatformGlyph(Icons.copy, size: 18),
                      tooltip: l10n.sourceCopy,
                      onPressed: () {
                        unawaited(
                          Clipboard.setData(
                            ClipboardData(
                              text: SoundCloudClient.redirectUriText(),
                            ),
                          ),
                        );
                        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                          platformSnackBar(l10n.sourceCopied),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          sourceGap,
        ],
        PlatformFormBox(
          rows: [
            if (!browserSignIn)
              PlatformFormRow(
                soundCloud
                    ? l10n.librarySoundCloudProfile
                    : podcast
                    ? l10n.librarySourceFeedUrl
                    : l10n.librarySourceServer,
                PlatformTextField(
                  controller: server,
                  // Plex starts with its sign-in button, a new podcast with
                  // the search.
                  autofocus: !plex && !(podcast && !editing),
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.none,
                  keyboardType: TextInputType.url,
                  decoration: sourceDecoration(
                    hint: soundCloud
                        ? "https://soundcloud.com/artist"
                        : podcast
                        ? "https://example.com/feed.xml"
                        : plex
                        ? "http://192.168.1.10:32400"
                        : jellyfin
                        ? "http://192.168.1.10:8096"
                        : "https://music.example.com",
                  ),
                  textInputAction: TextInputAction.next,
                ),
              ),
            if (!tokenOnly)
              PlatformFormRow(
                soundCloud
                    ? l10n.librarySoundCloudClientId
                    : l10n.librarySourceUser,
                PlatformTextField(
                  controller: user,
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.none,
                  decoration: sourceDecoration(),
                  textInputAction: TextInputAction.next,
                ),
              ),
            if (!podcast)
              PlatformFormRow(
                soundCloud
                    ? l10n.librarySoundCloudClientSecret
                    : audiobookshelf
                    ? l10n.librarySourceApiToken
                    : plex
                    ? l10n.librarySourceToken
                    : localizations.remoteLoginPassword,
                PlatformTextField(
                  controller: password,
                  obscureText: !showPassword,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: sourceDecoration(
                    helper: !editing
                        ? null
                        : soundCloud
                        ? l10n.librarySoundCloudSecretKeep
                        : l10n.librarySourcePasswordKeep,
                    // Tab goes from the password to the next field, not to
                    // this.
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
                  textInputAction: TextInputAction.next,
                ),
              ),
            PlatformFormRow(
              l10n.librarySourceNameOptional,
              PlatformTextField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                decoration: sourceDecoration(),
                onSubmitted: (_) => onSubmit(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The settings that are not about signing in, each in a box of its own: how
/// the source is refreshed (closed until asked for) and, for a source of
/// episodes, when an episode counts as played.
class SourceOptions extends StatelessWidget {
  const SourceOptions({
    required this.settings,
    required this.sources,
    required this.editingId,
    required this.onChanged,
    this.podcast = false,
    this.episodes = false,
    super.key,
  });

  /// Whether it is a podcast of a feed, whose episodes can be downloaded.
  final bool podcast;

  /// Whether the source has episodes.
  final bool episodes;
  final SourceSettings settings;
  final LibrarySourceManager sources;
  final String? editingId;
  final ValueChanged<SourceSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RefreshPanel(
          settings: settings,
          episodes: episodes,
          rss: podcast,
          onChanged: onChanged,
        ),
        if (episodes) ...[
          sourceGap,
          _SettingsPanel(
            icon: Icons.play_circle_outline,
            title: l10n.sourcePlaybackSettingsTitle,
            part: SourceSettingsPart.playback,
            settings: settings,
            episodes: episodes,
            rss: podcast,
            onChanged: onChanged,
          ),
        ],
        if (podcast) ...[
          sourceGap,
          _SettingsPanel(
            icon: Icons.download_for_offline_outlined,
            title: l10n.sourceDownloadSettingsTitle,
            part: SourceSettingsPart.downloads,
            settings: settings,
            episodes: episodes,
            rss: podcast,
            onChanged: onChanged,
            footer: editingId == null
                ? null
                : _DownloadedEpisodes(sources, editingId!),
          ),
        ],
        if (episodes) ...[
          sourceGap,
          _SettingsPanel(
            icon: Icons.notifications_outlined,
            title: l10n.sourceNotificationSettingsTitle,
            part: SourceSettingsPart.notifications,
            settings: settings,
            episodes: episodes,
            rss: podcast,
            onChanged: onChanged,
          ),
        ],
      ],
    );
  }
}

/// How the source is refreshed, closed until asked for: it rarely needs
/// changing.
class _RefreshPanel extends StatelessWidget {
  const _RefreshPanel({
    required this.settings,
    required this.episodes,
    required this.rss,
    required this.onChanged,
  });

  final SourceSettings settings;
  final bool episodes;
  final bool rss;
  final ValueChanged<SourceSettings> onChanged;

  @override
  Widget build(BuildContext context) => PlatformCard(
    margin: EdgeInsets.zero,
    child: PlatformExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      leading: const PlatformGlyph(Icons.sync),
      title: Text(
        RemoteSourcesLocalizations.of(context).sourceRefreshSettingsTitle,
        style: Theme.of(context).textTheme.titleMedium,
      ),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SourceSettingsSection(
          settings: settings,
          part: SourceSettingsPart.refresh,
          episodes: episodes,
          rss: rss,
          onChanged: onChanged,
        ),
      ],
    ),
  );
}

/// One part of the settings, in a box with its icon and title.
class _SettingsPanel extends StatelessWidget {
  const _SettingsPanel({
    required this.icon,
    required this.title,
    required this.part,
    required this.settings,
    required this.episodes,
    required this.rss,
    required this.onChanged,
    this.footer,
  });

  final IconData icon;
  final String title;
  final SourceSettingsPart part;
  final SourceSettings settings;
  final bool episodes;
  final bool rss;
  final ValueChanged<SourceSettings> onChanged;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => PlatformCard(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PlatformGlyph(icon),
              const SizedBox(width: 16),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 8),
          SourceSettingsSection(
            settings: settings,
            part: part,
            episodes: episodes,
            rss: rss,
            onChanged: onChanged,
          ),
          if (footer case final footer?) footer,
        ],
      ),
    ),
  );
}

/// [child] with its top and bottom edges fading into the background, not cut
/// off hard under the header and above the buttons.
class FadedEdges extends StatelessWidget {
  const FadedEdges({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final background = Theme.of(context).scaffoldBackgroundColor;
    return Stack(
      children: [
        child,
        _FadeEdge(color: background, top: true),
        _FadeEdge(color: background, top: false),
      ],
    );
  }
}

class _FadeEdge extends StatelessWidget {
  const _FadeEdge({required this.color, required this.top});

  final Color color;
  final bool top;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    top: top ? 0 : null,
    bottom: top ? null : 0,
    height: 16,
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: top ? Alignment.topCenter : Alignment.bottomCenter,
            end: top ? Alignment.bottomCenter : Alignment.topCenter,
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    ),
  );
}

/// Remove, cancel and save, always in view.
class _SourceFooter extends StatelessWidget {
  const _SourceFooter({
    required this.editing,
    required this.busy,
    required this.type,
    required this.browserSignIn,
    required this.listenable,
    required this.complete,
    required this.onDone,
    required this.onRemove,
    required this.onSave,
  });

  final RemoteSourceConfig? editing;
  final bool busy;
  final RemoteSourceType type;
  final bool browserSignIn;
  final Listenable listenable;
  final ValueGetter<bool> complete;
  final VoidCallback onDone;
  final ValueChanged<RemoteSourceConfig> onRemove;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = RemoteSourcesLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (editing case final editing?)
                PlatformTextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  onPressed: busy ? null : () => onRemove(editing),
                  child: Text(localizations.libraryRemoveSource),
                ),
              // The buttons share the line's end; a Spacer beside the Flexible
              // would leave the Save button half of the room to sit in.
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PlatformTextButton(
                        onPressed: busy ? null : onDone,
                        child: Text(localizations.cancel),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: ListenableBuilder(
                          listenable: listenable,
                          builder: (context, _) => PlatformFilledButton.icon(
                            onPressed: busy || !complete() ? null : onSave,
                            icon: busy ? const SourceSpinner() : null,
                            label: Text(
                              busy
                                  ? browserSignIn
                                        ? l10n.librarySourceWaitingForBrowser
                                        : l10n.librarySourceChecking
                                  : editing != null
                                  ? l10n.librarySourceSave
                                  : type == RemoteSourceType.podcast
                                  ? l10n.librarySourceSubscribe
                                  : l10n.librarySourceConnect,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The small turning circle that stands for work being done.
class SourceSpinner extends StatelessWidget {
  const SourceSpinner({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 16,
    child: PlatformProgressRing(strokeWidth: 2),
  );
}

/// Which settings of a source a [SourceSettingsSection] shows.
enum SourceSettingsPart {
  /// When the source is looked at again.
  refresh,

  /// When an episode counts as played.
  playback,

  /// Whether new episodes are downloaded, and how many are kept.
  downloads,

  /// Whether new episodes are announced.
  notifications,
}

/// The settings of a source that are not about signing in: whether and how
/// often it is refreshed in the background and, for podcasts, when an
/// episode counts as played.
class SourceSettingsSection extends StatelessWidget {
  const SourceSettingsSection({
    required this.settings,
    required this.part,
    required this.onChanged,
    this.episodes = false,
    this.rss = false,
    super.key,
  });

  /// Whether the source has episodes, whose new ones are announced.
  final bool episodes;

  /// Whether the source is a podcast of an RSS feed (or found on iTunes).
  final bool rss;

  final SourceSettings settings;

  /// Which of the settings are shown.
  final SourceSettingsPart part;
  final ValueChanged<SourceSettings> onChanged;

  /// "5 minutes", "1 hour", "30 seconds".
  static String describe(RemoteSourcesLocalizations l10n, Duration duration) =>
      duration.inSeconds >= 3600 && duration.inSeconds % 3600 == 0
      ? l10n.durationHours(duration.inHours)
      : duration.inSeconds >= 60 && duration.inSeconds % 60 == 0
      ? l10n.durationMinutes(duration.inMinutes)
      : l10n.durationSeconds(duration.inSeconds);

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    final theme = Theme.of(context);
    final completion = settings.completion;
    if (part == SourceSettingsPart.refresh) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SettingsGroup(
            Icons.power_settings_new,
            l10n.sourceRefreshGroupStartup,
            [
              PlatformSwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: settings.refreshAtStartup,
                title: Text(l10n.sourceRefreshAtStartup),
                subtitle: Text(
                  l10n.sourceRefreshAtStartupHint +
                      (episodes ? l10n.sourceRefreshNewEpisodes : ""),
                ),
                onChanged: (value) =>
                    onChanged(settings.copyWith(refreshAtStartup: value)),
              ),
              if (settings.refreshAtStartup)
                _DurationDropdown(
                  label: l10n.sourceRefreshFirst,
                  icon: Icons.hourglass_empty,
                  offered: SourceSettings.startDelays,
                  current: settings.refreshFirst,
                  onPicked: (value) =>
                      onChanged(settings.copyWith(refreshFirst: value)),
                ),
            ],
          ),
          if (Platform.isAndroid || Platform.isIOS)
            _SettingsGroup(
              Icons.cloud_sync_outlined,
              l10n.sourceRefreshGroupBackground,
              [
                PlatformSwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.refreshInBackground,
                  title: Text(l10n.sourceRefreshInBackground),
                  subtitle: Text(
                    l10n.sourceRefreshBackgroundMobileHint,
                  ),
                  onChanged: (value) =>
                      onChanged(settings.copyWith(refreshInBackground: value)),
                ),
              ],
            ),
          _SettingsGroup(
            Icons.timer_outlined,
            l10n.sourceRefreshGroupInApp,
            [
              PlatformSwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: settings.refreshWhileRunning,
                title: Text(l10n.sourceRefreshWhileRunning),
                subtitle: Text(l10n.sourceRefreshWhileRunningHint),
                onChanged: (value) =>
                    onChanged(settings.copyWith(refreshWhileRunning: value)),
              ),
              if (settings.refreshWhileRunning)
                _DurationDropdown(
                  label: l10n.sourceRefreshEvery,
                  icon: Icons.update,
                  offered: SourceSettings.intervals,
                  current: settings.refreshEvery,
                  onPicked: (value) =>
                      onChanged(settings.copyWith(refreshEvery: value)),
                ),
            ],
          ),
        ],
      );
    }
    if (part == SourceSettingsPart.notifications) {
      return PlatformSwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: settings.notifyNewEpisodes,
        title: Text(l10n.sourceNotifyNewEpisodes),
        subtitle: Text(l10n.sourceNotifyNewEpisodesHint),
        onChanged: (value) =>
            onChanged(settings.copyWith(notifyNewEpisodes: value)),
      );
    }
    if (part == SourceSettingsPart.downloads) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlatformSwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: settings.autoDownload,
            title: Text(l10n.sourceAutoDownload),
            subtitle: Text(l10n.sourceAutoDownloadHint),
            onChanged: (value) =>
                onChanged(settings.copyWith(autoDownload: value)),
          ),
          if (settings.autoDownload)
            _SettingDropdown<int>(
              label: l10n.sourceKeepEpisodes,
              icon: Icons.auto_delete_outlined,
              value: settings.keepEpisodes,
              onPicked: (value) =>
                  onChanged(settings.copyWith(keepEpisodes: value)),
              items: [
                for (final count in _choices<int>(
                  SourceSettings.keepChoices.where((c) => c != 0).toList(),
                  settings.keepEpisodes,
                ).where((c) => c != 0))
                  DropdownMenuItem(
                    value: count,
                    child: Text(l10n.sourceKeepEpisodesCount(count)),
                  ),
                DropdownMenuItem(
                  value: SourceSettings.keepAllEpisodes,
                  child: Text(l10n.sourceKeepAllEpisodes),
                ),
              ],
            ),
          if (rss)
            PlatformSwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: settings.deleteListened,
              title: Text(l10n.sourceDeleteListened),
              subtitle: Text(l10n.sourceDeleteListenedHint),
              onChanged: (value) =>
                  onChanged(settings.copyWith(deleteListened: value)),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.sourceCompletedHint,
          style: theme.textTheme.bodySmall,
        ),
        _SettingDropdown<CompletionMode>(
          label: l10n.sourceCompletedMode,
          icon: Icons.task_alt,
          value: completion.mode,
          onPicked: (value) => onChanged(
            settings.copyWith(completion: completion.copyWith(mode: value)),
          ),
          items: [
            DropdownMenuItem(
              value: CompletionMode.percent,
              child: Text(l10n.sourceCompletedPercent),
            ),
            DropdownMenuItem(
              value: CompletionMode.remaining,
              child: Text(l10n.sourceCompletedRemaining),
            ),
          ],
        ),
        if (completion.mode == CompletionMode.percent)
          _SettingDropdown<int>(
            label: l10n.sourceCompletedPercentLabel,
            icon: Icons.percent,
            value: completion.percent,
            onPicked: (value) => onChanged(
              settings.copyWith(
                completion: completion.copyWith(percent: value),
              ),
            ),
            items: [
              for (final percent in _choices<int>(
                PodcastCompletion.percentChoices,
                completion.percent,
              ))
                DropdownMenuItem(
                  value: percent,
                  child: Text(l10n.percentValue(percent)),
                ),
            ],
          )
        else
          _DurationDropdown(
            label: l10n.sourceCompletedRemainingLabel,
            icon: Icons.timelapse,
            offered: PodcastCompletion.remainingChoices,
            current: completion.remaining,
            onPicked: (value) => onChanged(
              settings.copyWith(
                completion: completion.copyWith(remaining: value),
              ),
            ),
          ),
      ],
    );
  }
}

/// What is asked before removing [source]. A podcast has no sign-in to forget,
/// but it may have downloaded episodes that go with it.
String removeConfirmation(
  AppLocalizations localizations,
  LibrarySourceManager sources,
  RemoteSourceConfig source,
) {
  // The strings belong to the remote sources feature; the caller only
  // holds the app's localizations, so the feature's are looked up.
  final l10n = lookupRemoteSourcesLocalizations(
    Locale(localizations.localeName.split("_").first),
  );
  if (source.type != RemoteSourceType.podcast) {
    return l10n.libraryRemoveConfirm(source.name);
  }
  final used = sources.downloadsOf(source.id);
  if (used.count == 0) {
    return l10n.libraryRemovePodcastConfirm(source.name);
  }
  return l10n.libraryRemovePodcastDownloadsConfirm(
    source.name,
    used.count,
    formatBytes(used.bytes),
  );
}

/// Outlined like the text fields above it.
class _SettingDropdown<T> extends StatelessWidget {
  const _SettingDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onPicked,
    this.icon,
  });

  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T> onPicked;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 4),
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: icon == null ? null : PlatformGlyph(icon),
        border: const OutlineInputBorder(),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      child: DropdownButtonHideUnderline(
        child: PlatformDropdownButton<T>(
          value: value,
          isExpanded: true,
          isDense: true,
          onChanged: (value) {
            if (value != null) onPicked(value);
          },
          items: items,
        ),
      ),
    ),
  );
}

/// A choice of durations; a value saved by hand stays among them.
class _DurationDropdown extends StatelessWidget {
  const _DurationDropdown({
    required this.label,
    required this.offered,
    required this.current,
    required this.onPicked,
    this.icon,
  });

  final String label;
  final List<Duration> offered;
  final Duration current;
  final ValueChanged<Duration> onPicked;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    return _SettingDropdown<Duration>(
      label: label,
      value: current,
      icon: icon,
      onPicked: onPicked,
      items: [
        for (final duration in _choices(offered, current))
          DropdownMenuItem(
            value: duration,
            child: Text(
              SourceSettingsSection.describe(l10n, duration),
            ),
          ),
      ],
    );
  }
}

/// [current] among [offered], if it was saved by hand and is not there.
List<T> _choices<T extends Comparable<dynamic>>(List<T> offered, T current) =>
    offered.contains(current) ? offered : ([...offered, current]..sort());

/// A heading with its icon, and the settings under it.
class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup(this.icon, this.title, this.children);

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: [
              PlatformGlyph(icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
        ...children,
      ],
    );
  }
}
