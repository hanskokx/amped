import "package:amped_website/common/styles/colors.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class Note extends StatelessComponent {
  final Component child;

  const Note(this.child);

  @override
  Component build(BuildContext context) {
    return div(
      styles: Styles(
        maxWidth: 760.px,
        margin: Spacing.symmetric(
          vertical: 20.px,
          horizontal: Unit.auto,
        ),
        color: AppColors.muted,
        fontSize: 0.95.rem,
      ),
      [child],
    );
  }
}
