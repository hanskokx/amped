import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

/// Which items of the library have an offline copy, for the rows to badge.
/// Rows depend on it, so they redraw when [notifier] (the downloads) says
/// something changed.
class OfflineCopies extends InheritedNotifier<Listenable> {
  const OfflineCopies({
    required Listenable super.notifier,
    required this.isDownloaded,
    required super.child,
    super.key,
  });

  final bool Function(String location) isDownloaded;

  /// Whether [location] has an offline copy, when asked in a build.
  static bool has(BuildContext context, String location) =>
      context.dependOnInheritedWidgetOfExactType<OfflineCopies>()?.isDownloaded(
        location,
      ) ??
      false;
}

/// The small mark on a row whose item can be played offline.
class OfflineBadge extends StatelessWidget {
  const OfflineBadge({required this.color, super.key});

  final Color color;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: AppLocalizations.of(context).downloadedBadge,
    child: Icon(Icons.cloud_download_outlined, size: 14, color: color),
  );
}
