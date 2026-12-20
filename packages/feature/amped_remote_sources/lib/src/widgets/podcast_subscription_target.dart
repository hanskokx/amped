import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:material_ui/material_ui.dart";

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

/// Asks whether a new podcast goes to this device or to the server of
/// one of [subscribers], and returns what the user picked; null when
/// they cancel.
Future<PodcastSubscriptionTarget?> showPodcastSubscriptionTarget(
  BuildContext context,
  List<RemoteSourceConfig> subscribers,
) => showDialog<PodcastSubscriptionTarget>(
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
    return AlertDialog(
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
                child: Icon(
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
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(text.cancel),
        ),
      ],
    );
  }
}
