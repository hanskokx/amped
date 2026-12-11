import "package:amped_website/common/components/section_title.dart";
import "package:amped_website/common/components/shine.dart";
import "package:amped_website/common/styles/button.dart";
import "package:amped_website/common/styles/reveal.dart";
import "package:amped_website/common/styles/wrap.dart";
import "package:amped_website/home/hero/downloads/downloads_section.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// The last word, with a way back to the downloads.
class Closing extends StatelessComponent {
  const Closing({super.key});

  @override
  Component build(BuildContext context) {
    return Wrap([
      Reveal(
        tag: "section",
        styles: Styles(
          padding: Padding.only(top: 112.px, bottom: 72.px),
          textAlign: TextAlign.center,
        ),
        [
          const SectionTitle([Shine("Ready"), Component.text(" when you are.")]),
          Button.primary(const [
            a(href: "#${DownloadsSection.id}", [Component.text("Get Amped")]),
          ]),
        ],
      ),
    ]);
  }
}
