import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:material_ui/material_ui.dart";

/// Asks before unsubscribing a server from [podcast], and whether its files
/// there and its downloads here go too. Both are kept unless ticked.
class UnsubscribePage extends StatefulWidget {
  const UnsubscribePage({
    required this.sources,
    required this.podcast,
    required this.onClose,
    super.key,
  });

  final LibrarySourceManager sources;
  final ServerPodcast podcast;
  final VoidCallback onClose;

  @override
  State<UnsubscribePage> createState() => _UnsubscribePageState();
}

class _UnsubscribePageState extends State<UnsubscribePage> {
  bool _deleteFiles = false;
  bool _removeDownloads = false;
  bool _working = false;
  SourceFailure? _failure;

  Future<void> _unsubscribe() async {
    setState(() {
      _working = true;
      _failure = null;
    });
    try {
      await widget.sources.unsubscribeFromServer(
        widget.podcast,
        deleteFiles: _deleteFiles,
        removeDownloads: _removeDownloads,
      );
      if (mounted) widget.onClose();
    } on SourceException catch (error, stackTrace) {
      Arcane.log(
        "Could not unsubscribe",
        level: Level.warning,
        metadata: {"podcast": widget.podcast.title, "error": "$error"},
        stackTrace: stackTrace,
      );
      if (mounted) {
        setState(() {
          _working = false;
          _failure = error.failure;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final downloads = widget.sources.downloadsOfPodcast(widget.podcast);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.unsubscribeServerQuestion(
                      widget.podcast.title,
                      widget.podcast.server,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (downloads.count > 0)
                    PlatformCheckboxListTile(
                      key: const ValueKey("unsubscribe-downloads"),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _removeDownloads,
                      onChanged: _working
                          ? null
                          : (on) => setState(() => _removeDownloads = on!),
                      title: Text(
                        l10n.unsubscribeRemoveDownloads(
                          downloads.count,
                          formatBytes(downloads.bytes),
                        ),
                      ),
                    ),
                  PlatformCheckboxListTile(
                    key: const ValueKey("unsubscribe-files"),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _deleteFiles,
                    onChanged: _working
                        ? null
                        : (on) => setState(() => _deleteFiles = on!),
                    title: Text(l10n.unsubscribeDeleteFiles),
                    subtitle: Text(l10n.unsubscribeKeptFilesNote),
                  ),
                  if (_failure case final failure?)
                    Text(
                      l10n.unsubscribeFailed(failure.describe(l10n)),
                      style: TextStyle(color: scheme.error),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PlatformTextButton(
                onPressed: _working ? null : widget.onClose,
                child: Text(l10n.cancel),
              ),
              const SizedBox(width: 8),
              PlatformFilledButton(
                key: const ValueKey("unsubscribe-confirm"),
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                ),
                onPressed: _working ? null : () => unawaited(_unsubscribe()),
                child: Text(l10n.mlMenuUnsubscribe),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
