import "dart:async";

import "package:amped_downloads/amped_downloads.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "../generated/library_browser_localizations.dart";

/// How far an offline copy of an item is.
enum OfflineStage {
  /// A finished copy: the item plays offline.
  done,

  /// Being fetched or waiting its turn.
  downloading,

  /// Stopped by the user, to continue.
  paused,

  /// Gave up; [OfflineState.error] says why.
  failed,
}

/// The offline copy of one item: [progress] is 0 to 1, or null when the size
/// isn't known (and always 1 once [stage] is done).
class OfflineState {
  const OfflineState(this.stage, {this.progress, this.error, this.title});

  final OfflineStage stage;
  final double? progress;

  /// Why a failed download failed, and its name for the dialog about it.
  final String? error;
  final String? title;
}

/// The offline copy of a location as [sources] have it: finished, or still
/// coming, or none.
OfflineState? Function(String location) offlineStateOf(
  LibrarySourceManager sources,
) => (location) {
  if (sources.isDownloaded(location)) {
    return const OfflineState(OfflineStage.done, progress: 1);
  }
  final record = sources.downloadingOf(location);
  if (record == null) return null;
  return OfflineState(
    switch (record.status) {
      DownloadStatus.paused => OfflineStage.paused,
      DownloadStatus.failed => OfflineStage.failed,
      _ => OfflineStage.downloading,
    },
    progress: record.progress,
    error: record.error,
    title: record.title,
  );
};

/// Which items of the library have an offline copy, for the rows to badge.
/// Rows depend on it, so they redraw when [notifier] (the downloads) says
/// something changed.
class OfflineCopies extends InheritedNotifier<Listenable> {
  const OfflineCopies({
    required Listenable super.notifier,
    required this.stateOf,
    required this.onToggle,
    required this.onRetry,
    required this.onRemove,
    required super.child,
    super.key,
  });

  /// The offline copy of a location, or null when there is none.
  final OfflineState? Function(String location) stateOf;

  /// Pauses the download of a location, or continues it.
  final void Function(String location) onToggle;

  /// Tries a failed download again, and drops it from the queue.
  final void Function(String location) onRetry;
  final void Function(String location) onRemove;

  /// The offline copy of [location], when asked in a build.
  static OfflineState? of(BuildContext context, String location) => context
      .dependOnInheritedWidgetOfExactType<OfflineCopies>()
      ?.stateOf(location);

  /// Whether [location] has a finished offline copy, when asked in a build.
  static bool has(BuildContext context, String location) =>
      of(context, location)?.stage == OfflineStage.done;

  /// Pauses or continues the download of [location].
  static void toggle(BuildContext context, String location) => context
      .getInheritedWidgetOfExactType<OfflineCopies>()
      ?.onToggle(location);
}

/// The small mark on a row whose item is available offline, or a ring with
/// the progress of its download, which a tap pauses and continues. A failed
/// download has a warning mark that a tap explains, asking whether to try
/// again or to drop it.
class OfflineBadge extends StatelessWidget {
  const OfflineBadge({required this.location, required this.color, super.key});

  final String location;
  final Color color;

  /// What the badge is when it shows no state: nothing.
  static bool shownFor(BuildContext context, String location) =>
      OfflineCopies.of(context, location) != null;

  Future<void> _explain(BuildContext context, OfflineState state) async {
    final copies = context.getInheritedWidgetOfExactType<OfflineCopies>();
    final l = LibraryBrowserLocalizations.of(context);
    final retry = await showPlatformDialog<bool>(
      context: context,
      builder: (dialog) => PlatformDialog(
        title: Text(l.downloadsFailedTitle),
        content: Text(
          l.downloadsFailedBody(state.title ?? location, state.error ?? "—"),
        ),
        actions: [
          PlatformTextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l.downloadsRemove),
          ),
          PlatformTextButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l.downloadsRetry),
          ),
        ],
      ),
    );
    // Dismissing the dialog leaves the download as it is.
    if (retry == null) return;
    if (retry) {
      copies?.onRetry(location);
    } else {
      copies?.onRemove(location);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = LibraryBrowserLocalizations.of(context);
    final state = OfflineCopies.of(context, location);
    if (state == null) return const SizedBox.shrink();
    if (state.stage == OfflineStage.done) {
      return PlatformTooltip(
        message: l.downloadedBadge,
        child: PlatformGlyph(
          Icons.cloud_download_outlined,
          size: 14,
          color: color,
        ),
      );
    }
    if (state.stage == OfflineStage.failed) {
      return PlatformTooltip(
        message: l.downloadsFailed,
        child: GestureDetector(
          key: ValueKey("download-failed:$location"),
          behavior: HitTestBehavior.opaque,
          onTap: () => unawaited(_explain(context, state)),
          child: SizedBox.square(
            dimension: 28,
            child: Center(
              child: PlatformGlyph(
                Icons.error_outline,
                size: 16,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ),
        ),
      );
    }
    final paused = state.stage == OfflineStage.paused;
    return PlatformTooltip(
      message: paused ? l.downloadsResume : l.downloadsPause,
      child: GestureDetector(
        key: ValueKey("download-progress:$location"),
        behavior: HitTestBehavior.opaque,
        onTap: () => OfflineCopies.toggle(context, location),
        // A bigger target than the ring, which is small beside the text.
        child: SizedBox.square(
          dimension: 28,
          child: Center(
            child: SizedBox.square(
              dimension: 16,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PlatformProgressRing(
                    // A ring that goes round while the size is unknown, and
                    // stands still when paused.
                    value: state.progress ?? (paused ? 0 : null),
                    strokeWidth: 2,
                    color: color,
                    backgroundColor: color.withAlpha(60),
                  ),
                  PlatformGlyph(
                    paused ? Icons.play_arrow : Icons.pause,
                    size: 8,
                    color: color,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
