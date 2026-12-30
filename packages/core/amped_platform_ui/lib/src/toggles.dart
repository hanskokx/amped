import "package:cupertino_ui/cupertino_ui.dart"
    show CupertinoCheckbox, CupertinoRadio;
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:material_ui/material_ui.dart";
import "package:yaru/widgets.dart";

import "controls.dart";
import "logged.dart";
import "platform_look.dart";

/// A checkbox in the platform's look.
class PlatformCheckbox extends StatelessWidget {
  const PlatformCheckbox({
    required this.value,
    required this.onChanged,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final bool? value;
  final ValueChanged<bool?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final changed = Logged.change(logName, onChanged);
    return switch (PlatformLookScope.of(context)) {
      PlatformLook.amped || PlatformLook.material => Checkbox(
        value: value,
        tristate: value == null,
        onChanged: changed,
      ),
      PlatformLook.drawnGlass => CupertinoCheckbox(
        value: value,
        tristate: value == null,
        activeColor: Theme.of(context).colorScheme.primary,
        onChanged: changed,
      ),
      PlatformLook.fluent => fluent.Checkbox(
        checked: value,
        onChanged: changed,
      ),
      PlatformLook.yaru => YaruCheckbox(
        value: value,
        tristate: value == null,
        onChanged: changed,
      ),
    };
  }
}

/// The radio buttons below it, of which one is chosen. It is the control that
/// is logged: a radio button has no handler of its own.
class PlatformRadioGroup<T> extends StatelessWidget {
  /// Makes the radio buttons in [child] choose [groupValue] among them.
  const PlatformRadioGroup({
    required this.groupValue,
    required this.onChanged,
    required this.child,
    this.logName,
    super.key,
  });

  /// The chosen value, or null for none.
  final T? groupValue;

  /// Called with the value the user picks.
  final ValueChanged<T?> onChanged;

  /// What holds the radio buttons.
  final Widget child;

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;

  @override
  Widget build(BuildContext context) => RadioGroup<T>(
    groupValue: groupValue,
    onChanged: Logged.change(logName, onChanged)!,
    child: child,
  );
}

/// A radio button for [value], in the [RadioGroup] around it.
class PlatformRadio<T> extends StatelessWidget {
  const PlatformRadio({required this.value, this.enabled = true, super.key});

  final T value;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final group = RadioGroup.maybeOf<T>(context);
    final onChanged = enabled ? group?.onChanged : null;
    return switch (PlatformLookScope.of(context)) {
      PlatformLook.amped || PlatformLook.material => Radio<T>(
        value: value,
        enabled: enabled,
      ),
      PlatformLook.drawnGlass => CupertinoRadio<T>(
        value: value,
        enabled: enabled,
        activeColor: Theme.of(context).colorScheme.primary,
      ),
      PlatformLook.fluent => fluent.RadioButton<T>(
        value: value,
        enabled: enabled,
      ),
      // Yaru refuses a null value, which "any" choices have, so each value
      // goes in a record.
      PlatformLook.yaru => YaruRadio<(T?,)>(
        value: (value,),
        groupValue: group == null ? null : (group.groupValue,),
        onChanged: onChanged == null ? null : (_) => onChanged(value),
      ),
    };
  }
}

