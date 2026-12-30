import "package:amped_website/common/components/chips.dart";
import "package:amped_website/common/components/note.dart";
import "package:amped_website/common/components/section_title.dart";
import "package:amped_website/common/components/shine.dart";
import "package:amped_website/common/styles/reveal.dart";
import "package:amped_website/home/features/audio_format.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// The kinds of file Amped plays.
class FormatsSection extends StatelessComponent {
  const FormatsSection({super.key});

  @override
  Component build(BuildContext context) {
    return Reveal(
      tag: "section",
      styles: Styles(
        padding: Padding.only(top: 96.px, bottom: Unit.zero),
        textAlign: TextAlign.center,
      ),
      [
        const SectionTitle([Component.text("Nearly every "), Shine("format.")]),
        Chips(
          AudioFormat.values,
          justify: JustifyContent.center,
          maxWidth: 760.px,
          margin: Margin.only(top: 24.px, left: Unit.auto, right: Unit.auto),
        ),
        const Note(
          p([
            Component.text(
              "Speex plays on Windows and Linux only. Phones and tablets play "
              "every other audio format here, plus AAC (M4A and M4B).",
            ),
          ]),
        ),
      ],
    );
  }
}
