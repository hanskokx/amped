import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

/// The picture of a podcast in a list of search results, or a placeholder
/// when it has none or it can't be loaded.
class PodcastCover extends StatelessWidget {
  const PodcastCover(this.url, {super.key});

  final String? url;

  @override
  Widget build(BuildContext context) {
    const placeholder = SizedBox.square(
      dimension: 40,
      child: PlatformGlyph(Icons.podcasts),
    );
    return url == null
        ? placeholder
        : ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.network(
              url!,
              width: 40,
              height: 40,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => placeholder,
            ),
          );
  }
}
