import "package:amped_website/common/components/glow.dart";
import "package:amped_website/common/components/site_footer.dart";
import "package:amped_website/common/components/site_header.dart";
import "package:amped_website/common/links.dart";
import "package:amped_website/guide/page.dart";
import "package:amped_website/guide/reference.dart";
import "package:amped_website/home/home.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

import "legal.dart";
import "studio/page.dart";

/// The Amped website: the landing page, the visualizer studio, the skin guide,
/// or one of the legal pages.
class App extends StatelessComponent {
  const App({super.key});

  /// The legal pages, by the path each is served at.
  static const Map<String, LegalPage> legalPages = {
    "/privacy": LegalPage.privacy,
    "/terms": LegalPage.terms,
  };

  /// Where the visualizer studio is served.
  static const String studioPath = "/studio";

  @override
  Component build(BuildContext context) {
    final String path = Uri.parse(context.url).path;
    final String route = path.startsWith("/") ? path : "/$path";
    final LegalPage? legal = legalPages[route];
    final bool studio = route == studioPath || route == "$studioPath/";
    final String page = route.endsWith("/") && route.length > 1 ? route.substring(0, route.length - 1) : route;
    final SkinKind? kind = SkinKind.values.where((k) => k.path == page).firstOrNull;
    final bool guide = page == Links.skinGuide || kind != null;
    final bool home = legal == null && !studio && !guide;
    return div([
      if (!studio) const Glow(),
      SiteHeader(home: home, studio: studio, studioPath: studioPath),
      if (studio)
        const StudioPage()
      else if (guide)
        SkinGuidePage(kind: kind)
      else if (legal != null)
        legal
      else
        const Home(studioPath: studioPath),
      SiteFooter(trademarks: home),
    ]);
  }
}
