import "dart:io";
import "dart:typed_data";

import "package:amped_downloads/amped_downloads.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:material_ui/material_ui.dart";

import "../generated/remote_sources_localizations.dart";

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

/// How much of an episode counts as listened to, 0 to 1.
const double listenedFraction = 0.9;

/// A section with more downloads than this is split by podcast or album.
const int groupingThreshold = 8;

/// Preferences > Downloads: what is saved for offline listening, the space
/// it takes and what is left, and deleting it: by swiping an item away, or
/// by long-pressing to pick several.
class DownloadsPage extends StatefulWidget {
  const DownloadsPage({
    required this.downloads,
    this.artwork,
    this.listened,
    this.freeBytes,
    super.key,
  });

  final DownloadService downloads;

  /// The cover of the item at a location, or null; none are shown without it.
  final Future<Uint8List?> Function(String location)? artwork;

  /// How much of the episode at a location was played, 0 to 1, or null.
  final double? Function(String location)? listened;

  /// The bytes free on the device; the disk of the temporary directory when
  /// not given.
  final Future<int?> Function()? freeBytes;

  /// The page as the Preferences dialog lists it.
  static PreferencesPageSpec spec({
    required DownloadService downloads,
    Future<Uint8List?> Function(String location)? artwork,
    double? Function(String location)? listened,
    Future<int?> Function()? freeBytes,
  }) => PreferencesPageSpec(
    page: downloadsPreferences,
    title: (localizations) => localizations.downloadsTitle,
    icon: Icons.download_for_offline_outlined,
    builder: (context, {required active}) => DownloadsPage(
      downloads: downloads,
      artwork: artwork,
      listened: listened,
      freeBytes: freeBytes,
    ),
  );

