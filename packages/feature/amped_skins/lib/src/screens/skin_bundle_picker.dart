import "dart:async";
import "dart:ui" as ui;

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin/amped_skin.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skins_localizations.dart";
import "../preview/skin_previewer.dart";
import "../services/skin_manager.dart";
import "skin_load_failed.dart";

/// The skins of the bundle just added ([SkinManager.addedBundle]), each with a
/// picture of its main window; a click puts that skin on. Shown in a dialog.
class SkinBundlePicker extends StatelessWidget {
  const SkinBundlePicker({
    required this.skins,
    required this.previewer,
    required this.onDone,
    this.titled = false,
    super.key,
  });

  final SkinManager skins;
  final SkinPreviewer previewer;

  /// Whether the picker names itself and speaks of taps, as on a phone, where
  /// its dialog has no title bar.
  final bool titled;

  /// Closes what the picker is shown in.
  final VoidCallback onDone;

  Future<void> _apply(BuildContext context, SkinInfo info) async {
    if (await skins.apply(info) || !context.mounted) return;
    await showSkinLoadFailed(context, info.name);
  }

  @override
  Widget build(BuildContext context) => Localizations.override(
    context: context,
    delegates: const [SkinsLocalizations.delegate],
    child: Builder(
      builder: (context) => ListenableBuilder(
        listenable: Listenable.merge([skins, skins.addedBundle]),
        builder: (context, _) {
          final l10n = SkinsLocalizations.of(context);
          final bundle = skins.addedBundle.value;
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (titled)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            l10n.skinBundleHeading,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _Badge(l10n.skinBundleCount(bundle.length)),
                      ],
                    ),
                  ),
                Row(
                  children: [
                    if (!titled) ...[
                      _Badge(l10n.skinBundleCount(bundle.length)),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        titled
                            ? l10n.skinBundleHintTap
                            : l10n.skinBundleHintClick,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: GridView.builder(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 400,
                          childAspectRatio: 1.75,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                        ),
                    itemCount: bundle.length,
                    itemBuilder: (context, index) {
                      final info = bundle[index];
                      return _BundledSkinTile(
                        key: ValueKey(info.name),
                        previewer: previewer,
                        info: info,
                        active: info.name == skins.active.name,
                        onTap: () => unawaited(_apply(context, info)),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: PlatformDialogButton(
                    primary: true,
                    onPressed: onDone,
                    child: Text(l10n.skinBundleDone),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _BundledSkinTile extends StatefulWidget {
  const _BundledSkinTile({
    required this.previewer,
    required this.info,
    required this.active,
    required this.onTap,
    super.key,
  });

  final SkinPreviewer previewer;
  final SkinInfo info;
  final bool active;
  final VoidCallback onTap;

  @override
  State<_BundledSkinTile> createState() => _BundledSkinTileState();
}

class _BundledSkinTileState extends State<_BundledSkinTile> {
  late final Future<ui.Image?> _image = widget.previewer.previewImage(
    widget.info,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final modern = widget.info.modern;
    return Semantics(
      button: true,
      selected: widget.active,
      child: PlatformInkWell(
        onTap: widget.onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(
              width: 2,
              color: widget.active
                  ? theme.colorScheme.primary
                  : Colors.transparent,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Column(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      Center(
                        // A classic skin's picture is its three windows stacked;
                        // the top one, the main window, is enough to tell them
                        // apart.
                        child: AspectRatio(
                          aspectRatio: 275 / 116,
                          child: FutureBuilder<ui.Image?>(
                            future: _image,
                            builder: (context, snapshot) => ClipRect(
                              child: RawImage(
                                image: snapshot.data,
                                fit: modern ? BoxFit.contain : BoxFit.cover,
                                alignment: Alignment.topCenter,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (widget.active)
                        PositionedDirectional(
                          top: 2,
                          end: 2,
                          // The tick is cut out of the glyph, so it is backed to
                          // show over whatever the skin draws there.
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: theme.colorScheme.onPrimary,
                            ),
                            child: PlatformGlyph(
                              Icons.check_circle,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.info.name,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: theme.colorScheme.secondaryContainer,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: Text(
          text,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSecondaryContainer,
          ),
        ),
      ),
    );
  }
}
