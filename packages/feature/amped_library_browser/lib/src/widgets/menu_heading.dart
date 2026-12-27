import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show IconData, Theme;

/// The heading of a touch menu: a picture or an icon of what the menu is of,
/// its name, and a muted line for each of [lines] that says something.
class MenuHeading extends StatelessWidget {
  /// A heading with a [picture], or [fallback] where there is none.
  const MenuHeading({
    required this.title,
    required IconData this.fallback,
    this.picture,
    this.lines = const [],
    super.key,
  }) : icon = null;

  /// A heading of something that has no picture, its [icon] in the column of
  /// the menu's own icons.
  const MenuHeading.icon({
    required this.title,
    required IconData this.icon,
    this.lines = const [],
    super.key,
  }) : fallback = null,
       picture = null;

  final String title;
  final List<String> lines;
  final IconData? icon;
  final IconData? fallback;

  /// Gives the picture; null, or a null result, for none.
  final Future<ImageProvider?>? picture;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: scheme.onSurface.withAlpha(24),
      child: Center(
        child: PlatformGlyph(
          fallback,
          size: 28,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
    return Row(
      spacing: icon == null ? 12 : 16,
      children: [
        if (icon case final icon?)
          SizedBox(
            width: 24,
            child: Center(
              child: PlatformGlyph(icon, size: 24, color: scheme.onSurface),
            ),
          )
        else
          SizedBox.square(
            dimension: 56,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: FutureBuilder(
                future: picture,
                builder: (context, snapshot) => switch (snapshot.data) {
                  final image? => Image(
                    image: image,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stack) => placeholder,
                  ),
                  null => placeholder,
                },
              ),
            ),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
              for (final line in lines)
                if (line.isNotEmpty)
                  Text(
                    line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}
