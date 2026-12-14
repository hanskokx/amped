import "dart:async";
import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_plex/amped_plex.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_soundcloud/amped_soundcloud.dart";
import "package:flutter/foundation.dart" show visibleForTesting;
import "package:flutter/services.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../api/remote_sources_api.dart";
import "../bloc/remote_source_form_bloc.dart";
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
  });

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
  double get _width => widget.showBack ? double.infinity : maxContentWidth;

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
      SourceSettings.usualFor(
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

  late final RemoteSourceFormBloc _bloc = RemoteSourceFormBloc(
    widget.api ?? RemoteSourcesApi(widget.sources),
  );

  bool get _busy => _bloc.state.saving;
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
    if (_busy || !_complete) return;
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
    _bloc.add(
      RemoteSourceFormSaved(
        editing != null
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
            ? AddPodcast(name: name, feed: _server.text, settings: settings)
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
              ),
      ),
    );
  }

  static InputDecoration _decoration(
    String label, {
    String? hint,
    String? helper,
    Widget? suffix,
    IconData? icon,
  }) => InputDecoration(
    labelText: label,
    prefixIcon: icon == null ? null : Icon(icon),
    hintText: hint,
    helperText: helper,
    suffixIcon: suffix,
    border: const OutlineInputBorder(),
    isDense: true,
  );

  static const _gap = SizedBox(height: 12);

  @override
  Widget build(BuildContext context) =>
      BlocListener<RemoteSourceFormBloc, RemoteSourceFormState>(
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
            _showError(context, error);
          } else if (state.plexSignIn case final result?) {
            setState(() => _applyPlexSignIn(result));
          }
        },
        child: BlocBuilder<RemoteSourceFormBloc, RemoteSourceFormState>(
          bloc: _bloc,
          builder: (context, _) => _buildForm(context),
        ),
      );

  Widget _buildForm(BuildContext context) {
    final localizations = AppLocalizations.of(context);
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
            maxWidth: _width,
            child: PreferencesSubpageHeader(
              title: editing == null
                  ? localizations.libraryAddSourceTitle(
                      widget.type.title(localizations),
                    )
                  : localizations.libraryEditSourceTitle(editing.name),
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
          Expanded(
            child: _faded(
              context,
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: ContentWidth(
                  maxWidth: _width,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_soundCloud) ..._soundCloudIntro(context),
                      if (_plex) ..._plexSignInSection(context),
                      if (_podcast && editing == null)
                        ..._podcastSearch(context),
                      ..._fields(context),
                      _gap,
                      _options(context),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const Divider(height: 1),
          ContentWidth(maxWidth: _width, child: _footer(context)),
        ],
      ),
    );
  }

  /// What is downloaded for the podcast [id], with a way to delete it.
  Widget _downloadedEpisodes(BuildContext context, String id) {
    final localizations = AppLocalizations.of(context);
    final service = widget.sources.downloads;
    if (service == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final used = widget.sources.downloadsOf(id);
        if (used.count == 0) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                localizations.sourceDownloadsUsage(
                  used.count,
                  formatBytes(used.bytes),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.delete_outline),
                label: Text(localizations.sourceDeleteDownloads),
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      content: Text(
                        localizations.sourceDeleteDownloadsConfirm(
                          used.count,
                          formatBytes(used.bytes),
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: Text(localizations.cancel),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          child: Text(localizations.sourceDeleteDownloads),
                        ),
                      ],
                    ),
                  );
                  if (confirmed ?? false) {
                    await widget.sources.removeSourceDownloads(id);
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  /// A line of explanation with a small icon in front.
  Widget _note(
    BuildContext context,
    IconData icon,
    String text, {
    Color? color,
  }) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 16,
          color: color ?? theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
      ],
    );
  }

  List<Widget> _soundCloudIntro(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return [
      // The steps are long, so they open on demand.
      SourcePanel(
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          leading: Icon(Icons.info_outline, color: theme.colorScheme.primary),
          title: Text(
            localizations.librarySoundCloudProOnly,
            style: theme.textTheme.titleSmall,
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              localizations.librarySoundCloudInstructions,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
      _gap,
    ];
  }

  static const _plexYellow = Color(0xFFE5A00D);

  List<Widget> _plexSignInSection(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return [
      Center(
        child: OutlinedButton(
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
          onPressed: _signingIn || _busy ? null : () => _signInWithPlex(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_signingIn)
                const _Spinner()
              else
                const SourceTypeLogo(
                  RemoteSourceType.plex,
                  width: 44,
                  textColor: Colors.white,
                  iconColor: Colors.white,
                ),
              const SizedBox(width: 12),
              Text(
                _signingIn
                    ? localizations.librarySourcePlexWaiting
                    : localizations.librarySourcePlexSignIn,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      _plexSignedIn
          ? _note(
              context,
              Icons.check_circle,
              localizations.libraryPlexSignedIn,
              color: theme.colorScheme.primary,
            )
          : _note(
              context,
              Icons.vpn_key_outlined,
              localizations.libraryPlexOrToken,
            ),
      _gap,
      if (_plexUsers.length > 1) ...[
        DropdownButtonFormField<PlexUser>(
          initialValue: _plexUser,
          decoration: _decoration(
            localizations.librarySourcePlexUser,
            icon: Icons.account_circle_outlined,
          ),
          items: [
            for (final user in _plexUsers)
              DropdownMenuItem(value: user, child: Text(user.name)),
          ],
          onChanged: _busy
              ? null
              : (user) => setState(() {
                  _plexUser = user;
                  _plexPin.clear();
                }),
        ),
        _gap,
        if (_plexUser?.protected ?? false) ...[
          TextField(
            controller: _plexPin,
            obscureText: true,
            keyboardType: TextInputType.number,
            decoration: _decoration(
              localizations.librarySourcePlexPin,
              icon: Icons.pin_outlined,
            ),
          ),
          _gap,
        ],
      ],
    ];
  }

  List<Widget> _podcastSearch(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final results = _results;
    return [
      TextField(
        controller: _term,
        autofocus: true,
        textInputAction: TextInputAction.search,
        decoration: _decoration(
          localizations.librarySourcePodcastSearch,
          icon: Icons.podcasts,
          hint: localizations.libraryPodcastSearchHint,
          suffix: _searching
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: _Spinner(),
                )
              : IconButton(
                  icon: const Icon(Icons.search),
                  tooltip: localizations.librarySourcePodcastSearch,
                  onPressed: () => _search(),
                ),
        ),
        onSubmitted: (_) {
          if (!_searching) _search();
        },
      ),
      if (results != null) ...[
        const SizedBox(height: 8),
        if (results.isEmpty)
          _note(
            context,
            Icons.search_off,
            localizations.libraryPodcastNoResults,
          )
        else
          SourcePanel(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: results.length,
                separatorBuilder: (context, index) =>
                    const Divider(height: 1, indent: 64),
                itemBuilder: (context, index) {
                  final result = results[index];
                  return ListTile(
                    leading: _cover(result.image),
                    title: Text(
                      result.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.add_circle_outline),
                    onTap: () => setState(() {
                      _server.text = result.feed;
                      _name.text = result.name;
                      _bloc.add(const RemoteSourceFormPodcastResultsCleared());
                    }),
                  );
                },
              ),
            ),
          ),
      ],
      _gap,
      _note(context, Icons.rss_feed, localizations.libraryPodcastOrFeed),
      _gap,
    ];
  }

  Widget _cover(String? url) {
    const placeholder = SizedBox.square(
      dimension: 40,
      child: Icon(Icons.podcasts),
    );
    return url == null
        ? placeholder
        : ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.network(
              url,
              width: 40,
              height: 40,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => placeholder,
            ),
          );
  }

  /// Where the source is and how to sign in to it, then what to call it.
  List<Widget> _fields(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final editing = widget.editing != null;
    return [
      if (_soundCloud) ...[
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.open_in_browser),
          value: _browserSignIn,
          title: Text(localizations.librarySoundCloudBrowserSignIn),
          onChanged: _busy
              ? null
              : (value) => setState(() => _browserSignIn = value),
        ),
        if (_browserSignIn)
          SourcePanel(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      localizations.librarySoundCloudRedirectHint(
                        SoundCloudClient.redirectUriText(),
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy, size: 18),
                    tooltip: localizations.sourceCopy,
                    onPressed: () {
                      unawaited(
                        Clipboard.setData(
                          ClipboardData(
                            text: SoundCloudClient.redirectUriText(),
                          ),
                        ),
                      );
                      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                        SnackBar(content: Text(localizations.sourceCopied)),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        _gap,
      ],
      if (!_browserSignIn) ...[
        TextField(
          controller: _server,
          // Plex starts with its sign-in button, a new podcast with the
          // search.
          autofocus: !_plex && !(_podcast && !editing),
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.none,
          keyboardType: TextInputType.url,
          decoration: _decoration(
            icon: _soundCloud
                ? Icons.link
                : _podcast
                ? Icons.rss_feed
                : Icons.dns_outlined,
            _soundCloud
                ? localizations.librarySoundCloudProfile
                : _podcast
                ? localizations.librarySourceFeedUrl
                : localizations.librarySourceServer,
            hint: _soundCloud
                ? "https://soundcloud.com/artist"
                : _podcast
                ? "https://example.com/feed.xml"
                : _plex
                ? "http://192.168.1.10:32400"
                : _jellyfin
                ? "http://192.168.1.10:8096"
                : "https://music.example.com",
          ),
          textInputAction: TextInputAction.next,
        ),
        _gap,
      ],
      if (!_tokenOnly) ...[
        TextField(
          controller: _user,
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.none,
          decoration: _decoration(
            _soundCloud
                ? localizations.librarySoundCloudClientId
                : localizations.librarySourceUser,
            icon: _soundCloud ? Icons.badge_outlined : Icons.person_outline,
          ),
          textInputAction: TextInputAction.next,
        ),
        _gap,
      ],
      if (!_podcast) ...[
        TextField(
          controller: _password,
          obscureText: !_showPassword,
          autocorrect: false,
          enableSuggestions: false,
          decoration: _decoration(
            _soundCloud
                ? localizations.librarySoundCloudClientSecret
                : _audiobookshelf
                ? localizations.librarySourceApiToken
                : _plex
                ? localizations.librarySourceToken
                : localizations.remoteLoginPassword,
            helper: !editing
                ? null
                : _soundCloud
                ? localizations.librarySoundCloudSecretKeep
                : localizations.librarySourcePasswordKeep,
            icon: _soundCloud || _audiobookshelf || _plex
                ? Icons.key_outlined
                : Icons.lock_outline,
            // Tab goes from the password to the next field, not to this.
            suffix: ExcludeFocus(
              child: IconButton(
                icon: Icon(
                  _showPassword ? Icons.visibility_off : Icons.visibility,
                ),
                tooltip: _showPassword
                    ? localizations.sourcePasswordHide
                    : localizations.sourcePasswordShow,
                onPressed: () => setState(() => _showPassword = !_showPassword),
              ),
            ),
          ),
          textInputAction: TextInputAction.next,
        ),
        _gap,
      ],
      TextField(
        controller: _name,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        decoration: _decoration(
          localizations.librarySourceNameOptional,
          icon: Icons.label_outline,
        ),
        onSubmitted: (_) => unawaited(_save()),
      ),
    ];
  }

  /// The settings that are not about signing in, each in a box of its own: how
  /// the source is refreshed (closed until asked for) and, for a source of
  /// episodes, when an episode counts as played.
  Widget _options(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final episodes = _podcast || _audiobookshelf;
    Widget section(SourceSettingsPart part) => SourceSettingsSection(
      settings: _settings,
      part: part,
      episodes: episodes,
      rss: _podcast,
      onChanged: (settings) => setState(() => _settings = settings),
    );
    // Closed until asked for: it rarely needs changing.
    Widget refresh() => SourcePanel(
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: const Icon(Icons.sync),
        title: Text(
          localizations.sourceRefreshSettingsTitle,
          style: theme.textTheme.titleMedium,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [section(SourceSettingsPart.refresh)],
      ),
    );
    Widget playback() => SourcePanel(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.play_circle_outline),
                const SizedBox(width: 16),
                Text(
                  localizations.sourcePlaybackSettingsTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 8),
            section(SourceSettingsPart.playback),
          ],
        ),
      ),
    );
    Widget notifications() => SourcePanel(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.notifications_outlined),
                const SizedBox(width: 16),
                Text(
                  localizations.sourceNotificationSettingsTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 8),
            section(SourceSettingsPart.notifications),
          ],
        ),
      ),
    );
    Widget downloads() => SourcePanel(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.download_for_offline_outlined),
                const SizedBox(width: 16),
                Text(
                  localizations.sourceDownloadSettingsTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 8),
            section(SourceSettingsPart.downloads),
            if (widget.editing case final editing?)
              _downloadedEpisodes(context, editing.id),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        refresh(),
        if (episodes) ...[_gap, playback()],
        if (_podcast) ...[_gap, downloads()],
        if (episodes) ...[_gap, notifications()],
      ],
    );
  }

  /// Cancel and save, always in view, with why saving failed.
  /// [scroll] with its top and bottom edges fading into the background, not
  /// cut off hard under the header and above the buttons.
  Widget _faded(BuildContext context, Widget scroll) {
    final background = Theme.of(context).scaffoldBackgroundColor;
    Widget edge({required bool top}) => Positioned(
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
              colors: [background, background.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
    );
    return Stack(children: [scroll, edge(top: true), edge(top: false)]);
  }

  /// Asks before removing [editing], and removes it once confirmed.
  Future<void> _remove(RemoteSourceConfig editing) async {
    final localizations = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = removeConfirmation(localizations, widget.sources, editing);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(localizations.cancel),
          ),
          FilledButton(
            key: const Key("source-remove-confirm"),
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(localizations.libraryRemoveSource),
          ),
        ],
      ),
    );
    if ((confirmed ?? false) && mounted) {
      _bloc.add(RemoteSourceFormRemoved(editing.id));
    }
  }

  /// Tells why saving failed in a message at the bottom, which is swiped or
  /// closed away, and which stays until then.
  void _showError(BuildContext context, SourceFailure error) {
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

  Widget _footer(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (widget.editing case final editing?)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  onPressed: _busy ? null : () => unawaited(_remove(editing)),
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
                      TextButton(
                        onPressed: _busy ? null : widget.onDone,
                        child: Text(localizations.cancel),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: ListenableBuilder(
                          listenable: Listenable.merge([
                            _server,
                            _user,
                            _password,
                          ]),
                          builder: (context, _) => FilledButton.icon(
                            onPressed: _busy || !_complete
                                ? null
                                : () => unawaited(_save()),
                            icon: _busy ? const _Spinner() : null,
                            label: Text(
                              _busy
                                  ? _browserSignIn
                                        ? localizations
                                              .librarySourceWaitingForBrowser
                                        : localizations.librarySourceChecking
                                  : widget.editing != null
                                  ? localizations.librarySourceSave
                                  : _podcast
                                  ? localizations.librarySourceSubscribe
                                  : localizations.librarySourceConnect,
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
class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 16,
    child: CircularProgressIndicator(strokeWidth: 2),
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
  static String describe(AppLocalizations localizations, Duration duration) =>
      duration.inSeconds >= 3600 && duration.inSeconds % 3600 == 0
      ? localizations.durationHours(duration.inHours)
      : duration.inSeconds >= 60 && duration.inSeconds % 60 == 0
      ? localizations.durationMinutes(duration.inMinutes)
      : localizations.durationSeconds(duration.inSeconds);

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // A value saved by hand stays among the choices.
    List<T> choices<T extends Comparable<dynamic>>(
      List<T> offered,
      T current,
    ) => offered.contains(current) ? offered : ([...offered, current]..sort());
    // Outlined like the text fields above them.
    Widget dropdown<T>({
      required String label,
      required T value,
      required List<DropdownMenuItem<T>> items,
      required ValueChanged<T> onPicked,
      IconData? icon,
    }) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: icon == null ? null : Icon(icon),
          border: const OutlineInputBorder(),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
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
    Widget durations({
      required String label,
      required List<Duration> offered,
      required Duration current,
      required ValueChanged<Duration> onPicked,
      IconData? icon,
    }) => dropdown<Duration>(
      label: label,
      value: current,
      icon: icon,
      onPicked: onPicked,
      items: [
        for (final duration in choices(offered, current))
          DropdownMenuItem(
            value: duration,
            child: Text(describe(localizations, duration)),
          ),
      ],
    );
    final completion = settings.completion;
    Widget group(IconData icon, String title, List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.primary),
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
    if (part == SourceSettingsPart.refresh) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          group(
            Icons.power_settings_new,
            localizations.sourceRefreshGroupStartup,
            [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: settings.refreshAtStartup,
                title: Text(localizations.sourceRefreshAtStartup),
                subtitle: Text(
                  localizations.sourceRefreshAtStartupHint +
                      (episodes ? localizations.sourceRefreshNewEpisodes : ""),
                ),
                onChanged: (value) =>
                    onChanged(settings.copyWith(refreshAtStartup: value)),
              ),
              if (settings.refreshAtStartup)
                durations(
                  label: localizations.sourceRefreshFirst,
                  icon: Icons.hourglass_empty,
                  offered: SourceSettings.startDelays,
                  current: settings.refreshFirst,
                  onPicked: (value) =>
                      onChanged(settings.copyWith(refreshFirst: value)),
                ),
            ],
          ),
          if (Platform.isAndroid || Platform.isIOS)
            group(
              Icons.cloud_sync_outlined,
              localizations.sourceRefreshGroupBackground,
              [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.refreshInBackground,
                  title: Text(localizations.sourceRefreshInBackground),
                  subtitle: Text(
                    localizations.sourceRefreshBackgroundMobileHint,
                  ),
                  onChanged: (value) =>
                      onChanged(settings.copyWith(refreshInBackground: value)),
                ),
              ],
            ),
          group(Icons.timer_outlined, localizations.sourceRefreshGroupInApp, [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: settings.refreshWhileRunning,
              title: Text(localizations.sourceRefreshWhileRunning),
              subtitle: Text(localizations.sourceRefreshWhileRunningHint),
              onChanged: (value) =>
                  onChanged(settings.copyWith(refreshWhileRunning: value)),
            ),
            if (settings.refreshWhileRunning)
              durations(
                label: localizations.sourceRefreshEvery,
                icon: Icons.update,
                offered: SourceSettings.intervals,
                current: settings.refreshEvery,
                onPicked: (value) =>
                    onChanged(settings.copyWith(refreshEvery: value)),
              ),
          ]),
        ],
      );
    }
    if (part == SourceSettingsPart.notifications) {
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: settings.notifyNewEpisodes,
        title: Text(localizations.sourceNotifyNewEpisodes),
        subtitle: Text(localizations.sourceNotifyNewEpisodesHint),
        onChanged: (value) =>
            onChanged(settings.copyWith(notifyNewEpisodes: value)),
      );
    }
    if (part == SourceSettingsPart.downloads) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: settings.autoDownload,
            title: Text(localizations.sourceAutoDownload),
            subtitle: Text(localizations.sourceAutoDownloadHint),
            onChanged: (value) =>
                onChanged(settings.copyWith(autoDownload: value)),
          ),
          if (settings.autoDownload)
            dropdown<int>(
              label: localizations.sourceKeepEpisodes,
              icon: Icons.auto_delete_outlined,
              value: settings.keepEpisodes,
              onPicked: (value) =>
                  onChanged(settings.copyWith(keepEpisodes: value)),
              items: [
                for (final count in choices<int>(
                  SourceSettings.keepChoices.where((c) => c != 0).toList(),
                  settings.keepEpisodes,
                ).where((c) => c != 0))
                  DropdownMenuItem(
                    value: count,
                    child: Text(localizations.sourceKeepEpisodesCount(count)),
                  ),
                DropdownMenuItem(
                  value: SourceSettings.keepAllEpisodes,
                  child: Text(localizations.sourceKeepAllEpisodes),
                ),
              ],
            ),
          if (rss)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: settings.deleteListened,
              title: Text(localizations.sourceDeleteListened),
              subtitle: Text(localizations.sourceDeleteListenedHint),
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
          localizations.sourceCompletedHint,
          style: theme.textTheme.bodySmall,
        ),
        dropdown<CompletionMode>(
          label: localizations.sourceCompletedMode,
          icon: Icons.task_alt,
          value: completion.mode,
          onPicked: (value) => onChanged(
            settings.copyWith(completion: completion.copyWith(mode: value)),
          ),
          items: [
            DropdownMenuItem(
              value: CompletionMode.percent,
              child: Text(localizations.sourceCompletedPercent),
            ),
            DropdownMenuItem(
              value: CompletionMode.remaining,
              child: Text(localizations.sourceCompletedRemaining),
            ),
          ],
        ),
        if (completion.mode == CompletionMode.percent)
          dropdown<int>(
            label: localizations.sourceCompletedPercentLabel,
            icon: Icons.percent,
            value: completion.percent,
            onPicked: (value) => onChanged(
              settings.copyWith(
                completion: completion.copyWith(percent: value),
              ),
            ),
            items: [
              for (final percent in choices<int>(
                PodcastCompletion.percentChoices,
                completion.percent,
              ))
                DropdownMenuItem(
                  value: percent,
                  child: Text(localizations.percentValue(percent)),
                ),
            ],
          )
        else
          durations(
            label: localizations.sourceCompletedRemainingLabel,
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
  if (source.type != RemoteSourceType.podcast) {
    return localizations.libraryRemoveConfirm(source.name);
  }
  final used = sources.downloadsOf(source.id);
  if (used.count == 0) {
    return localizations.libraryRemovePodcastConfirm(source.name);
  }
  return localizations.libraryRemovePodcastDownloadsConfirm(
    source.name,
    used.count,
    formatBytes(used.bytes),
  );
}
