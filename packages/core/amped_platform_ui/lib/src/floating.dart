import "package:amped_theme/amped_theme.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";

import "glyph.dart";
import "platform_look.dart";

/// What lies under floating glass, so its words stay readable over a busy
/// list.
Decoration _backing(BuildContext context) => BoxDecoration(
  color: context.amped.panel.withValues(alpha: 0.92),
  borderRadius: BorderRadius.circular(24),
);

/// A search field that floats over what it searches, in the platform's look.
class PlatformSearchBar extends StatelessWidget {
  const PlatformSearchBar({
    required this.controller,
    required this.hintText,
    required this.clearTooltip,
    required this.onChanged,
    required this.onSubmitted,
    super.key,
  });

  final TextEditingController controller;
  final String hintText;
  final String clearTooltip;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  void _clear() {
    controller.clear();
    onSubmitted("");
  }

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final colors = context.amped;
    if (look == PlatformLook.drawnGlass) {
      final style = TextStyle(
        fontFamily: look.fontFamily,
        fontSize: 16,
        color: colors.text,
      );
      return DecoratedBox(
        decoration: _backing(context),
        child: GlassSearchBar(
          controller: controller,
          placeholder: hintText,
          textStyle: style,
          placeholderStyle: style.copyWith(color: colors.muted),
          searchIconColor: colors.muted,
          clearIconColor: colors.muted,
          clearButtonSemanticLabel: clearTooltip,
          height: 48,
          useOwnLayer: true,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
        ),
      );
    }
    final clear = ListenableBuilder(
      listenable: controller,
      builder: (context, _) => controller.text.isEmpty
          ? const SizedBox.shrink()
          : look == PlatformLook.fluent
          ? fluent.Tooltip(
              message: clearTooltip,
              child: fluent.IconButton(
                icon: const PlatformGlyph(Icons.close),
                onPressed: _clear,
              ),
            )
          : IconButton(
              tooltip: clearTooltip,
              icon: const PlatformGlyph(Icons.close),
              onPressed: _clear,
            ),
    );
    if (look == PlatformLook.fluent) {
      return Material(
        elevation: 4,
        color: colors.panel,
        borderRadius: BorderRadius.circular(4),
        child: fluent.TextBox(
          controller: controller,
          placeholder: hintText,
          padding: const EdgeInsets.all(12),
          prefix: const Padding(
            padding: EdgeInsets.only(left: 12),
            child: PlatformGlyph(Icons.search),
          ),
          suffix: clear,
          textInputAction: TextInputAction.search,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
        ),
      );
    }
    final yaru = look == PlatformLook.yaru;
    return SearchBar(
      controller: controller,
      hintText: hintText,
      leading: const PlatformGlyph(Icons.search),
      textInputAction: TextInputAction.search,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      trailing: [clear],
      elevation: yaru ? const WidgetStatePropertyAll(2) : null,
      shape: yaru
          ? WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: colors.text.withValues(alpha: 0.2)),
              ),
            )
          : null,
    );
  }
}

/// A [FloatingActionButton] in the platform's look, with a label beside the
/// icon where one is given.
class PlatformFloatingButton extends StatelessWidget {
  const PlatformFloatingButton({
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.label,
    super.key,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final colors = context.amped;
    final text = label;
    if (look == PlatformLook.drawnGlass || look == PlatformLook.fluent) {
      final glass = look == PlatformLook.drawnGlass;
      final content = Padding(
        padding: EdgeInsets.symmetric(horizontal: text == null ? 14 : 20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            IconTheme.merge(
              data: const IconThemeData(size: 20),
              child: PlatformGlyph(icon),
            ),
            if (text != null)
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: look.fontFamily,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      );
      final button = glass
          ? DecoratedBox(
              decoration: _backing(context),
              child: IntrinsicWidth(
                child: GlassButton.custom(
                  onTap: onPressed ?? () {},
                  enabled: onPressed != null,
                  height: 48,
                  shape: const LiquidRoundedSuperellipse(borderRadius: 24),
                  useOwnLayer: true,
                  child: IconTheme.merge(
                    data: IconThemeData(color: colors.text),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: colors.text),
                      child: content,
                    ),
                  ),
                ),
              ),
            )
          : SizedBox(
              height: 44,
              child: fluent.FilledButton(
                onPressed: onPressed,
                child: content,
              ),
            );
      final hint = tooltip;
      return hint == null ? button : Tooltip(message: hint, child: button);
    }
    final shape = look == PlatformLook.yaru
        ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))
        : null;
    return text == null
        ? FloatingActionButton(
            heroTag: null,
            tooltip: tooltip,
            shape: shape,
            onPressed: onPressed,
            child: PlatformGlyph(icon),
          )
        : FloatingActionButton.extended(
            heroTag: null,
            tooltip: tooltip,
            shape: shape,
            onPressed: onPressed,
            icon: PlatformGlyph(icon),
            label: Text(text),
          );
  }
}
