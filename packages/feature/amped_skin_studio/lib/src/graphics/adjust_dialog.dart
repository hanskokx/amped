import "dart:async";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

/// One setting of an adjustment.
class AdjustSetting {
  const AdjustSetting(
    this.label, {
    this.min = -100,
    this.max = 100,
    this.at = 0,
  });

  final String label;
  final int min;
  final int max;
  final int at;
}

/// Sliders for an adjustment, beside the picture so that it shows what they
/// do as they move. True when it is to be kept.
Future<bool> showAdjustDialog(
  BuildContext context, {
  required String title,
  required List<AdjustSetting> settings,
  required ValueChanged<List<int>> onPreview,
  required String confirm,
  required String cancel,
}) async =>
    await showGeneralDialog<bool>(
      context: context,
      barrierColor: const Color(0x00000000),
      transitionDuration: Duration.zero,
      pageBuilder: (context, _, _) => StudioBrightness(
        child: _AdjustDialog(
          title: title,
          settings: settings,
          onPreview: onPreview,
          confirm: confirm,
          cancel: cancel,
        ),
      ),
    ) ??
    false;

class _AdjustDialog extends StatefulWidget {
  const _AdjustDialog({
    required this.title,
    required this.settings,
    required this.onPreview,
    required this.confirm,
    required this.cancel,
  });

  final String title;
  final List<AdjustSetting> settings;
  final ValueChanged<List<int>> onPreview;
  final String confirm;
  final String cancel;

  @override
  State<_AdjustDialog> createState() => _AdjustDialogState();
}

class _AdjustDialogState extends State<_AdjustDialog> {
  late final List<int> _values = [for (final s in widget.settings) s.at];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.topRight,
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: PlatformMaterial(
          elevation: 8,
          borderRadius: BorderRadius.circular(8),
          color: theme.colorScheme.surfaceContainerHighest,
          child: SizedBox(
            width: 280,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.title, style: theme.textTheme.titleSmall),
                  for (final (i, setting) in widget.settings.indexed) ...[
                    const SizedBox(height: 8),
                    Text("${setting.label}: ${_values[i]}"),
                    Semantics(
                      label: setting.label,
                      child: PlatformSlider(
                        key: ValueKey(("adjust", i)),
                        value: _values[i].toDouble(),
                        min: setting.min.toDouble(),
                        max: setting.max.toDouble(),
                        onChanged: (value) {
                          setState(() => _values[i] = value.round());
                          widget.onPreview(List.of(_values));
                        },
                      ),
                    ),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    spacing: 8,
                    children: [
                      StudioButton(
                        label: widget.cancel,
                        onPressed: () => Navigator.of(context).pop(false),
                      ),
                      StudioButton(
                        label: widget.confirm,
                        autofocus: true,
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
    );
  }
}
