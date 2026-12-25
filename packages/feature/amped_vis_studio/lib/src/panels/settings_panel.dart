import "package:amped_preset/amped_preset.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

import "../model/backend.dart";
import "../model/session.dart";
import "../theme/icons.dart";
import "../ui/buttons.dart";
import "../ui/fields.dart";
import "../ui/menu.dart";
import "../ui/panel.dart";
import "color_picker.dart";

/// The preset's own controls, made from what the preset asks for, besides
/// the title that Amped shows over a visualizer.
class SettingsPanel extends StatelessWidget {
  const SettingsPanel({required this.session, super.key});

  final StudioSession session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final controls = session.preset?.controls ?? const <PresetControl>[];
        return StudioPanel(
          title: "Settings",
          action: StudioButton(
            label: "Reset",
            icon: StudioIcon.restart,
            compact: true,
            // Nothing to reset until a setting changes.
            onPressed: session.settingsDiffer ? session.resetSettings : null,
          ),
          children: [
            for (final control in controls)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _Control(
                  key: ValueKey("${session.running.hashCode}/${control.id}"),
                  session: session,
                  control: control,
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: StudioCheckbox(
                value: session.titleShown,
                onChanged: (on) => session.setTitleShown(value: on),
                label: "Show song title",
                style: AmpedText.rem(0.9, color: context.amped.text),
              ),
            ),
            _SampleTitle(session: session),
          ],
        );
      },
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AmpedText.rem(0.9, color: context.amped.text),
  );
}

class _Control extends StatelessWidget {
  const _Control({required this.session, required this.control, super.key});

  final StudioSession session;
  final PresetControl control;

  @override
  Widget build(BuildContext context) {
    final current = session.valueOf(control);
    switch (control.kind) {
      case PresetControlKind.slider:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Label(control.label),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: StudioSlider(
                    value: current,
                    min: control.min,
                    max: control.max,
                    semanticLabel: control.label,
                    onChanged: (value) => session.set(control.id, value),
                  ),
                ),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 30),
                  child: Text(
                    "$current",
                    textAlign: TextAlign.right,
                    style: AmpedText.rem(0.9).copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      case PresetControlKind.toggle:
        return StudioCheckbox(
          value: current != 0,
          onChanged: (on) => session.set(control.id, on ? 1 : 0),
          label: control.label,
          style: AmpedText.rem(0.9, color: context.amped.text),
        );
      case PresetControlKind.choice:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Label(control.label),
            const SizedBox(height: 4),
            StudioDropdown<int>(
              label: current >= 0 && current < control.options.length
                  ? control.options[current]
                  : "",
              semanticLabel: control.label,
              entries: [
                for (final (i, option) in control.options.indexed)
                  StudioMenuEntry(
                    value: i,
                    label: option,
                    radio: true,
                    check: i == current
                        ? StudioCheck.checked
                        : StudioCheck.none,
                  ),
              ],
              onSelected: (index) => session.set(control.id, index),
            ),
          ],
        );
      case PresetControlKind.color:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Label(control.label),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: ColorControl(
                value: current,
                semanticLabel: control.label,
                onChanged: (value) => session.set(control.id, value),
              ),
            ),
          ],
        );
    }
  }
}

/// The title the preview shows, which a host that has no song of its own
/// makes up, and the means of seeing it come in again.
class _SampleTitle extends StatefulWidget {
  const _SampleTitle({required this.session});

  final StudioSession session;

  @override
  State<_SampleTitle> createState() => _SampleTitleState();
}

class _SampleTitleState extends State<_SampleTitle> {
  late final TextEditingController _field = TextEditingController(
    text: widget.session.document.sampleTitle,
  );

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Label("Sample title"),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: AmpedTextField(
                controller: _field,
                maxLength: 200,
                semanticLabel: "Sample title",
                onChanged: session.setSampleTitle,
              ),
            ),
            const SizedBox(width: 10),
            StudioButton(
              label: "Show again",
              icon: StudioIcon.replay,
              onPressed: session.replayTitle,
            ),
          ],
        ),
      ],
    );
  }
}
