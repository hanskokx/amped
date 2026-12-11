import "package:material_ui/material_ui.dart";
import "package:svg_flutter/svg.dart";

import "../classes/remote_source_type.dart";

/// The square badge that stands for a kind of source: its logo, or for
/// podcasts an icon.
class SourceTypeIcon extends StatelessWidget {
  const SourceTypeIcon(this.type, {super.key});

  final RemoteSourceType type;

  static const size = 40.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: SourceTypeLogo(
        type,
        width: switch (type) {
          RemoteSourceType.navidrome => 28,
          RemoteSourceType.soundcloud => 32,
          RemoteSourceType.plex => 30,
          RemoteSourceType.jellyfin => 26,
          RemoteSourceType.podcast => 22,
          RemoteSourceType.audiobookshelf => 28,
        },
        textColor: theme.colorScheme.onSurface,
        iconColor: theme.colorScheme.primary,
      ),
    );
  }
}

/// The logo of a kind of source, or for podcasts an icon, as wide as
/// [width].
class SourceTypeLogo extends StatelessWidget {
  const SourceTypeLogo(
    this.type, {
    required this.width,
    required this.textColor,
    required this.iconColor,
    super.key,
  });

  final RemoteSourceType type;
  final double width;

  /// Fills a logo's lettering.
  final Color textColor;

  /// The color of the podcasts' icon.
  final Color iconColor;

  @override
  Widget build(BuildContext context) => switch (type) {
    RemoteSourceType.navidrome => _logo("navidrome"),
    RemoteSourceType.soundcloud => _logo("soundcloud"),
    // Its lettering is the color of the text around it.
    RemoteSourceType.plex => _logo("plex", currentColor: textColor),
    RemoteSourceType.jellyfin => _logo("jellyfin"),
    // Podcasts are no one product, so they have no logo.
    RemoteSourceType.podcast => Icon(
      Icons.podcasts,
      size: width,
      color: iconColor,
    ),
    RemoteSourceType.audiobookshelf => _logo("audiobookshelf"),
  };

  /// [currentColor] fills what the logo leaves to the app to color.
  Widget _logo(String name, {Color? currentColor}) => SvgPicture.asset(
    "assets/images/logos/$name.svg",
    package: "amped_library",
    width: width,
    theme: currentColor == null ? null : SvgTheme(currentColor: currentColor),
  );
}
