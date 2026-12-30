import "package:amped_theme/amped_theme.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";

import "logged.dart";
import "platform_look.dart";

/// A choice of a [PlatformDropdownButton].
class PlatformDropdownMenuItem<T> extends DropdownMenuItem<T> {
  const PlatformDropdownMenuItem({
    required super.child,
    super.value,
    super.key,
  });
}

/// A button showing the chosen one of [items], which opens to choose another.
class PlatformDropdownButton<T> extends StatelessWidget {
  const PlatformDropdownButton({
    required this.items,
    required this.onChanged,
    this.value,
    this.isDense = false,
    this.isExpanded = false,
    this.style,
    this.underline = true,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final T? value;
  final List<DropdownMenuItem<T>>? items;
  final ValueChanged<T?>? onChanged;
  final bool isDense;
  final bool isExpanded;
  final TextStyle? style;

  /// Whether Material rules a line under it.
  final bool underline;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final choices = items ?? const [];
    final changed = Logged.change(logName, onChanged);
    // A glass menu takes its labels as text only.
    final asText = choices.every((item) => item.child is Text);
    if (look == PlatformLook.fluent) {
      return fluent.ComboBox<T>(
        value: value,
        isExpanded: isExpanded,
        onChanged: changed,
        items: [
          for (final item in choices)
            fluent.ComboBoxItem<T>(value: item.value, child: item.child),
        ],
      );
    }
    if (look == PlatformLook.drawnGlass && asText && changed != null) {
      final chosen = choices.where((item) => item.value == value);
      return GlassMenu(
        menuWidth: 260,
        menuBorderRadius: 18,
        itemBorderRadius: 12,
        menuHeight: choices.length > 8 ? 360 : null,
        triggerBuilder: (context, open) => InkWell(
          onTap: open,
          borderRadius: BorderRadius.circular(10),
          child: Ink(
            padding: EdgeInsets.symmetric(
              horizontal: 10,
              vertical: isDense ? 4 : 8,
            ),
            decoration: BoxDecoration(
              color: context.amped.text.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
              spacing: 6,
              children: [
                Flexible(
                  fit: isExpanded ? FlexFit.tight : FlexFit.loose,
                  child: chosen.isEmpty
                      ? const SizedBox.shrink()
                      : chosen.first.child,
                ),
                const Icon(Icons.unfold_more, size: 16),
              ],
            ),
          ),
        ),
        items: [
          for (final item in choices)
            GlassMenuItem(
              title: (item.child as Text).data ?? "",
              isSelected: item.value == value,
              trailing: item.value == value
                  ? const Icon(Icons.check, size: 18)
                  : null,
              onTap: () => changed(item.value),
            ),
        ],
      );
    }
    final button = DropdownButton<T>(
      value: value,
      items: items,
      onChanged: changed,
      isDense: isDense,
      isExpanded: isExpanded,
      style: style,
    );
    return underline ? button : DropdownButtonHideUnderline(child: button);
  }
}

/// A [PlatformDropdownButton] as a form's field, with a label.
class PlatformDropdownFormField<T> extends StatefulWidget {
  const PlatformDropdownFormField({
    required this.items,
    required this.onChanged,
    this.initialValue,
    this.decoration,
    this.isExpanded = false,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final T? initialValue;
  final List<DropdownMenuItem<T>>? items;
  final ValueChanged<T?>? onChanged;
  final InputDecoration? decoration;
  final bool isExpanded;

  @override
  State<PlatformDropdownFormField<T>> createState() =>
      _PlatformDropdownFormFieldState<T>();
}

class _PlatformDropdownFormFieldState<T>
    extends State<PlatformDropdownFormField<T>> {
  late T? _value = widget.initialValue;

  @override
  void didUpdateWidget(PlatformDropdownFormField<T> old) {
    super.didUpdateWidget(old);
    if (widget.initialValue != old.initialValue) _value = widget.initialValue;
  }

  /// The field's handler, logged.
  ValueChanged<T?>? get _changed =>
      Logged.change(widget.logName, widget.onChanged);

  void _choose(T? value) {
    setState(() => _value = value);
    _changed?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    if (look != PlatformLook.fluent && look != PlatformLook.drawnGlass) {
      return DropdownButtonFormField<T>(
        initialValue: widget.initialValue,
        isExpanded: widget.isExpanded,
        decoration: widget.decoration ?? const InputDecoration(),
        items: widget.items,
        onChanged: _changed,
      );
    }
    final label = widget.decoration?.labelText;
    final button = PlatformDropdownButton<T>(
      value: _value,
      items: widget.items,
      onChanged: widget.onChanged == null ? null : _choose,
      isExpanded: true,
    );
    if (look == PlatformLook.fluent) {
      return label == null
          ? button
          : fluent.InfoLabel(label: label, child: button);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        if (label != null)
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        button,
      ],
    );
  }
}

/// Draws the dropdowns below it without their underline.
class PlatformDropdownButtonHideUnderline extends DropdownButtonHideUnderline {
  const PlatformDropdownButtonHideUnderline({
    required super.child,
    super.key,
  });
}
