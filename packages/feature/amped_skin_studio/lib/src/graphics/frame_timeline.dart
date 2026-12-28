import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "cursor_document.dart";
import "cursor_preview.dart";

/// The frames of an animated cursor in the order they show, each with its
/// time. A frame is picked by a click and moved by dragging it.
class FrameTimeline extends StatelessWidget {
  const FrameTimeline({
    required this.document,
    required this.onPick,
    required this.onMove,
    super.key,
  });

  final CursorDocument document;
  final ValueChanged<int> onPick;
  final void Function(int from, int to) onMove;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    return SizedBox(
      height: 64,
      child: PlatformReorderableListView.builder(
        scrollDirection: Axis.horizontal,
        buildDefaultDragHandles: false,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        itemCount: document.length,
        onReorderItem: onMove,
        itemBuilder: (context, i) => ReorderableDragStartListener(
          key: ValueKey((i, document.artAt(i))),
          index: i,
          child: Padding(
            padding: const EdgeInsets.only(right: 4),
            child: PlatformTooltip(
              message: l10n.skinStudioFrame(i + 1),
              child: PlatformInkWell(
                onTap: () => onPick(i),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: i == document.selected
                          ? theme.colorScheme.primary
                          : theme.dividerColor,
                      width: 2,
                    ),
                  ),
                  child: Column(
                    children: [
                      CustomPaint(
                        size: const Size.square(32),
                        painter: PicturePainter(document.artAt(i).picture),
                      ),
                      Text(
                        "${document.jiffiesAt(i)}",
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How many frames to each side an onion skin shows, and how strongly.
@immutable
class OnionSkin {
  const OnionSkin({this.before = 1, this.after = 0, this.opacity = 0.3});

  final int before;
  final int after;
  final double opacity;

  static const int most = 3;

  OnionSkin copyWith({int? before, int? after, double? opacity}) => OnionSkin(
    before: before ?? this.before,
    after: after ?? this.after,
    opacity: opacity ?? this.opacity,
  );
}

/// The settings of the onion skin.
class OnionSettings extends StatelessWidget {
  const OnionSettings({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final OnionSkin value;
  final ValueChanged<OnionSkin> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    return Wrap(
      spacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _Count(
          label: l10n.skinStudioOnionBefore,
          value: value.before,
          onChanged: (before) => onChanged(value.copyWith(before: before)),
        ),
        _Count(
          label: l10n.skinStudioOnionAfter,
          value: value.after,
          onChanged: (after) => onChanged(value.copyWith(after: after)),
        ),
        SizedBox(
          width: 140,
          child: Semantics(
            label: l10n.skinStudioOpacity((value.opacity * 100).round()),
            child: PlatformSlider(
              value: value.opacity,
              min: 0.1,
              max: 0.8,
              onChanged: (opacity) =>
                  onChanged(value.copyWith(opacity: opacity)),
            ),
          ),
        ),
      ],
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text("$label: "),
      SizedBox(
        width: 64,
        child: StudioDropdown<int>(
          label: "$value",
          semanticLabel: label,
          entries: [
            for (var i = 0; i <= OnionSkin.most; i++)
              StudioMenuEntry(
                value: i,
                label: "$i",
                radio: true,
                check: i == value ? StudioCheck.checked : StudioCheck.none,
              ),
          ],
          onSelected: onChanged,
        ),
      ),
    ],
  );
}
