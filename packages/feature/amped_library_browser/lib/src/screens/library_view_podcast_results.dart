import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;

import "../generated/library_browser_localizations.dart";
import "library_view_controls.dart" show Tap;
import "library_view_toolbar.dart";
import "library_view_touch.dart";
import "library_view_tracks.dart";

/// The podcasts found, or what stands in for them while they are searched
/// for, when the search failed or found none. Picking one, or its info
/// button, shows what its feed says of it: beside the list where there is
/// room, else in its place.
class PodcastResultsPanel extends StatefulWidget {
  const PodcastResultsPanel({
    super.key,
    required this.colors,
    required this.searching,
    required this.failed,
    required this.found,
    required this.onSubscribe,
    required this.details,
    this.coverProvider,
  });

  final PlEditConfig colors;
  final bool searching;
  final bool failed;
  final List<PodcastSearchResult>? found;
  final void Function(PodcastSearchResult podcast) onSubscribe;
  final Future<Result<Podcast, AppError>> Function(PodcastSearchResult podcast)
  details;
  final ImageProvider Function(String url)? coverProvider;

  /// Narrower than this, the details take the list's place.
  static const double sideBySide = 560;

  @override
  State<PodcastResultsPanel> createState() => _PodcastResultsPanelState();
}

class _PodcastResultsPanelState extends State<PodcastResultsPanel> {
  PodcastSearchResult? _picked;

  /// What each feed said, so that going back to a result reads it once.
  final Map<String, Future<Result<Podcast, AppError>>> _read = {};

  void _pick(PodcastSearchResult? podcast) => setState(() {
    _picked = podcast;
    if (podcast != null) {
      _read[podcast.feed] ??= widget.details(podcast);
    }
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final colors = widget.colors;
    final style = TextStyle(color: colors.normal);
    final found = widget.found ?? const [];
    if (widget.searching || widget.failed || found.isEmpty) {
      return Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Text(
            widget.searching
                ? l10n.mlPodcastSearching
                : widget.failed
                ? l10n.mlPodcastSearchFailed
                : l10n.mlPodcastSearchNone,
            style: style,
          ),
        ),
      );
    }
    final picked = _picked;
    return Padding(
      padding: const EdgeInsets.fromLTRB(3, 0, 3, 3),
      child: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= PodcastResultsPanel.sideBySide;
          final list = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  l10n.mlPodcastSearchHeading,
                  style: style.copyWith(color: colors.normal.withAlpha(180)),
                ),
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (final podcast in found)
                      _ResultRow(
                        key: ValueKey("podcast-result:${podcast.feed}"),
                        podcast: podcast,
                        colors: colors,
                        picked: podcast == picked,
                        roomy: box.maxWidth >= 420,
                        coverProvider: widget.coverProvider,
                        onPick: () => _pick(podcast),
                        onSubscribe: () => widget.onSubscribe(podcast),
                      ),
                  ],
                ),
              ),
            ],
          );
          if (picked == null) return list;
          final about = _About(
            key: ValueKey("podcast-details:${picked.feed}"),
            podcast: picked,
            details: _read[picked.feed]!,
            colors: colors,
            coverProvider: widget.coverProvider,
          );
          if (wide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: list),
                SizedBox(
                  width: 1,
                  child: ColoredBox(color: colors.normal.withAlpha(90)),
                ),
                Expanded(flex: 2, child: about),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OutlinedIconButton(
                key: const ValueKey("podcast-back"),
                colors: colors,
                icon: Icons.arrow_back,
                label: l10n.mlPodcastBackToResults,
                onTap: () => _pick(null),
              ),
              Expanded(child: about),
            ],
          );
        },
      ),
    );
  }
}

class _Art extends StatelessWidget {
  const _Art({
    required this.podcast,
    required this.colors,
    required this.coverProvider,
    required this.size,
  });

  final PodcastSearchResult podcast;
  final PlEditConfig colors;
  final ImageProvider Function(String url)? coverProvider;
  final double size;

