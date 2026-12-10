import "package:amped_website/common/download/package_format.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class PackageBadge extends StatelessComponent {
  final PackageFormat? format;

  const PackageBadge(this.format, {super.key});

  @override
  Component build(BuildContext context) {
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
      [Component.text(format?.label ?? "")],
    );
  }
}