/// A row with a checkbox. It takes what [CheckboxListTile] takes, of what the
/// app uses.
class PlatformCheckboxListTile extends StatelessWidget {
  const PlatformCheckboxListTile({
    required this.value,
    required this.onChanged,
    this.title,
    this.subtitle,
    this.secondary,
    this.dense,
    this.contentPadding,
    this.controlAffinity,
    this.visualDensity,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final bool? value;
  final ValueChanged<bool?>? onChanged;
  final Widget? title;
  final Widget? subtitle;
  final Widget? secondary;
  final bool? dense;
  final EdgeInsetsGeometry? contentPadding;
  final ListTileControlAffinity? controlAffinity;
  final VisualDensity? visualDensity;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final changed = Logged.change(logName, onChanged);
    if (look == PlatformLook.amped || look == PlatformLook.material) {
      return CheckboxListTile(
        value: value,
        tristate: value == null,
        onChanged: changed,
        title: title,
        subtitle: subtitle,
        secondary: secondary,
        dense: dense,
        contentPadding: contentPadding,
        controlAffinity: controlAffinity,
        visualDensity: visualDensity,
      );
    }
    // Apple's settings turn things on with a switch at the end of the row.
    final apple = look == PlatformLook.drawnGlass && value != null;
    return _Row(
      control: apple
          ? IgnorePointer(
              ignoring: changed == null,
              child: Opacity(
                opacity: changed == null ? 0.4 : 1,
                child: PlatformSwitch(
                  value: value!,
                  onChanged: changed ?? (_) {},
                ),
              ),
            )
          : PlatformCheckbox(value: value, onChanged: changed),
      controlFirst:
          !apple && controlAffinity == ListTileControlAffinity.leading,
      onTap: changed == null ? null : () => changed(!(value ?? false)),
      title: title,
      subtitle: subtitle,
      secondary: secondary,
      dense: dense,
      contentPadding: contentPadding,
      visualDensity: visualDensity,
    );
  }
}

/// A row with a switch. It takes what [SwitchListTile] takes, of what the app
/// uses.
class PlatformSwitchListTile extends StatelessWidget {
  const PlatformSwitchListTile({
    required this.value,
    required this.onChanged,
    this.title,
    this.subtitle,
    this.secondary,
    this.dense,
    this.contentPadding,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget? title;
  final Widget? subtitle;
  final Widget? secondary;
  final bool? dense;
  final EdgeInsetsGeometry? contentPadding;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final changed = Logged.change(logName, onChanged);
    if (look == PlatformLook.amped || look == PlatformLook.material) {
      return SwitchListTile(
        value: value,
        onChanged: changed,
        title: title,
        subtitle: subtitle,
        secondary: secondary,
        dense: dense,
        contentPadding: contentPadding,
      );
    }
    // The libraries' switches have no off state of their own to show.
    return _Row(
      control: IgnorePointer(
        ignoring: changed == null,
        child: Opacity(
          opacity: changed == null ? 0.4 : 1,
          child: PlatformSwitch(value: value, onChanged: changed ?? (_) {}),
        ),
      ),
      onTap: changed == null ? null : () => changed(!value),
      title: title,
      subtitle: subtitle,
      secondary: secondary,
      dense: dense,
      contentPadding: contentPadding,
    );
  }
}

/// A row with a radio button, in a [RadioGroup]. It takes what
/// [RadioListTile] takes, of what the app uses.
class PlatformRadioListTile<T> extends StatelessWidget {
  const PlatformRadioListTile({
    required this.value,
    this.title,
    this.subtitle,
    this.secondary,
    this.enabled,
    this.selected = false,
    this.dense,
    this.contentPadding,
    this.shape,
    super.key,
  });

  final T value;
  final Widget? title;
  final Widget? subtitle;
  final Widget? secondary;
  final bool? enabled;
  final bool selected;
  final bool? dense;
  final EdgeInsetsGeometry? contentPadding;
  final ShapeBorder? shape;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    if (look == PlatformLook.amped || look == PlatformLook.material) {
      return RadioListTile<T>(
        value: value,
        title: title,
        subtitle: subtitle,
        secondary: secondary,
        enabled: enabled,
        selected: selected,
        dense: dense,
        contentPadding: contentPadding,
        shape: shape,
      );
    }
    final group = RadioGroup.maybeOf<T>(context);
    final on = enabled ?? true;
    return _Row(
      control: PlatformRadio<T>(value: value, enabled: on),
      controlFirst: true,
      onTap: on && group != null ? () => group.onChanged(value) : null,
      enabled: on,
      selected: selected,
      shape: shape,
      title: title,
      subtitle: subtitle,
      secondary: secondary,
      dense: dense,
      contentPadding: contentPadding,
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.control,
    required this.onTap,
    this.controlFirst = false,
    this.enabled,
    this.selected = false,
    this.shape,
    this.title,
    this.subtitle,
    this.secondary,
    this.dense,
    this.contentPadding,
    this.visualDensity,
  });

  final Widget control;
  final VoidCallback? onTap;
  final bool controlFirst;
  final bool? enabled;
  final bool selected;
  final ShapeBorder? shape;
  final Widget? title;
  final Widget? subtitle;
  final Widget? secondary;
  final bool? dense;
  final EdgeInsetsGeometry? contentPadding;
  final VisualDensity? visualDensity;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: ListTile(
      leading: controlFirst ? control : secondary,
      trailing: controlFirst ? secondary : control,
      title: title,
      subtitle: subtitle,
      dense: dense,
      contentPadding: contentPadding,
      visualDensity: visualDensity,
      shape: shape,
      selected: selected,
      enabled: enabled ?? onTap != null,
      onTap: onTap,
    ),
  );
}
