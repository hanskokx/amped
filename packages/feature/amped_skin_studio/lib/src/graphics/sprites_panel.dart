import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "sprite_label.dart";

/// Which windows take the art, and which of their sprites: all of them, or one
/// by one. A window that is on gives its background the art.
class SpritesPanel extends StatelessWidget {
  const SpritesPanel({
    required this.windows,
    required this.shown,
    required this.onWindow,
    required this.onSet,
    super.key,
  });

  /// The windows that take the art.
  final Set<ClassicWindow> windows;

  /// The ids of the sprites switched on.
  final Set<String> shown;

  /// Gives a window the art, or leaves it as it is.
  final void Function(ClassicWindow window, {required bool on}) onWindow;

  /// Gives the parts `ids` the art, or back their own pictures.
  final void Function(Set<String> ids, {required bool on}) onSet;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final parts = [
      for (final part in classicArtParts)
        if (!part.fixed) part,
    ];
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 4),
      children: [
        _Row.parts(
          label: l10n.skinStudioAllSprites,
          parts: parts,
          shown: shown,
          onSet: onSet,
        ),
        for (final window in ClassicWindow.values) ...[
          _Row(
            label: switch (window) {
              ClassicWindow.main => l10n.skinStudioMainWindow,
              ClassicWindow.eq => l10n.skinStudioEqualizerWindow,
              ClassicWindow.playlist => l10n.skinStudioPlaylistWindow,
            },
            value: windows.contains(window),
            onTap: () => onWindow(window, on: !windows.contains(window)),
          ),
          for (final part in parts)
            if (part.window == window)
              _Row.parts(
                label: spriteLabel(part.id),
                note: part.shared ? l10n.skinStudioSharedSprite : null,
                parts: [part],
                shown: shown,
                onSet: onSet,
                enabled: windows.contains(window),
                indent: 24,
              ),
        ],
      ],
    );
  }
}

/// A switch with its name.
class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.value,
    required this.onTap,
    this.note,
    this.indent = 0,
  });

  /// A switch for [parts] together: mixed where only some are on.
  factory _Row.parts({
    required String label,
    required List<ClassicArtPart> parts,
    required Set<String> shown,
    required void Function(Set<String> ids, {required bool on}) onSet,
    String? note,
    bool enabled = true,
    double indent = 0,
  }) {
    final on = parts.where((part) => shown.contains(part.id)).length;
    final value = on == 0 ? false : (on == parts.length ? true : null);
    return _Row(
      label: label,
      note: note,
      indent: indent,
      value: value,
      onTap: enabled
          ? () => onSet(
              {for (final part in parts) part.id},
              on: value != true,
            )
          : null,
    );
  }

  final String label;
  final String? note;
  final double indent;
  final bool? value;

  /// Flips it; null where it cannot be.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final onTap = this.onTap;
    return MergeSemantics(
      child: PlatformInkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.only(left: 4 + indent, right: 8),
          child: Row(
            children: [
              PlatformCheckbox(
                value: value,
                onChanged: onTap == null ? null : (_) => onTap(),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AmpedText.rem(
                        0.8125,
                        color: onTap == null ? context.amped.muted : null,
                      ),
                    ),
                    if (note case final note?)
                      Text(
                        note,
                        style: AmpedText.rem(
                          0.6875,
                          color: context.amped.muted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
