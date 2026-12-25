import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_vis/amped_vis.dart";
import "package:material_ui/material_ui.dart";

import "../generated/visualization_localizations.dart";

/// A preset module's settings, laid out from what it describes. Changes are
/// made to [module] as they happen; [onChanged] says when one was.
class VisSettings extends StatefulWidget {
  const VisSettings({
    required this.module,
    required this.onChanged,
    super.key,
  });

  final VisModule module;
  final VoidCallback onChanged;

  @override
  State<VisSettings> createState() => _VisSettingsState();
}

class _VisSettingsState extends State<VisSettings> {
  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      delegates: const [VisualizationLocalizations.delegate],
      child: Builder(
        builder: (context) {
          final l10n = VisualizationLocalizations.of(context);
          final module = widget.module;
          final settings = [
            // The host's own switch, apart from what the module declares.
            if (module is VisTitledModule)
              VisToggleSetting(
                l10n.visShowSongTitle,
                value: () => module.showTitle,
                onChanged: (value) => module.showTitle = value,
              ),
            ...module.settings,
          ];
          if (settings.isEmpty) return Text(l10n.pluginNoConfiguration);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final setting in settings)
                _SettingRow(
                  setting: setting,
                  onChanged: () {
                    setState(() {});
                    widget.onChanged();
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.setting, required this.onChanged});

  final VisSetting setting;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final small = Theme.of(context).textTheme.bodySmall;
    final setting = this.setting;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: switch (setting) {
        VisSliderSetting() => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(setting.label),
            Row(
              children: [
                SizedBox(
                  width: 40,
                  child: Text(setting.minLabel ?? "", style: small),
                ),
                Expanded(
                  child: Slider(
                    min: setting.min.toDouble(),
                    max: setting.max.toDouble(),
                    value: setting
                        .value()
                        .clamp(setting.min, setting.max)
                        .toDouble(),
                    label: "${setting.value()}",
                    onChanged: (v) {
                      setting.onChanged(v.round());
                      onChanged();
                    },
                  ),
                ),
                SizedBox(
                  width: 40,
                  child: Text(
                    setting.maxLabel ?? "",
                    style: small,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          ],
        ),
        VisToggleSetting() => PlatformCheckboxListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(setting.label),
          value: setting.value(),
          onChanged: (v) {
            setting.onChanged(v ?? false);
            onChanged();
          },
        ),
        VisChoiceSetting() => Row(
          children: [
            Expanded(child: Text(setting.label)),
            PlatformDropdownButton<int>(
              value: setting.value(),
              items: [
                for (final (i, option) in setting.options.indexed)
                  DropdownMenuItem(value: i, child: Text(option)),
              ],
              onChanged: (i) {
                if (i == null) return;
                setting.onChanged(i);
                onChanged();
              },
            ),
          ],
        ),
        VisColorSetting() => Row(
          children: [
            Expanded(child: Text(setting.label)),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: _Swatch(
                color: setting.value(),
                onPicked: (picked) {
                  setting.onChanged(picked);
                  onChanged();
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: TextButton(
                onPressed: () {
                  setting.onDefault();
                  onChanged();
                },
                child: Text(localizations.defaults),
              ),
            ),
          ],
        ),
      },
    );
  }
}

/// A color swatch that opens a picker (the original's `ChooseColor`).
class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.onPicked});

  final int color;
  final ValueChanged<int> onPicked;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () async {
        // A DialogRoute, not showDialog: with windowing on, showDialog opens
        // a native window that macOS leaves at 0x0, an invisible modal.
        final picked = await Navigator.of(context).push(
          DialogRoute<int>(
            context: context,
            builder: platformDialogBuilder(
              context,
              (context) => _ColorPickerDialog(initial: color),
            ),
          ),
        );
        if (picked != null) onPicked(picked);
      },
      child: Container(
        width: 22,
        height: 18,
        decoration: BoxDecoration(
          color: Color(0xFF000000 | color),
          border: Border.all(color: const Color(0xFF808080)),
        ),
      ),
    );
  }
}

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.initial});

  final int initial;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late final List<int> _rgb = [
    widget.initial >> 16 & 0xff,
    widget.initial >> 8 & 0xff,
    widget.initial & 0xff,
  ];

  int get _value => _rgb[0] << 16 | _rgb[1] << 8 | _rgb[2];

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return PlatformDialog(
      title: Text(localizations.color),
      content: SizedBox(
        width: 260,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(height: 32, color: Color(0xFF000000 | _value)),
            for (final (i, name) in [
              localizations.red,
              localizations.green,
              localizations.blue,
            ].indexed)
              Row(
                children: [
                  SizedBox(width: 48, child: Text(name)),
                  Expanded(
                    child: Slider(
                      max: 255,
                      value: _rgb[i].toDouble(),
                      onChanged: (v) => setState(() => _rgb[i] = v.round()),
                    ),
                  ),
                  SizedBox(width: 32, child: Text("${_rgb[i]}")),
                ],
              ),
          ],
        ),
      ),
      actions: [
        PlatformDialogButton(
          onPressed: () => Navigator.pop(context),
          child: Text(localizations.cancel),
        ),
        PlatformDialogButton(
          primary: true,
          onPressed: () => Navigator.pop(context, _value),
          child: Text(localizations.ok),
        ),
      ],
    );
  }
}
