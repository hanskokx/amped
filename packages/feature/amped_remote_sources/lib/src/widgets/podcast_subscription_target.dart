import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "../api/remote_sources_api.dart";
import "../bloc/remote_source_form_bloc.dart";
import "../generated/remote_sources_localizations.dart";
import "source_choice.dart";

/// Where a new podcast subscription goes: this device, or the server of
/// one of the sources offered.
sealed class PodcastSubscriptionTarget {
  const PodcastSubscriptionTarget();
}

/// The podcast is added to this device, as a local podcast source.
final class LocalPodcastTarget extends PodcastSubscriptionTarget {
  const LocalPodcastTarget();
}

/// The podcast is subscribed on [source]'s server instead.
final class RemotePodcastTarget extends PodcastSubscriptionTarget {
  const RemotePodcastTarget(this.source);

  /// The source whose server subscribes to the podcast.
  final RemoteSourceConfig source;
}

/// What subscribing to the podcast [name] at [feed] becomes: a local
/// source, or a subscription on the server of one of the remote sources
/// whose servers can subscribe, which the user picks. Null when they cancel,
/// or when asking the servers failed, which [onError] is told.
Future<SourceSave?> podcastSubscriptionRequest(
  BuildContext context,
  RemoteSourcesApi api, {
  required String name,
  required String feed,
  required SourceSettings settings,
  required void Function(SourceFailure error) onError,
}) async {
  final local = AddPodcast(name: name, feed: feed, settings: settings);
  final result = await api.podcastSubscribers();
  if (!context.mounted) return null;
  if (result.isFailure) {
    onError(RemoteSourceFormBloc.failureOf(result.error));
    return null;
  }
  final subscribers = result.value;
  if (subscribers.isEmpty) return local;
  return switch (await showPodcastSubscriptionTarget(context, subscribers)) {
    null => null,
    LocalPodcastTarget() => local,
    RemotePodcastTarget(:final source) => SubscribePodcast(
      name: name,
      feed: feed,
      settings: settings,
      sourceId: source.id,
    ),
  };
}

/// Asks whether a new podcast goes to this device or to the server of
/// one of [subscribers], and returns what the user picked; null when
/// they cancel.
Future<PodcastSubscriptionTarget?> showPodcastSubscriptionTarget(
  BuildContext context,
  List<RemoteSourceConfig> subscribers,
) => showPlatformDialog<PodcastSubscriptionTarget>(
  context: context,
  builder: (context) => _PodcastSubscriptionDialog(subscribers),
);

/// The dialog behind [showPodcastSubscriptionTarget]: this device and
/// each qualifying source, as a choice each.
class _PodcastSubscriptionDialog extends StatelessWidget {
  const _PodcastSubscriptionDialog(this.subscribers);

  final List<RemoteSourceConfig> subscribers;

  @override
  Widget build(BuildContext context) {
    // The dialog is a route of its own, which the caller's override does
    // not reach, so it brings its own.
    return Localizations.override(
      context: context,
      delegates: const [RemoteSourcesLocalizations.delegate],
      child: _Choices(subscribers: subscribers),
    );
  }
}

/// The choices inside the override, where the feature's strings resolve.
class _Choices extends StatelessWidget {
  const _Choices({required this.subscribers});

  final List<RemoteSourceConfig> subscribers;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final l10n = RemoteSourcesLocalizations.of(context);
    final theme = Theme.of(context);
    return PlatformDialog(
      title: Text(l10n.libraryPodcastWhereTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SourceChoice(
              leading: Container(
                width: SourceTypeIcon.size,
                height: SourceTypeIcon.size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: PlatformGlyph(
                  Icons.smartphone,
                  color: theme.colorScheme.primary,
                ),
              ),
              title: text.sourceChoiceThisDevice,
              description: l10n.libraryPodcastLocal,
              onTap: () =>
                  Navigator.of(context).pop(const LocalPodcastTarget()),
            ),
            for (final source in subscribers) ...[
              const SizedBox(height: _gap),
              SourceChoice(
                key: ValueKey(source.id),
                leading: SourceTypeIcon(source.type),
                title: source.name,
                description: source.server,
                onTap: () => Navigator.of(context).pop(
                  RemotePodcastTarget(source),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        PlatformDialogButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(text.cancel),
        ),
      ],
    );
  }
}
