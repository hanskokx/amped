import "dart:async";
import "dart:math";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../editor/color_popup.dart";
import "../generated/skin_studio_localizations.dart";
import "bitmap_document.dart";
import "color_swatch.dart";
import "layer_style.dart";

/// What an effect is called.
String effectName(SkinStudioLocalizations l10n, EffectKind kind) =>
    switch (kind) {
      EffectKind.bevel => l10n.skinStudioEffectBevel,
      EffectKind.stroke => l10n.skinStudioEffectStroke,
      EffectKind.innerShadow => l10n.skinStudioEffectInnerShadow,
      EffectKind.innerGlow => l10n.skinStudioEffectInnerGlow,
      EffectKind.satin => l10n.skinStudioEffectSatin,
      EffectKind.colorOverlay => l10n.skinStudioEffectColorOverlay,
      EffectKind.gradientOverlay => l10n.skinStudioEffectGradientOverlay,
      EffectKind.outerGlow => l10n.skinStudioEffectOuterGlow,
      EffectKind.dropShadow => l10n.skinStudioEffectDropShadow,
    };

/// Chooses the effects of the active layer, beside the picture, which shows
/// them as they are chosen. With [kind], that effect is turned on and its
/// settings shown. Kept, they are one step to undo. [onPreview] shows a change
/// without writing it, and [onChange] writes what is kept.
Future<void> showLayerStyle(
  BuildContext context, {
  required BitmapDocument document,
  required ValueChanged<VoidCallback> onChange,
  required ValueChanged<VoidCallback> onPreview,
  required String name,
  EffectKind? kind,
}) async {
  if (document.locked) return;
  final index = document.active;
  final before = document.layers[index].style;
  var chosen = before;
  void preview(LayerStyle? style) {
    chosen = style;
    onPreview(() => document.previewStyle(index, style));
  }

  final l10n = SkinStudioLocalizations.of(context);
  final kept =
      await showGeneralDialog<bool>(
        context: context,
        barrierColor: const Color(0x00000000),
        barrierLabel: l10n.skinStudioCancel,
        transitionDuration: Duration.zero,
        pageBuilder: (dialog, _, _) => Localizations.override(
          context: context,
          delegates: const [SkinStudioLocalizations.delegate],
          child: StudioBrightness(
            child: _StyleDialog(
              name: name,
              style: before,
              kind: kind,
              // With the preview off, the picture is as it was.
              onPreview: (style, {required shown}) {
                preview(shown ? style : before);
                chosen = style;
              },
            ),
          ),
        ),
      ) ??
      false;
  final after = chosen;
  onChange(() {
    document.previewStyle(index, before);
    if (kept) {
      document
        ..active = index
        ..setStyle(after);
    }
  });
}

class _StyleDialog extends StatefulWidget {
  const _StyleDialog({
    required this.name,
    required this.style,
    required this.kind,
    required this.onPreview,
  });

  /// The layer's name, for the title.
  final String name;
  final LayerStyle? style;
  final EffectKind? kind;
  final void Function(LayerStyle?, {required bool shown}) onPreview;

  @override
  State<_StyleDialog> createState() => _StyleDialogState();
}

class _StyleDialogState extends State<_StyleDialog> {
  late Map<EffectKind, LayerEffect> _effects = {...?widget.style?.effects};
  late EffectKind _shown =
      widget.kind ?? _effects.keys.firstOrNull ?? EffectKind.dropShadow;

