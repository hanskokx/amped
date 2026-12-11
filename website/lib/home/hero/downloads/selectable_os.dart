import "package:amped_website/common/platform/os.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class SelectableOs extends StatelessComponent {
  const SelectableOs(
    this.os, {
    required this.isSelected,
    required this.onSelect,
    super.key,
  });

  final Os os;
  final bool isSelected;
  final VoidCallback onSelect;

  @override
  Component build(BuildContext context) {
    return div(
      classes: isSelected ? "os-item selected" : "os-item",
      styles: Styles(
        display: Display.inlineFlex,
        padding: Padding.symmetric(horizontal: 10.px, vertical: 2.px),
        margin: Margin.symmetric(horizontal: 5.px, vertical: 2.px),
        radius: BorderRadius.circular(99.px),
        cursor: Cursor.pointer,
        userSelect: UserSelect.none,
        transition: Transition("all", duration: 150.ms, curve: Curve.easeInOut),
        alignItems: AlignItems.center,
        gap: Gap.all(6.px),
        fontSize: 14.px,
      ),
      events: {
        "click": (_) => onSelect(),
      },
      [
        // The system's mark, as in the list of all downloads.
        span(
          styles: const Styles(
            display: Display.flex,
            justifyContent: JustifyContent.center,
            alignItems: AlignItems.center,
          ),
          [os.badge],
        ),
        Component.text(os.platform),
      ],
    );
  }

  @css
  static List<StyleRule> get styleRules => [
    css(".os-item").styles(
      border: Border.all(
        color: AppColors.line,
        width: 1.px,
      ),
      color: AppColors.muted,
    ),
    css(".os-item:hover").styles(
      border: Border.all(
        color: AppColors.accentSoftest,
        width: 1.px,
      ),

      color: AppColors.text,
    ),
    css(".os-item.selected").styles(
      border: Border.all(
        color: AppColors.accentSoft,
        width: 1.px,
      ),
      color: AppColors.text,
      backgroundColor: ButtonColors.pressed,
    ),
  ];
}
