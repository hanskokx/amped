import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// LuneOS's mark, which stands for webOS as well.
class WebOS extends StatelessComponent {
  const WebOS({super.key});

  @override
  Component build(BuildContext context) {
    return img(
      styles: Styles(
        display: Display.inlineBlock,
        width: 18.px,
        height: 18.px,
      ),
      src: "/images/luneos.png",
      alt: "LuneOS logo",
    );
  }
}
