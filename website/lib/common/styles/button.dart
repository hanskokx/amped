import "package:amped_website/common/components/smooth_size.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/linear_gradient.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";
import "package:universal_web/web.dart";

class Button extends StatelessComponent {
  final List<Component> children;
  final String? classes;
  final Map<String, void Function(Event event)>? events;
  final VoidCallback? onClick;
  final Styles? styles;
  final Map<String, String>? attributes;

  /// Whether the button's width glides to fit a label that changes. Only
  /// where the button is inside a client component.
  final bool animateWidth;

  const Button(
    this.children, {
    this.onClick,
    this.events,
    this.styles,
    this.classes,
    this.attributes,
    this.animateWidth = false,
    super.key,
  });

  factory Button.primary(
    List<Component> children, {
    Map<String, void Function(Event event)>? events,
    VoidCallback? onClick,
    Styles? styles,
    bool animateWidth = false,
  }) {
    return Button(
      animateWidth: animateWidth,
      events: events,
      onClick: onClick,
      classes: "button-primary",
      styles: Styles(
        display: Display.inlineBlock,
        padding: Padding.symmetric(
          vertical: 14.px,
          horizontal: 32.px,
        ),
        margin: Margin.only(top: 28.px),
        border: Border.none,
        radius: BorderRadius.circular(10.px),
        cursor: Cursor.pointer,
        color: AppColors.text,
        fontWeight: FontWeight.w700,
        textDecoration: TextDecoration.none,
        backgroundImage: LinearGradientStyle(
          angle: 135.deg,
          stops: ButtonColors.background,
        ),
      ).combine(styles ?? const Styles()),
      children,
    );
  }

  factory Button.toggle(
    List<Component> children, {
    required bool expanded,
    Map<String, void Function(Event event)>? events,
    VoidCallback? onClick,
    Styles? styles,
  }) {
    return Button(
      events: events,
      onClick: onClick,
      classes: "button-toggle",
      attributes: {"aria-expanded": "$expanded"},
      styles: const Styles(
        display: Display.inlineBlock,
        border: Border.none,
        cursor: Cursor.pointer,
        textDecoration: TextDecoration.none,
        backgroundColor: Color.unset,
      ).combine(styles ?? const Styles()),
      [
        const span(
          classes: "toggle-arrow",
          [Component.text("\u25B8")],
        ),
        ...children,
      ],
    );
  }

  static const List<Transition> _primaryTransitions = [
    Transition("transform", duration: Duration(milliseconds: 180)),
    Transition("box-shadow", duration: Duration(milliseconds: 180)),
  ];

  @css
  static List<StyleRule> get styleRules => [
    // Primary button
    css(".button-primary").styles(
      shadow: BoxShadow(
        color: ButtonColors.shadow,
        offsetX: 0.px,
        offsetY: 10.px,
        blur: 30.px,
      ),
      transition: const Transition.combine(_primaryTransitions),
    ),
    css(".button-primary:hover").styles(
      shadow: BoxShadow(
        color: ButtonColors.shadowHover,
        offsetX: 0.px,
        offsetY: 16.px,
        blur: 38.px,
      ),
      transform: Transform.translate(x: 0.px, y: (-2).px),
    ),
    css(".button-primary a").styles(
      color: AppColors.text,
      textDecoration: TextDecoration.none,
    ),

    // Toggle button
    css(".button-toggle").styles(
      color: AppColors.muted,
    ),
    css(".button-toggle:hover").styles(
      color: AppColors.text,
    ),
    css(".button-toggle .toggle-arrow").styles(
      display: Display.inlineBlock,
      margin: Margin.only(right: 8.px),
      transition: const Transition(
        "transform",
        duration: Duration(milliseconds: 180),
      ),
    ),
    css('.button-toggle[aria-expanded="true"] .toggle-arrow').styles(
      transform: Transform.rotate(90.deg),
    ),
  ];

  @override
  Component build(BuildContext context) {
    if (animateWidth) {
      return SmoothSize(
        tag: "button",
        width: true,
        // What the stylesheet gives the button, which this would replace.
        otherTransitions: classes == "button-primary" ? _primaryTransitions : const [],
        events: events ?? (onClick == null ? null : {"click": (_) => onClick!()}),
        styles: styles,
        classes: classes,
        attributes: attributes,
        children,
      );
    }
    return button(
      events: events,
      onClick: onClick,
      styles: styles,
      classes: classes,
      attributes: attributes,
      children,
    );
  }
}