  @override
  void initState() {
    super.initState();
    if (widget.kind case final kind?) {
      // Asked for by name, it is wanted.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _turn(kind, on: true);
      });
    }
  }

  bool _previewing = true;

  void _put(LayerEffect effect) {
    setState(() {
      _effects = {..._effects, effect.kind: effect};
      _shown = effect.kind;
    });
    _show();
  }

  void _show() => widget.onPreview(
    _effects.isEmpty ? widget.style : LayerStyle(_effects),
    shown: _previewing,
  );

  void _turn(EffectKind kind, {required bool on}) => _put(
    (_effects[kind] ?? LayerEffect.of(kind)).copyWith(enabled: on),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    final effect = _effects[_shown] ?? LayerEffect.of(_shown);
    final kind = _shown;
    final shadow =
        kind == EffectKind.dropShadow || kind == EffectKind.innerShadow;
    final glow = kind == EffectKind.outerGlow || kind == EffectKind.innerGlow;
    final overlay =
        kind == EffectKind.colorOverlay || kind == EffectKind.gradientOverlay;
    final settings = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(effectName(l10n, kind), style: theme.textTheme.titleSmall),
        _ColorSetting(
          switch (kind) {
            EffectKind.gradientOverlay => l10n.skinStudioGradientFrom,
            EffectKind.bevel => l10n.skinStudioBevelLight,
            _ => l10n.skinStudioColor,
          },
          effect.color,
          (value) => _put(effect.copyWith(color: value, enabled: true)),
        ),
        if (kind == EffectKind.gradientOverlay || kind == EffectKind.bevel)
          _ColorSetting(
            kind == EffectKind.bevel
                ? l10n.skinStudioBevelShade
                : l10n.skinStudioGradientTo,
            effect.color2,
            (value) => _put(effect.copyWith(color2: value, enabled: true)),
          ),
        if (kind != EffectKind.bevel)
          StudioDropdown<LayerBlend>(
            label: _blendName(l10n, effect.blend),
            semanticLabel: l10n.skinStudioBlend,
            dense: true,
            entries: [
              for (final blend in LayerBlend.values)
                StudioMenuEntry(value: blend, label: _blendName(l10n, blend)),
            ],
            onSelected: (blend) =>
                _put(effect.copyWith(blend: blend, enabled: true)),
          ),
        _Setting(
          "%",
          l10n.skinStudioOpacityLabel,
          effect.opacity * 100,
          100,
          (v) => _put(effect.copyWith(opacity: v / 100, enabled: true)),
        ),
        if (shadow ||
            kind == EffectKind.satin ||
            kind == EffectKind.bevel ||
            kind == EffectKind.gradientOverlay)
          _Setting(
            "°",
            l10n.skinStudioEffectAngle,
            effect.angle,
            360,
            (v) => _put(effect.copyWith(angle: v, enabled: true)),
          ),
        if (shadow || kind == EffectKind.satin)
          _Setting(
            "px",
            l10n.skinStudioEffectDistance,
            effect.distance,
            30,
            (v) => _put(effect.copyWith(distance: v, enabled: true)),
          ),
        if (!overlay)
          _Setting(
            "px",
            l10n.skinStudioEffectSize,
            effect.size,
            30,
            (v) => _put(effect.copyWith(size: v, enabled: true)),
          ),
        if (shadow || glow)
          _Setting(
            "%",
            l10n.skinStudioEffectSpread,
            effect.spread * 100,
            100,
            (v) => _put(effect.copyWith(spread: v / 100, enabled: true)),
          ),
        if (kind == EffectKind.stroke)
          StudioDropdown<StrokePosition>(
            label: _positionName(l10n, effect.position),
            semanticLabel: l10n.skinStudioStrokePosition,
            dense: true,
            entries: [
              for (final position in StrokePosition.values)
                StudioMenuEntry(
                  value: position,
                  label: _positionName(l10n, position),
                ),
            ],
            onSelected: (position) =>
                _put(effect.copyWith(position: position, enabled: true)),
          ),
      ],
    );

    final list = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final each in EffectKind.values)
          ColoredBox(
            color: each == kind
                ? theme.colorScheme.primary.withValues(alpha: 0.2)
                : const Color(0x00000000),
            child: Row(
              children: [
                PlatformIconButton(
                  tooltip: _effects[each]?.enabled ?? false
                      ? l10n.skinStudioTurnOffEffect(effectName(l10n, each))
                      : l10n.skinStudioTurnOnEffect(effectName(l10n, each)),
                  visualDensity: VisualDensity.compact,
                  icon: PlatformGlyph(
                    _effects[each]?.enabled ?? false
                        ? Icons.check_box
                        : Icons.check_box_outline_blank,
                    size: 16,
                  ),
                  onPressed: () =>
                      _turn(each, on: !(_effects[each]?.enabled ?? false)),
                ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    // Picking one by its name turns it on.
                    onTap: () => _turn(each, on: true),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(effectName(l10n, each)),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(false),
      },
      child: Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: PlatformMaterial(
            elevation: 8,
            borderRadius: BorderRadius.circular(8),
            color: theme.colorScheme.surfaceContainerHighest,
            child: DefaultTextStyle.merge(
              style: AmpedText.rem(0.85, color: context.amped.text),
              child: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 12,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.skinStudioLayerStyleTitle(widget.name),
                        style: theme.textTheme.titleMedium,
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 12,
                        children: [
                          SizedBox(width: 180, child: list),
                          Expanded(child: settings),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        spacing: 8,
                        children: [
                          PlatformCheckbox(
                            value: _previewing,
                            onChanged: (on) {
                              setState(() => _previewing = on ?? true);
                              _show();
                            },
                          ),
                          Text(l10n.skinStudioPreviewStyle),
                          const Spacer(),
                          StudioButton(
                            label: l10n.skinStudioCancel,
                            onPressed: () => Navigator.of(context).pop(false),
                          ),
                          StudioButton(
                            label: l10n.skinStudioOk,
                            autofocus: true,
                            primary: true,
                            onPressed: () => Navigator.of(context).pop(true),
                          ),
                        ],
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

String _positionName(SkinStudioLocalizations l10n, StrokePosition position) =>
    switch (position) {
      StrokePosition.outside => l10n.skinStudioStrokeOutside,
      StrokePosition.inside => l10n.skinStudioStrokeInside,
      StrokePosition.center => l10n.skinStudioStrokeCenter,
    };

String _blendName(SkinStudioLocalizations l10n, LayerBlend blend) =>
    switch (blend) {
      LayerBlend.normal => l10n.skinStudioBlendNormal,
      LayerBlend.multiply => l10n.skinStudioBlendMultiply,
      LayerBlend.screen => l10n.skinStudioBlendScreen,
      LayerBlend.overlay => l10n.skinStudioBlendOverlay,
      LayerBlend.darken => l10n.skinStudioBlendDarken,
      LayerBlend.lighten => l10n.skinStudioBlendLighten,
    };

/// A color of an effect, shown to be chosen.
class _ColorSetting extends StatelessWidget {
  const _ColorSetting(this.label, this.value, this.onChanged);

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      Expanded(child: Text(label)),
      Builder(
        builder: (context) => PaintSwatch(
          color: value,
          label: label,
          onTap: () {
            final box = context.findRenderObject()! as RenderBox;
            unawaited(
              showColorPopup(
                context,
                anchor: box.localToGlobal(Offset.zero) & box.size,
                color: value,
                onChanged: onChanged,
              ),
            );
          },
        ),
      ),
    ],
  );
}

/// A number of an effect, slid or typed.
class _Setting extends StatefulWidget {
  const _Setting(this.unit, this.label, this.value, this.max, this.onChanged);

  final String unit;
  final String label;
  final double value;
  final int max;
  final ValueChanged<double> onChanged;

  @override
  State<_Setting> createState() => _SettingState();
}

class _SettingState extends State<_Setting> {
  late final _text = TextEditingController(text: _shown);
  final _focus = FocusNode();

  String get _shown => "${widget.value.round()}";

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _text.text = _shown;
    });
  }

  @override
  void didUpdateWidget(_Setting old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus || int.tryParse(_text.text) != widget.value.round()) {
      _text.text = _shown;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(widget.label),
      Row(
        spacing: 8,
        children: [
          Expanded(
            child: StudioSlider(
              value: widget.value.round().clamp(0, widget.max),
              min: 0,
              max: widget.max,
              semanticLabel: widget.label,
              onChanged: (v) => widget.onChanged(v.toDouble()),
            ),
          ),
          SizedBox(
            width: 64,
            child: PlatformTextField(
              key: ValueKey(("effect number", widget.label)),
              controller: _text,
              focusNode: _focus,
              style: AmpedText.rem(0.8, color: context.amped.text),
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3),
              ],
              // Taken as it is typed, so that OK keeps it.
              onChanged: (text) {
                final typed = int.tryParse(text);
                if (typed != null) {
                  widget.onChanged(min(typed, widget.max).toDouble());
                }
              },
              decoration: InputDecoration(
                isDense: true,
                suffixText: widget.unit,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 6,
                ),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
