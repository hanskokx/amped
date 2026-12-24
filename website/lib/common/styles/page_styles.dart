import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/fonts.dart";
import "package:jaspr/dom.dart";

/// What every page starts from: the page's colors and text, how boxes are
/// measured, and how links that leave the site look.
/// An arrow leaving a box, drawn as a mask so that it takes its color from
/// the link's text.
// The pieces make up one data URL, so they join without a space.
// ignore_for_file: missing_whitespace_between_adjacent_strings
const String _externalArrow =
    'url("data:image/svg+xml,%3Csvg xmlns=\'http://www.w3.org/2000/svg\' viewBox=\'0 0 24 24\' '
    "fill='none' stroke='black' stroke-width='2.6' stroke-linecap='round' stroke-linejoin='round'%3E"
    '%3Cpath d=\'M18 14v6H4V6h6M14 3h7v7M21 3l-10 10\'/%3E%3C/svg%3E") center / contain no-repeat';

@css
List<StyleRule> get pageStyles => [
  css("*").styles(boxSizing: BoxSizing.borderBox),
  // There is no typed `scroll-behavior`.
  // `clip` rather than `hidden`, so that mobile browsers, which scroll a page
  // sideways to reach anything drawn past its edge (the drifting glow behind
  // the hero), have nothing to scroll to.
  css("html").styles(raw: {"scroll-behavior": "smooth", "overflow-x": "clip"}),
  css("html, body").styles(
    margin: Spacing.zero,
    color: AppColors.text,
    fontFamily: Fonts.text,
    // A bare number, so that every size of text gets its own line height.
    lineHeight: const Unit.expression("1.55"),
    backgroundColor: AppColors.background,
  ),
  css("body").styles(overflow: const Overflow.only(x: Overflow.hidden)),
  css("a").styles(color: AppColors.accentSoft),
  // An arrow leaving a box after every link that opens in a new tab, in the
  // link's own color.
  css("a[target='_blank']::after").styles(
    content: "",
    display: Display.inlineBlock,
    width: 0.75.em,
    height: 0.75.em,
    margin: Margin.only(left: 0.35.em),
    backgroundColor: Color.currentColor,
    raw: {"mask": _externalArrow},
  ),
  // A button that is a picture goes without it.
  css("a.picture-link[target='_blank']::after").styles(display: Display.none),
  // Visitors who ask for less motion get none, wherever a page moves.
  css.media(const MediaQuery.raw("(prefers-reduced-motion: reduce)"), [
    css("html").styles(raw: {"scroll-behavior": "auto"}),
    // `!important` has no typed form.
    css("*, *::before, *::after").styles(
      raw: {"animation": "none !important", "transition": "none !important"},
    ),
  ]),
];