  @override
  State<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends State<DownloadsPage> {
  /// The locations picked, or null when not picking.
  Set<String>? _picked;
  int? _free;

  @override
  void initState() {
    super.initState();
    final free = widget.freeBytes;
    if (free != null) {
      free().then((bytes) {
        if (mounted) setState(() => _free = bytes);
      });
    } else {
      _free = freeBytesOn(Directory.systemTemp.path);
    }
  }

  bool _isListened(DownloadRecord record) =>
      (widget.listened?.call(record.location) ?? 0) >= listenedFraction;

  void _toggle(String location) {
    final picked = _picked;
    if (picked == null) return;
    setState(() {
      if (!picked.add(location)) picked.remove(location);
    });
  }

  void _longPress(String location) {
    if (_picked == null) {
      setState(() => _picked = {location});
    } else {
      _toggle(location);
    }
  }

  Future<void> _deletePicked() async {
    final picked = _picked;
    if (picked == null) return;
    await widget.downloads.remove(picked.toList());
    if (mounted) setState(() => _picked = null);
  }

  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      delegates: const [RemoteSourcesLocalizations.delegate],
      child: Builder(
        builder: (context) {
          final l10n = RemoteSourcesLocalizations.of(context);
          return ListenableBuilder(
            listenable: widget.downloads,
            builder: (context, _) {
              final records = [...widget.downloads.records]
                ..sort((a, b) => b.added.compareTo(a.added));
              if (records.isEmpty) {
                return Center(child: Text(l10n.downloadsEmpty));
              }
              final picked = _picked;
              final podcasts = [
                for (final record in records)
                  if (record.podcast) record,
              ];
              final music = [
                for (final record in records)
                  if (!record.podcast) record,
              ];
              // A readable column on a wide screen, not edge to edge.
              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (picked == null)
                        _StorageSummary(
                          used: widget.downloads.totalBytes,
                          free: _free,
                        )
                      else
                        _SelectionBar(
                          count: picked.length,
                          onSelectAll: () => setState(
                            () => _picked = {
                              for (final record in records) record.location,
                            },
                          ),
                          onSelectListened: widget.listened == null
                              ? null
                              : () => setState(
                                  () => _picked = {
                                    for (final record in records)
                                      if (_isListened(record)) record.location,
                                  },
                                ),
                          onCancel: () => setState(() => _picked = null),
                        ),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.only(bottom: 88),
                          children: [
                            if (podcasts.isNotEmpty)
                              _DownloadSection(
                                title: l10n.downloadsSectionPodcasts,
                                records: podcasts,
                                downloads: widget.downloads,
                                artwork: widget.artwork,
                                listened: widget.listened,
                                picked: picked,
                                onToggle: _toggle,
                                onLongPress: _longPress,
                              ),
                            if (music.isNotEmpty)
                              _DownloadSection(
                                title: l10n.downloadsSectionMusic,
                                records: music,
                                downloads: widget.downloads,
                                artwork: widget.artwork,
                                listened: widget.listened,
                                picked: picked,
                                onToggle: _toggle,
                                onLongPress: _longPress,
                              ),
                          ],
                        ),
                      ),
                      if (picked != null)
                        SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                            child: PlatformFilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Theme.of(context)
                                    .colorScheme
                                    .error,
                                foregroundColor: Theme.of(
                                  context,
                                ).colorScheme.onError,
                              ),
                              onPressed: picked.isEmpty ? null : _deletePicked,
                              icon: const PlatformGlyph(Icons.delete_outline),
                              label: Text(l10n.downloadsDeleteSelected),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// A section of the list: its heading, then its downloads, in groups when
/// there are many.
class _DownloadSection extends StatelessWidget {
  const _DownloadSection({
    required this.title,
    required this.records,
    required this.downloads,
    required this.artwork,
    required this.listened,
    required this.picked,
    required this.onToggle,
    required this.onLongPress,
  });

  final String title;
  final List<DownloadRecord> records;
  final DownloadService downloads;
  final Future<Uint8List?> Function(String location)? artwork;
  final double? Function(String location)? listened;
  final Set<String>? picked;
  final ValueChanged<String> onToggle;
  final ValueChanged<String> onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    final theme = Theme.of(context);
    final bytes = records.fold<int>(0, (sum, record) => sum + record.bytes);
    final grouped = records.length > groupingThreshold;
    final groups = <String, List<DownloadRecord>>{};
    if (grouped) {
      for (final record in records) {
        (groups[record.groupName ?? record.group] ??= []).add(record);
      }
    }
    final tiles = {
      for (final record in records)
        record: _DownloadTile(
          key: ValueKey(record.location),
          record: record,
          downloads: downloads,
          artwork: artwork,
          listened: listened?.call(record.location),
          selecting: picked != null,
          selected: picked?.contains(record.location) ?? false,
          onTap: () => onToggle(record.location),
          onLongPress: () => onLongPress(record.location),
        ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
          child: Row(
            children: [
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
              Text(
                l10n.downloadsSectionSummary(
                  records.length,
                  formatBytes(bytes),
                ),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        if (!grouped)
          ...tiles.values
        else
          for (final entry in groups.entries)
            _Group(
              name: entry.key,
              summary: l10n.downloadsSectionSummary(
                entry.value.length,
                formatBytes(
                  entry.value.fold<int>(0, (sum, record) => sum + record.bytes),
                ),
              ),
              children: [for (final record in entry.value) tiles[record]!],
            ),
      ],
    );
  }
}

/// What the downloads use of the space, as numbers and a bar.
class _StorageSummary extends StatelessWidget {
  const _StorageSummary({required this.used, required this.free});

  final int used;
  final int? free;

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    final theme = Theme.of(context);
    final free = this.free;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            free == null
                ? l10n.downloadsTotal(formatBytes(used))
                : l10n.downloadsStorage(
                    formatBytes(used),
                    formatBytes(free),
                  ),
            style: theme.textTheme.titleMedium,
          ),
          if (free != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: PlatformProgressBar(
                minHeight: 8,
                // At least a sliver, or a few megabytes of a terabyte show nothing.
                value: used + free == 0
                    ? 0
                    : (used / (used + free)).clamp(0.02, 1.0),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The bar that replaces the summary while picking downloads.
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.count,
    required this.onSelectAll,
    required this.onSelectListened,
    required this.onCancel,
  });

  final int count;
  final VoidCallback onSelectAll;
  final VoidCallback? onSelectListened;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = RemoteSourcesLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 0),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          PlatformIconButton(
            tooltip: localizations.cancel,
            icon: const PlatformGlyph(Icons.close),
            onPressed: onCancel,
          ),
          Text(
            l10n.downloadsSelected(count),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(width: 8),
          PlatformTextButton(
            onPressed: onSelectAll,
            child: Text(l10n.downloadsSelectAll),
          ),
          if (onSelectListened != null)
            PlatformTextButton(
              onPressed: onSelectListened,
              child: Text(l10n.downloadsSelectListened),
            ),
        ],
      ),
    );
  }
}

/// A podcast's or an album's downloads, folded away until opened.
class _Group extends StatelessWidget {
  const _Group({
    required this.name,
    required this.summary,
    required this.children,
  });

  final String name;
  final String summary;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => PlatformExpansionTile(
    initiallyExpanded: true,
    shape: const Border(),
    collapsedShape: const Border(),
    title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(summary),
    children: children,
  );
}

class _DownloadTile extends StatelessWidget {
  const _DownloadTile({
    required this.record,
    required this.downloads,
    required this.artwork,
    required this.listened,
    required this.selecting,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
    super.key,
  });

