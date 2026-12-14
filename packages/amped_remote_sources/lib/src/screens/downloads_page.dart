import "package:amped_downloads/amped_downloads.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:material_ui/material_ui.dart";

/// The Downloads page of the Preferences dialog.
const PreferencesPage downloadsPreferences = PreferencesPage("downloads");

/// A size in bytes as text: "0 B", "1.5 KB", "12.4 MB", "3.2 GB".
String formatBytes(int bytes) {
  if (bytes < 1024) return "$bytes B";
  const units = ["KB", "MB", "GB", "TB"];
  var value = bytes / 1024;
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return "${value.toStringAsFixed(value >= 100 ? 0 : 1)} ${units[unit]}";
}

/// Preferences > Media Library > Downloads: what is saved for offline
/// listening, how much space it takes, and deleting it.
class DownloadsPage extends StatelessWidget {
  const DownloadsPage({required this.downloads, super.key});

  final DownloadService downloads;

  /// The page as the Preferences dialog lists it.
  static PreferencesPageSpec spec({required DownloadService downloads}) =>
      PreferencesPageSpec(
        page: downloadsPreferences,
        title: (localizations) => localizations.downloadsTitle,
        icon: Icons.download_for_offline_outlined,
        builder: (context, {required active}) =>
            DownloadsPage(downloads: downloads),
      );

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: downloads,
      builder: (context, _) {
        final records = downloads.records;
        if (records.isEmpty) {
          return Center(child: Text(localizations.downloadsEmpty));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      localizations.downloadsTotal(
                        formatBytes(downloads.totalBytes),
                      ),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: downloads.removeAll,
                    icon: const Icon(Icons.delete_sweep_outlined),
                    label: Text(localizations.downloadsDeleteAll),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: records.length,
                itemBuilder: (context, index) =>
                    _DownloadTile(record: records[index], downloads: downloads),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DownloadTile extends StatelessWidget {
  const _DownloadTile({required this.record, required this.downloads});

  final DownloadRecord record;
  final DownloadService downloads;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final status = switch (record.status) {
      DownloadStatus.done => formatBytes(record.bytes),
      DownloadStatus.downloading =>
        "${formatBytes(record.bytes)}"
            "${record.totalBytes == null ? "" : " / ${formatBytes(record.totalBytes!)}"}",
      DownloadStatus.queued => localizations.downloadsQueued,
      DownloadStatus.failed => localizations.downloadsFailed,
    };
    final group = record.groupName;
    final working =
        record.status == DownloadStatus.downloading ||
        record.status == DownloadStatus.queued;
    return ListTile(
      leading: Icon(
        record.isDone
            ? Icons.download_done
            : record.status == DownloadStatus.failed
            ? Icons.error_outline
            : Icons.downloading,
      ),
      title: Text(record.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [?group, status].join(" · "),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (record.status == DownloadStatus.downloading)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: LinearProgressIndicator(value: record.progress),
            ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (record.status == DownloadStatus.failed)
            IconButton(
              tooltip: localizations.downloadsRetry,
              icon: const Icon(Icons.refresh),
              onPressed: () => downloads.retry(record.location),
            ),
          IconButton(
            tooltip: working
                ? localizations.downloadsCancel
                : localizations.downloadsDelete,
            icon: Icon(working ? Icons.close : Icons.delete_outline),
            onPressed: () => downloads.remove([record.location]),
          ),
        ],
      ),
    );
  }
}
