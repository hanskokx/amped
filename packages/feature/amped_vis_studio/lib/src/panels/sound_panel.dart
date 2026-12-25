import "package:flutter/widgets.dart";

import "../audio/audio.dart";
import "../model/backend.dart";
import "../theme/colors.dart";
import "../theme/icons.dart";
import "../theme/text.dart";
import "../ui/buttons.dart";
import "../ui/fields.dart";
import "../ui/menu.dart";
import "../ui/panel.dart";
import "../ui/scope.dart";

/// What the preview reacts to: a demo signal, a file or the microphone, and
/// whether it is heard.
class SoundPanel extends StatelessWidget {
  const SoundPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.of(context);
    final audio = controller.audio;
    return ListenableBuilder(
      listenable: Listenable.merge([controller, audio]),
      builder: (context, _) {
        final microphone = audio.source == SoundSource.microphone;
        final live = audio.source == SoundSource.live;
        return StudioPanel(
          title: "Sound",
          children: [
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Hint(controller.soundStatus),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: StudioDropdown<String>(
                label: switch (audio.source) {
                  SoundSource.demo => "Demo signal",
                  SoundSource.file => audio.fileName ?? "Your file",
                  SoundSource.microphone => "Microphone",
                  SoundSource.live => "Currently playing track",
                },
                semanticLabel: "What the preview reacts to",
                entries: [
                  StudioMenuEntry(
                    value: "demo",
                    label: "Demo signal",
                    icon: StudioIcon.play,
                    radio: true,
                    check: audio.source == SoundSource.demo
                        ? StudioCheck.checked
                        : StudioCheck.none,
                  ),
                  if (audio.canFollowApp)
                    StudioMenuEntry(
                      value: "live",
                      label: "Currently playing track",
                      icon: StudioIcon.audioFile,
                      radio: true,
                      check: live ? StudioCheck.checked : StudioCheck.none,
                    ),
                  if (audio.hasFile)
                    StudioMenuEntry(
                      value: "file",
                      label: audio.fileName ?? "Your file",
                      icon: StudioIcon.audioFile,
                      radio: true,
                      check: audio.source == SoundSource.file
                          ? StudioCheck.checked
                          : StudioCheck.none,
                    ),
                  if (audio.canUseMicrophone)
                    StudioMenuEntry(
                      value: "microphone",
                      label: "Microphone",
                      icon: StudioIcon.microphone,
                      radio: true,
                      check: microphone
                          ? StudioCheck.checked
                          : StudioCheck.none,
                    ),
                  if (controller.features.soundFiles) ...const [
                    StudioMenuEntry.separator(),
                    StudioMenuEntry(
                      value: "choose",
                      label: "Choose audio file…",
                      icon: StudioIcon.open,
                    ),
                  ],
                ],
                onSelected: (value) {
                  switch (value) {
                    case "demo":
                      audio.use(SoundSource.demo);
                      controller.clearSoundNote();
                    case "live":
                      audio.use(SoundSource.live);
                      controller.clearSoundNote();
                    case "file":
                      audio.use(SoundSource.file);
                      controller.clearSoundNote();
                    case "microphone":
                      controller.useMicrophone();
                    case "choose":
                      controller.chooseSound();
                  }
                },
              ),
            ),
            if (audio.canHear && !live) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  "Volume",
                  style: AmpedText.rem(0.85, color: context.amped.muted),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  children: [
                    StudioButton(
                      label: audio.audible ? "Turn sound off" : "Turn sound on",
                      icon: StudioIcon.soundOff,
                      pressedIcon: StudioIcon.soundOn,
                      pressed: audio.audible,
                      iconOnly: true,
                      onPressed: microphone
                          ? null
                          : () => audio.setAudible(!audio.audible),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: StudioSlider(
                        value: (audio.volume * 100).round(),
                        min: 0,
                        max: 100,
                        semanticLabel: "Volume",
                        onChanged: microphone || !audio.audible
                            ? null
                            : (value) => audio.setVolume(value / 100),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (controller.features.soundHint.isNotEmpty)
              Hint(controller.features.soundHint),
          ],
        );
      },
    );
  }
}
