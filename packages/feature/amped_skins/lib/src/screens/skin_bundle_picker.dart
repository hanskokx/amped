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
    super.key,
  });

  final SkinManager skins;
  final SkinPreviewer previewer;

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
                Text(
                  l10n.skinBundleAdded(bundle.length),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: GridView.builder(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 400,
                          childAspectRatio: 1.9,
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
                  child: Center(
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
                ),
                const SizedBox(height: 4),
                Text(
                  widget.info.name,
                  maxLines: 1,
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