  final DownloadRecord record;
  final DownloadService downloads;
  final Future<Uint8List?> Function(String location)? artwork;
  final double? listened;
  final bool selecting;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    final theme = Theme.of(context);
    final status = switch (record.status) {
      DownloadStatus.done => formatBytes(record.bytes),
      DownloadStatus.downloading =>
        "${formatBytes(record.bytes)}"
            "${record.totalBytes == null ? "" : " / ${formatBytes(record.totalBytes!)}"}",
      DownloadStatus.queued => l10n.downloadsQueued,
      DownloadStatus.paused =>
        "${l10n.downloadsPaused} · ${formatBytes(record.bytes)}"
            "${record.totalBytes == null ? "" : " / ${formatBytes(record.totalBytes!)}"}",
      DownloadStatus.failed => l10n.downloadsFailed,
    };
    final working =
        record.status == DownloadStatus.downloading ||
        record.status == DownloadStatus.queued ||
        record.status == DownloadStatus.paused;
    final heard = listened;
    final done = heard != null && heard >= listenedFraction;
    final tile = ListTile(
      selected: selected,
      onTap: selecting ? onTap : null,
      onLongPress: onLongPress,
      leading: selecting
          ? PlatformCheckbox(value: selected, onChanged: (_) => onTap())
          : _Cover(record: record, artwork: artwork),
      title: Text(record.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [?record.groupName, status].join(" · "),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (record.status == DownloadStatus.downloading ||
              record.status == DownloadStatus.paused)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: PlatformProgressBar(value: record.progress),
            )
          else if (heard != null && record.isDone)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: PlatformProgressBar(
                        minHeight: 4,
                        value: heard.clamp(0, 1),
                        color: done ? Colors.green : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (done)
                    Tooltip(
                      message: l10n.downloadsListened,
                      child: const PlatformGlyph(
                        Icons.check_circle,
                        size: 16,
                        color: Colors.green,
                      ),
                    )
                  else
                    Text(
                      l10n.downloadsListenedPercent(
                        (heard * 100).round(),
                      ),
                      style: theme.textTheme.labelSmall,
                    ),
                ],
              ),
            ),
        ],
      ),
      trailing: selecting
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (record.status == DownloadStatus.failed)
                  PlatformIconButton(
                    tooltip: l10n.downloadsRetry,
                    icon: const PlatformGlyph(Icons.refresh),
                    onPressed: () => downloads.retry(record.location),
                  ),
                if (record.status == DownloadStatus.paused)
                  PlatformIconButton(
                    tooltip: l10n.downloadsResume,
                    icon: const PlatformGlyph(Icons.play_arrow),
                    onPressed: () => downloads.resume(record.location),
                  )
                else if (record.status == DownloadStatus.downloading ||
                    record.status == DownloadStatus.queued)
                  PlatformIconButton(
                    tooltip: l10n.downloadsPause,
                    icon: const PlatformGlyph(Icons.pause),
                    onPressed: () => downloads.pause(record.location),
                  ),
                if (working)
                  PlatformIconButton(
                    tooltip: l10n.downloadsCancel,
                    icon: const PlatformGlyph(Icons.close),
                    onPressed: () => downloads.remove([record.location]),
                  ),
              ],
            ),
    );
    if (selecting || working) return tile;
    return Dismissible(
      key: ValueKey("dismiss-${record.location}"),
      direction: DismissDirection.endToStart,
      background: Container(
        color: theme.colorScheme.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: PlatformGlyph(
          Icons.delete_outline,
          color: theme.colorScheme.onError,
        ),
      ),
      onDismissed: (_) => downloads.remove([record.location]),
      child: tile,
    );
  }
}

/// The icon of a download's state.
class _StatusIcon extends StatelessWidget {
  const _StatusIcon(this.record);

  final DownloadRecord record;

  @override
  Widget build(BuildContext context) => PlatformGlyph(
    record.status == DownloadStatus.failed
        ? Icons.error_outline
        : record.isDone
        ? (record.podcast ? Icons.podcasts : Icons.music_note)
        : Icons.downloading,
  );
}

/// The cover of a download, or an icon for its state while there is none.
class _Cover extends StatelessWidget {
  const _Cover({required this.record, required this.artwork});

  final DownloadRecord record;
  final Future<Uint8List?> Function(String location)? artwork;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cover = artwork;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox.square(
        dimension: 48,
        child: ColoredBox(
          color: scheme.surfaceContainerHighest,
          child: cover == null
              ? _StatusIcon(record)
              : FutureBuilder<Uint8List?>(
                  future: cover(record.location),
                  builder: (context, snapshot) {
                    final bytes = snapshot.data;
                    return bytes == null
                        ? _StatusIcon(record)
                        : Image.memory(
                            bytes,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            errorBuilder: (_, _, _) => _StatusIcon(record),
                          );
                  },
                ),
        ),
      ),
    );
  }
}
