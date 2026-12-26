import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";
import "package:svg_flutter/svg.dart";

import "../classes/remote_source_type.dart";

/// The square badge that stands for a kind of source: its logo, or an icon.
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
          RemoteSourceType.smb => 22,
          RemoteSourceType.webdav => 22,
        },
        textColor: theme.colorScheme.onSurface,
        iconColor: theme.colorScheme.primary,
      ),
    );
  }
}

/// The logo of a kind of source, or an icon, as wide as [width].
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

  /// The color of an icon.
  final Color iconColor;

  @override
  Widget build(BuildContext context) => switch (type) {
    RemoteSourceType.navidrome => _Logo("navidrome", width: width),
    RemoteSourceType.soundcloud => _Logo("soundcloud", width: width),
    // Its lettering is the color of the text around it.
    RemoteSourceType.plex => _Logo(
      "plex",
      width: width,
      currentColor: textColor,
    ),
    RemoteSourceType.jellyfin => _Logo("jellyfin", width: width),
    // Podcasts are no one product, so they have no logo.
    RemoteSourceType.podcast => PlatformGlyph(
      Icons.podcasts,
      size: width,
      color: iconColor,
    ),
    RemoteSourceType.audiobookshelf => _Logo("audiobookshelf", width: width),
    // A share is served by many products.
    RemoteSourceType.smb => PlatformGlyph(
      Icons.folder_shared_outlined,
      size: width,
      color: iconColor,
    ),
    RemoteSourceType.webdav => PlatformGlyph(
      Icons.cloud_queue,
      size: width,
      color: iconColor,
    ),
  };
}

/// A source's logo, from the package's assets.
class _Logo extends StatelessWidget {
  const _Logo(this.name, {required this.width, this.currentColor});

  final String name;
  final double width;

  /// Fills what the logo leaves to the app to color.
  final Color? currentColor;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    "assets/images/logos/$name.svg",
    package: "amped_library",
    width: width,
    theme: switch (currentColor) {
      final color? => SvgTheme(currentColor: color),
      null => null,
    },
  );
}
