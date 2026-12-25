import "package:amped_theme/amped_theme.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";
import "package:yaru/widgets.dart";

import "platform_look.dart";

class PlatformSwitch extends StatelessWidget {
  const PlatformSwitch({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final accent = context.amped.accent;
    return switch (PlatformLookScope.of(context)) {
      PlatformLook.amped ||
      PlatformLook.material => Switch(value: value, onChanged: onChanged),
      PlatformLook.drawnGlass => GlassSwitch(
        value: value,
        onChanged: onChanged,
        activeColor: accent,
        inactiveColor: context.amped.track,
        useOwnLayer: true,
      ),
      PlatformLook.fluent => fluent.ToggleSwitch(
        checked: value,
        onChanged: onChanged,
      ),
      PlatformLook.yaru => YaruSwitch(value: value, onChanged: onChanged),
    };
  }
}

class PlatformSlider extends StatelessWidget {
  const PlatformSlider({
    required this.value,
    required this.onChanged,
    super.key,
  });

  /// From 0 to 1.
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final accent = context.amped.accent;
    return switch (PlatformLookScope.of(context)) {
      PlatformLook.amped ||
      PlatformLook.material ||
      PlatformLook.yaru => Slider(value: value, onChanged: onChanged),
      PlatformLook.drawnGlass => GlassSlider(
        value: value,
        onChanged: onChanged,
        activeColor: accent,
        inactiveColor: context.amped.track,
        thumbRadius: 10,
        trackHeight: 4,
        useOwnLayer: true,
      ),
      PlatformLook.fluent => fluent.Slider(
        value: value,
        max: 1,
        onChanged: onChanged,
      ),
    };
  }
}

/// The main button of a choice, such as OK.
class PlatformButton extends StatelessWidget {
  const PlatformButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final accent = context.amped.accent;
    return switch (PlatformLookScope.of(context)) {
      PlatformLook.amped ||
      PlatformLook.material ||
      PlatformLook.yaru => FilledButton(
        onPressed: onPressed,
        child: Text(label),
      ),
      PlatformLook.drawnGlass => GlassButton.custom(
        onTap: onPressed,
        width: 100,
        height: 36,
        shape: const LiquidRoundedSuperellipse(borderRadius: 18),
        style: GlassButtonStyle.prominent,
        tintColor: accent,
        useOwnLayer: true,
        child: Text(
          label,
          style: TextStyle(
            fontFamily: PlatformLook.drawnGlass.fontFamily,
            color: Theme.of(context).colorScheme.onPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      PlatformLook.fluent => fluent.FilledButton(
        onPressed: onPressed,
        child: Text(label),
      ),
    };
  }
}

/// One of a few, side by side.
class PlatformSegmented extends StatelessWidget {
  const PlatformSegmented({
    required this.labels,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final accent = context.amped.accent;
    return switch (PlatformLookScope.of(context)) {
      PlatformLook.amped ||
      PlatformLook.material ||
      PlatformLook.yaru => SegmentedButton<int>(
        showSelectedIcon: false,
        segments: [
          for (final (index, label) in labels.indexed)
            ButtonSegment(value: index, label: Text(label)),
        ],
        selected: {selected},
        onSelectionChanged: (picked) => onSelected(picked.single),
      ),
      PlatformLook.drawnGlass => GlassSegmentedControl(
        segments: [for (final label in labels) GlassSegment(label: label)],
        selectedIndex: selected,
        onSegmentSelected: onSelected,
        indicatorColor: accent.withValues(alpha: 0.35),
        selectedTextStyle: TextStyle(
          color: context.amped.text,
          fontFamily: PlatformLook.drawnGlass.fontFamily,
          fontWeight: FontWeight.w600,
        ),
        unselectedTextStyle: TextStyle(
          color: context.amped.text,
          fontFamily: PlatformLook.drawnGlass.fontFamily,
        ),
        useOwnLayer: true,
      ),
      PlatformLook.fluent => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, label) in labels.indexed)
            fluent.ToggleButton(
              checked: index == selected,
              onChanged: (_) => onSelected(index),
              child: Text(label),
            ),
        ],
      ),
    };
  }
}
