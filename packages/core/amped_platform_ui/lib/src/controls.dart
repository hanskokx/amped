import "package:amped_theme/amped_theme.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:flutter/foundation.dart";
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";
import "package:yaru/widgets.dart";

import "glyph.dart";
import "logged.dart";
import "platform_look.dart";

class PlatformSwitch extends StatelessWidget {
  const PlatformSwitch({
    required this.value,
    required this.onChanged,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final accent = context.amped.accent;
    final changed = Logged.change(logName, onChanged)!;
    return switch (PlatformLookScope.of(context)) {
      PlatformLook.amped ||
      PlatformLook.material => Switch(value: value, onChanged: changed),
      PlatformLook.drawnGlass => GlassSwitch(
        value: value,
        onChanged: changed,
        activeColor: accent,
        inactiveColor: context.amped.track,
        useOwnLayer: true,
      ),
      PlatformLook.fluent => fluent.ToggleSwitch(
        checked: value,
        onChanged: changed,
      ),
      PlatformLook.yaru => YaruSwitch(value: value, onChanged: changed),
    };
  }
}

/// A [Slider] in the platform's look.
class PlatformSlider extends StatelessWidget {
  const PlatformSlider({
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.label,
    this.onChangeEnd,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final double value;
  final ValueChanged<double>? onChanged;
  final double min;
  final double max;
  final int? divisions;
  final String? label;
  final ValueChanged<double>? onChangeEnd;

  /// [onChangeEnd], which is where a drag is logged, once.
  ValueChanged<double>? get _ended => logName == null
      ? onChangeEnd
      : Logged.change(logName, onChangeEnd ?? (_) {});

  @override
  Widget build(BuildContext context) {
    final changed = onChanged;
    return switch (PlatformLookScope.of(context)) {
      PlatformLook.amped ||
      PlatformLook.material ||
      PlatformLook.yaru => Slider(
        value: value,
        min: min,
        max: max,
        divisions: divisions,
        label: label,
        onChanged: changed,
        onChangeEnd: _ended,
      ),
      // The glass slider places its thumb for its own height: in a taller box
      // the track would drop below it.
      PlatformLook.drawnGlass => _GlassTrack(this),
      PlatformLook.fluent => fluent.Slider(
        value: value,
        min: min,
        max: max,
        divisions: divisions,
        label: label,
        onChanged: changed,
        onChangeEnd: _ended,
      ),
    };
  }
}

/// The glass slider, which only follows a drag, as an iPhone's does. A Mac's
/// also jumps to a click on its track.
class _GlassTrack extends StatelessWidget {
  const _GlassTrack(this.slider);

  final PlatformSlider slider;

  static const double _thumbRadius = 10;

  void _jump(BuildContext context, Offset at) {
    final track = context.size!.width - _thumbRadius * 2;
    if (track <= 0) return;
    var along = ((at.dx - _thumbRadius) / track).clamp(0.0, 1.0);
    if (Directionality.of(context) == TextDirection.rtl) along = 1 - along;
    final steps = slider.divisions;
    if (steps != null) along = (along * steps).round() / steps;
    final value = slider.min + along * (slider.max - slider.min);
    slider.onChanged?.call(value);
    slider._ended?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final changed = slider.onChanged;
    final glass = GlassSlider(
      value: slider.value,
      min: slider.min,
      max: slider.max,
      divisions: slider.divisions,
      onChanged: changed ?? (_) {},
      onChangeEnd: slider._ended,
      activeColor: context.amped.accent,
      inactiveColor: context.amped.track,
      thumbRadius: _thumbRadius,
      // The white thumb needs an edge on a white surface.
      thumbShadow: const [
        BoxShadow(color: Color(0x4D000000), blurRadius: 4),
      ],
      trackHeight: 4,
      useOwnLayer: true,
    );
    return Center(
      heightFactor: 1,
      child: Opacity(
        opacity: changed == null ? 0.45 : 1,
        child: IgnorePointer(
          ignoring: changed == null,
          child: defaultTargetPlatform == TargetPlatform.macOS
              ? Builder(
                  builder: (context) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (tap) => _jump(context, tap.localPosition),
                    child: glass,
                  ),
                )
              : glass,
        ),
      ),
    );
  }
}

class PlatformButton extends StatelessWidget {
  const PlatformButton({
    required this.label,
    required this.onPressed,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final accent = context.amped.accent;
    final press = Logged.tap(logName, onPressed)!;
    return switch (PlatformLookScope.of(context)) {
      PlatformLook.amped ||
      PlatformLook.material ||
      PlatformLook.yaru => FilledButton(
        onPressed: press,
        child: Text(label),
      ),
      PlatformLook.drawnGlass => GlassButton.custom(
        onTap: press,
        width: 100,
        height: platformTouch ? 44 : 36,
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
        onPressed: press,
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
    this.icons,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final List<String> labels;
  final int selected;

  /// Null where nothing can be picked.
  final ValueChanged<int>? onSelected;

  /// A picture for each segment, where Material draws them; Apple's and
  /// Windows' segments show names only.
  final List<IconData?>? icons;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final picked = Logged.change(logName, onSelected);
    final drawn = switch (look) {
      PlatformLook.amped ||
      PlatformLook.material ||
      PlatformLook.yaru => SegmentedButton<int>(
        showSelectedIcon: false,
        style: const ButtonStyle(
          visualDensity: VisualDensity.compact,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        segments: [
          for (final (index, label) in labels.indexed)
            ButtonSegment(
              value: index,
              icon: switch (icons?[index]) {
                final icon? => PlatformGlyph(icon),
                null => null,
              },
              label: Text(label),
            ),
        ],
        selected: {selected},
        onSelectionChanged: picked == null
            ? null
            : (chosen) => picked(chosen.single),
      ),
      PlatformLook.drawnGlass => _GlassSegments(
        labels: labels,
        selected: selected,
        onSelected: picked ?? (_) {},
      ),
      PlatformLook.fluent => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, label) in labels.indexed)
            Flexible(
              child: fluent.ToggleButton(
                checked: index == selected,
                onChanged: picked == null ? null : (_) => picked(index),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
        ],
      ),
    };
    // Material greys its own segments out; the others are told to here.
    if (picked != null ||
        (look != PlatformLook.drawnGlass && look != PlatformLook.fluent)) {
      return drawn;
    }
    return IgnorePointer(child: Opacity(opacity: 0.45, child: drawn));
  }
}

/// The glass segments, which report a choice once: the glass control reports it
/// when the finger lands and again when the tap completes.
class _GlassSegments extends StatefulWidget {
  const _GlassSegments({
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  State<_GlassSegments> createState() => _GlassSegmentsState();
}

class _GlassSegmentsState extends State<_GlassSegments> {
  /// What this touch has reported already.
  int? _told;

  @override
  void didUpdateWidget(_GlassSegments old) {
    super.didUpdateWidget(old);
    _told = null;
  }

  void _select(int index) {
    if (index == _told) return;
    _told = index;
    widget.onSelected(index);
  }

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: context.amped.text,
      fontFamily: PlatformLook.drawnGlass.fontFamily,
    );
    return Listener(
      onPointerDown: (_) => _told = null,
      child: SizedBox(
        // The glass control fills the width it is given, and a row gives it
        // no limit.
        width: 88.0 * widget.labels.length,
        child: GlassSegmentedControl(
          segments: [
            for (final label in widget.labels) GlassSegment(label: label),
          ],
          selectedIndex: widget.selected,
          onSegmentSelected: _select,
          indicatorColor: context.amped.accent.withValues(alpha: 0.35),
          selectedTextStyle: style.copyWith(fontWeight: FontWeight.w600),
          unselectedTextStyle: style,
          useOwnLayer: true,
        ),
      ),
    );
  }
}
