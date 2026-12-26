import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "../generated/remote_sources_localizations.dart";

/// The top of a view opened from the Remote sources list: the way back, and
/// what the view is.
class PreferencesSubpageHeader extends StatelessWidget {
  const PreferencesSubpageHeader({
    required this.title,
    required this.onBack,
    this.leading,
    this.showBack = true,
    super.key,
  });

  final String title;

  /// Null while going back isn't possible.
  final VoidCallback? onBack;

  /// Whether the arrow is drawn: not where the page has a back button of its
  /// own, which steps back the same way.
  final bool showBack;

  /// Shown before the title.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
      child: Row(
        children: [
          if (showBack) ...[
            PlatformIconButton(
              icon: const PlatformGlyph(Icons.arrow_back, size: 20),
              tooltip: RemoteSourcesLocalizations.of(context).libraryBack,
              onPressed: onBack,
            ),
            const SizedBox(width: 4),
          ] else
            const SizedBox(width: 12),
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
