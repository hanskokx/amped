import "package:amped_website/common/download/download.dart";
import "package:amped_website/common/platform/arch.dart";
import "package:amped_website/common/platform/os.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class ArchBadge extends StatelessComponent {
  final Arch? arch;
  final Os? os;

  const ArchBadge(this.arch, this.os, {super.key});

  @override
  Component build(BuildContext context) {
    String archString = arch?.name ?? "Universal";
    if (os == null) {
      archString = "Source";
    } else if (os == Os.webos) {
      // Says how old it is, where the others say what processor they're for.
      archString = Download.webOsVersion;
    }

    return div(
      styles: Styles(
        display: Display.inlineBlock,
        minWidth: 80.px,
        padding: Padding.symmetric(vertical: 1.px, horizontal: 8.px),
        boxSizing: BoxSizing.borderBox,
        border: Border.all(
          color: AppColors.line,
          width: 1.px,
          style: BorderStyle.solid,
        ),
        radius: BorderRadius.circular(99.px),
        color: AppColors.muted,
        textAlign: TextAlign.center,
        fontSize: 0.72.rem,
        fontWeight: FontWeight.w700,
        lineHeight: 1.5.em,
        whiteSpace: WhiteSpace.noWrap,
        backgroundColor: AppColors.card,
      ),
      [Component.text(archString)],
    );
  }
}
