import "package:amped_theme/amped_theme.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "forms.dart";
import "glyph.dart";
import "icons.dart";
import "logged.dart";
import "platform_look.dart";

/// A text field in the platform's look. It takes what [TextField] takes, of
/// what the app uses.
class PlatformTextField extends StatelessWidget {
  const PlatformTextField({
    this.controller,
    this.focusNode,
    this.decoration,
    this.style,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.autofillHints,
    this.textCapitalization = TextCapitalization.none,
    this.onChanged,
    this.onSubmitted,
    this.onEditingComplete,
    this.onTapOutside,
    this.autofocus = false,
    this.obscureText = false,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.readOnly = false,
    this.enabled,
    this.maxLines = 1,
    this.minLines,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final InputDecoration? decoration;
  final TextStyle? style;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onEditingComplete;
  final TapRegionCallback? onTapOutside;
  final bool autofocus;
  final bool obscureText;
  final bool autocorrect;
  final bool enableSuggestions;
  final bool readOnly;
  final bool? enabled;
  final int? maxLines;
  final int? minLines;

  /// [onSubmitted], logged. What was typed is text, so it is left out.
  ValueChanged<String>? get _submitted => Logged.change(logName, onSubmitted);

  /// [onEditingComplete], logged where no [onSubmitted] already is.
  VoidCallback? get _completed =>
      Logged.tap(onSubmitted == null ? logName : null, onEditingComplete);

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    if (look == PlatformLook.fluent) return _FluentField(this);
    return TextField(
      controller: controller,
      focusNode: focusNode,
      decoration: _decoration(context, look),
      style: style,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      inputFormatters: inputFormatters,
      autofillHints: autofillHints,
      textCapitalization: textCapitalization,
      onChanged: onChanged,
      onSubmitted: _submitted,
      onEditingComplete: _completed,
      onTapOutside: onTapOutside,
      autofocus: autofocus,
      obscureText: obscureText,
      autocorrect: autocorrect,
      enableSuggestions: enableSuggestions,
      readOnly: readOnly,
      enabled: enabled,
      maxLines: maxLines,
      minLines: minLines,
    );
  }

  InputDecoration? _decoration(BuildContext context, PlatformLook look) {
    final base = decoration ?? const InputDecoration();
    final named = _iconOf(base.prefixIcon);
    final own = named == null
        ? base
        : base.copyWith(prefixIcon: Icon(platformIconFor(named, look)));
    switch (look) {
      case PlatformLook.amped || PlatformLook.yaru || PlatformLook.fluent:
        return decoration == null ? decoration : own;
      case PlatformLook.material:
        return own.copyWith(filled: true, border: const UnderlineInputBorder());
      case PlatformLook.drawnGlass when PlatformGroupedFields.of(context):
        // The box around it frames it; only focus draws an outline.
        final focused = OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: context.amped.accent, width: 2),
        );
        return own.copyWith(
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          focusedBorder: focused,
          contentPadding: const EdgeInsets.all(10),
        );
      case PlatformLook.drawnGlass:
        final rounded = OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        );
        return own.copyWith(
          filled: true,
          fillColor: context.amped.text.withValues(alpha: 0.08),
          border: rounded,
          enabledBorder: rounded,
          focusedBorder: rounded.copyWith(
            borderSide: BorderSide(color: context.amped.accent, width: 2),
          ),
        );
    }
  }
}

/// A [PlatformTextField] that keeps its own text, started from
/// [initialValue].
class PlatformTextFormField extends StatefulWidget {
  const PlatformTextFormField({
    this.initialValue = "",
    this.decoration,
    this.inputFormatters,
    this.onFieldSubmitted,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final String initialValue;
  final InputDecoration? decoration;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onFieldSubmitted;

  @override
  State<PlatformTextFormField> createState() => _PlatformTextFormFieldState();
}

class _PlatformTextFormFieldState extends State<PlatformTextFormField> {
  late final _text = TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PlatformTextField(
    logName: widget.logName,
    controller: _text,
    decoration: widget.decoration,
    inputFormatters: widget.inputFormatters,
    onSubmitted: widget.onFieldSubmitted,
  );
}

/// The icon [widget] names, if it is one.
IconData? _iconOf(Widget? widget) => switch (widget) {
  Icon(:final icon) => icon,
  PlatformGlyph(:final icon) => icon,
  _ => null,
};

class _FluentField extends StatelessWidget {
  const _FluentField(this.field);

  final PlatformTextField field;

  @override
  Widget build(BuildContext context) {
    final label = field.decoration?.labelText;
    final note = field.decoration?.errorText ?? field.decoration?.helperText;
    final prefix = field.decoration?.prefixIcon;
    Widget box = fluent.TextBox(
      controller: field.controller,
      focusNode: field.focusNode,
      placeholder: field.decoration?.hintText,
      style: field.style,
      prefix: _iconOf(prefix) != null
          ? Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Icon(
                platformIconFor(_iconOf(prefix)!, PlatformLook.fluent),
                size: 14,
              ),
            )
          : prefix,
      suffix: switch (field.decoration) {
        InputDecoration(:final suffixIcon?) => suffixIcon,
        InputDecoration(:final suffixText?) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Text(suffixText),
        ),
        _ => null,
      },
      keyboardType: field.keyboardType,
      textInputAction: field.textInputAction,
      inputFormatters: field.inputFormatters,
      autofillHints: field.autofillHints,
      textCapitalization: field.textCapitalization,
      onChanged: field.onChanged,
      onSubmitted: field._submitted,
      onEditingComplete: field._completed,
      onTapOutside: field.onTapOutside,
      autofocus: field.autofocus,
      obscureText: field.obscureText,
      autocorrect: field.autocorrect,
      enableSuggestions: field.enableSuggestions,
      readOnly: field.readOnly,
      enabled: field.enabled ?? field.decoration?.enabled ?? true,
      maxLines: field.maxLines,
      minLines: field.minLines,
    );
    if (note != null) {
      box = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          box,
          Text(
            note,
            style: TextStyle(
              fontSize: 12,
              color: field.decoration?.errorText != null
                  ? Theme.of(context).colorScheme.error
                  : Theme.of(context).hintColor,
            ),
          ),
        ],
      );
    }
    return label == null ? box : fluent.InfoLabel(label: label, child: box);
  }
}