  @override
  Widget build(BuildContext context) {
    final url = podcast.image;
    final provider = coverProvider;
    final placeholder = ColoredBox(
      color: colors.normal.withAlpha(30),
      child: PlatformGlyph(
        Icons.podcasts,
        size: size / 2,
        color: colors.normal.withAlpha(120),
      ),
    );
    return SizedBox.square(
      dimension: size,
      child: url == null || provider == null
          ? placeholder
          : Image(
              image: provider(url),
              fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => placeholder,
            ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    super.key,
    required this.podcast,
    required this.colors,
    required this.picked,
    required this.roomy,
    required this.coverProvider,
    required this.onPick,
    required this.onSubscribe,
  });

  final PodcastSearchResult podcast;
  final PlEditConfig colors;
  final bool picked;

  /// Whether there is room for the Subscribe button's words.
  final bool roomy;
  final ImageProvider Function(String url)? coverProvider;
  final VoidCallback onPick;
  final VoidCallback onSubscribe;

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final color = picked ? colors.current : colors.normal;
    final facts = [
      ?podcast.author,
      ?podcast.genre,
      if (podcast.episodes case final count?) l10n.mlPodcastEpisodeCount(count),
    ].join(" · ");
    return Tap(
      behavior: HitTestBehavior.opaque,
      onTap: onPick,
      child: ColoredBox(
        color: picked ? colors.selectedBg : const Color(0x00000000),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              _Art(
                podcast: podcast,
                colors: colors,
                coverProvider: coverProvider,
                size: 40,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      podcast.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: color),
                    ),
                    if (facts.isNotEmpty)
                      Text(
                        facts,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: color.withAlpha(180),
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                button: true,
                label: l10n.mlPodcastAbout,
                excludeSemantics: true,
                child: HoverTip(
                  message: l10n.mlPodcastAbout,
                  colors: colors,
                  child: Tap(
                    key: ValueKey("podcast-about:${podcast.feed}"),
                    behavior: HitTestBehavior.opaque,
                    onTap: onPick,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: PlatformGlyph(
                        Icons.info_outline,
                        size: 18,
                        color: color,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              OutlinedIconButton(
                key: ValueKey("podcast-subscribe:${podcast.feed}"),
                colors: colors,
                icon: Icons.add,
                label: roomy ? l10n.mlPodcastSubscribe : "",
                semantics: l10n.mlPodcastSubscribe,
                onTap: onSubscribe,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What is known of a podcast found: the directory's facts at once, its
/// description and newest episodes once the feed is read.
class _About extends StatelessWidget {
  const _About({
    super.key,
    required this.podcast,
    required this.details,
    required this.colors,
    required this.coverProvider,
  });

  final PodcastSearchResult podcast;
  final Future<Result<Podcast, AppError>> details;
  final PlEditConfig colors;
  final ImageProvider Function(String url)? coverProvider;

  /// How many of the newest episodes are listed.
  static const recent = 5;

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final style = TextStyle(color: colors.normal, fontSize: 11);
    final facts = [
      ?podcast.author,
      ?podcast.genre,
      if (podcast.latest case final latest?)
        l10n.mlPodcastLatest(TrackItem.date(latest)),
    ].join(" · ");
    return ListView(
      padding: const EdgeInsets.all(8),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: _Art(
            podcast: podcast,
            colors: colors,
            coverProvider: coverProvider,
            size: 120,
          ),
        ),
        const SizedBox(height: 6),
        Text(podcast.name, style: style.copyWith(fontWeight: FontWeight.bold)),
        if (facts.isNotEmpty) Text(facts, style: style),
        const SizedBox(height: 8),
        FutureBuilder<Result<Podcast, AppError>>(
          future: details,
          builder: (context, snapshot) {
            final result = snapshot.data;
            if (result == null) {
              return Text(l10n.mlPodcastDetailsLoading, style: style);
            }
            if (result.isFailure) {
              return Text(l10n.mlPodcastDetailsFailed, style: style);
            }
            final feed = result.value;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (feed.description case final text?) Text(text, style: style),
                if (feed.episodes.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.mlPodcastRecentEpisodes,
                    style: style.copyWith(color: colors.normal.withAlpha(180)),
                  ),
                  for (final episode in feed.episodes.take(recent))
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            episode.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: style,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(TrackItem.time(episode.duration), style: style),
                      ],
                    ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}
