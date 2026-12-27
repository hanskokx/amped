import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../api/remote_sources_api.dart";
import "../bloc/add_podcast_bloc.dart";
import "../generated/remote_sources_localizations.dart";
import "../widgets/podcast_cover.dart";
import "../widgets/podcast_subscription_target.dart";

/// The dialog that searches for podcasts and subscribes to the ones the user
/// picks. With [initial] it subscribes to that podcast at once, as when it
/// was picked from the library's own search results, and calls [onClose]
/// when that is done or called off.
class AddPodcastFlow extends StatefulWidget {
  const AddPodcastFlow({
    required this.sources,
    required this.onClose,
    this.initial,
    this.api,
    super.key,
  });

  final LibrarySourceManager sources;
  final VoidCallback onClose;
  final PodcastSearchResult? initial;

  /// What talks to the sources, for a test to replace.
  final RemoteSourcesApi? api;

  @override
  State<AddPodcastFlow> createState() => _AddPodcastFlowState();
}

class _AddPodcastFlowState extends State<AddPodcastFlow> {
  late final RemoteSourcesApi _api =
      widget.api ?? RemoteSourcesApi(widget.sources);
  late final AddPodcastBloc _bloc = AddPodcastBloc(_api);
  late final TextEditingController _term = TextEditingController(
    text: widget.initial?.name,
  );

  @override
  void initState() {
    super.initState();
    if (widget.initial case final initial?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _subscribe(initial);
      });
    }
  }

  @override
  void dispose() {
    _term.dispose();
    unawaited(_bloc.close());
    super.dispose();
  }

  void _search() => _bloc.add(AddPodcastSearched(_term.text));

  /// Asks where the podcast goes, and subscribes to it there.
  Future<void> _subscribe(PodcastSearchResult podcast) async {
    final request = await podcastSubscriptionRequest(
      context,
      _api,
      name: podcast.name,
      feed: podcast.feed,
      settings: widget.sources.newSettings(podcast: true),
      onError: (_) {},
    );
    if (!mounted) return;
    if (request == null) {
      // Nothing is left to do in a dialog opened for this one podcast.
      if (widget.initial != null) widget.onClose();
      return;
    }
    _bloc.add(AddPodcastSubscribed(podcast.feed, request));
  }

  @override
  Widget build(BuildContext context) => Localizations.override(
    context: context,
    delegates: const [RemoteSourcesLocalizations.delegate],
    child: BlocProvider.value(
      value: _bloc,
      child: BlocListener<AddPodcastBloc, AddPodcastState>(
        listenWhen: (before, after) =>
            widget.initial != null &&
            after.subscribed.length > before.subscribed.length,
        listener: (context, state) => widget.onClose(),
        child: _AddPodcastView(
          term: _term,
          onSearch: _search,
          onSubscribe: _subscribe,
          onClose: widget.onClose,
        ),
      ),
    ),
  );
}

/// The dialog's contents: the search field, what it found, and Close.
class _AddPodcastView extends StatelessWidget {
  const _AddPodcastView({
    required this.term,
    required this.onSearch,
    required this.onSubscribe,
    required this.onClose,
  });

  final TextEditingController term;
  final VoidCallback onSearch;
  final ValueChanged<PodcastSearchResult> onSubscribe;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    final text = AppLocalizations.of(context);
    final state = context.watch<AddPodcastBloc>().state;
    final results = state.results;
    final error = state.error;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PlatformTextField(
            key: const ValueKey("add-podcast-term"),
            controller: term,
            autofocus: true,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: l10n.librarySourcePodcastSearch,
              hintText: l10n.libraryPodcastSearchHint,
              prefixIcon: const PlatformGlyph(Icons.podcasts),
              border: const OutlineInputBorder(),
              suffixIcon: state.searching
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox.square(
                        dimension: 16,
                        child: PlatformProgressRing(strokeWidth: 2),
                      ),
                    )
                  : PlatformIconButton(
                      key: const ValueKey("add-podcast-search"),
                      icon: const PlatformGlyph(Icons.search),
                      tooltip: l10n.librarySourcePodcastSearch,
                      onPressed: onSearch,
                    ),
            ),
            onSubmitted: (_) => onSearch(),
          ),
          const SizedBox(height: 8),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                error.describe(text),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Expanded(
            child: results == null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // An invitation, not an error: the emblem wears
                        // the accent colour, like the search field.
                        DialogHero(
                          icon: Icons.podcasts,
                          foreground: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.addPodcastEmptyPrompt,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                : results.isEmpty
                ? Align(
                    alignment: Alignment.topLeft,
                    child: Text(l10n.libraryPodcastNoResults),
                  )
                : ListView.separated(
                    itemCount: results.length,
                    separatorBuilder: (context, index) =>
                        const PlatformDivider(height: 1, indent: 64),
                    itemBuilder: (context, index) => _ResultTile(
                      result: results[index],
                      subscribed: state.subscribed.contains(
                        results[index].feed,
                      ),
                      busy: state.subscribing == results[index].feed,
                      onSubscribe: onSubscribe,
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: PlatformTextButton(
              key: const ValueKey("add-podcast-close"),
              onPressed: onClose,
              child: Text(text.close),
            ),
          ),
        ],
      ),
    );
  }
}

/// A podcast the search found, with the button that subscribes to it.
class _ResultTile extends StatelessWidget {
  const _ResultTile({
    required this.result,
    required this.subscribed,
    required this.busy,
    required this.onSubscribe,
  });

  final PodcastSearchResult result;
  final bool subscribed;
  final bool busy;
  final ValueChanged<PodcastSearchResult> onSubscribe;

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    return PlatformListTile(
      key: ValueKey("podcast-result:${result.feed}"),
      leading: PodcastCover(result.image),
      title: Text(result.name, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: busy
          ? const SizedBox.square(
              dimension: 16,
              child: PlatformProgressRing(strokeWidth: 2),
            )
          : subscribed
          ? PlatformChip(
              avatar: const PlatformGlyph(Icons.check, size: 16),
              label: Text(l10n.addPodcastSubscribed),
            )
          : PlatformFilledButton.tonal(
              onPressed: () => onSubscribe(result),
              child: Text(l10n.addPodcastSubscribe),
            ),
    );
  }
}
