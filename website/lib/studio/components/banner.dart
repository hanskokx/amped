import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/studio/styles/studio_colors.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// A boxed message above the editor. The script shows the ones that start
/// out [hidden] when they apply.
class Banner extends StatelessComponent {
  const Banner(this.children, {this.id, this.hidden = false, this.tag = 'div', super.key});

  final List<Component> children;
  final String? id;
  final bool hidden;

  /// What the banner is made of: a `div`, or a `p` for a message that is all
  /// text.
  final String tag;

  @override
  Component build(BuildContext context) {
    return Component.element(
      tag: tag,
      id: id,
      attributes: {if (hidden) 'hidden': '', if (hidden) 'role': 'alert'},
      styles: Styles(
        display: Display.flex,
        padding: Padding.symmetric(vertical: 10.px, horizontal: 14.px),
        margin: Margin.symmetric(vertical: 8.px),
        border: Border.all(color: AppColors.hot, width: 1.px),
        radius: BorderRadius.circular(10.px),
        flexWrap: FlexWrap.wrap,
        alignItems: AlignItems.center,
        gap: Gap.all(10.px),
        backgroundColor: StudioColors.banner,
      ),
      children: children,
    );
  }
}
