import 'package:amped_website/common/components/glow.dart';
import 'package:amped_website/common/components/site_footer.dart';
import 'package:amped_website/common/components/site_header.dart';
import 'package:amped_website/home/home.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import 'legal.dart';
import 'studio/page.dart';

/// The Amped website: the landing page, the visualizer studio, or one of the
/// legal pages.
class App extends StatelessComponent {
  const App({super.key});

  /// The legal pages, by the path each is served at.
  static const Map<String, LegalPage> legalPages = {
    '/privacy': LegalPage.privacy,
    '/terms': LegalPage.terms,
  };

  /// Where the visualizer studio is served.
  static const String studioPath = '/studio';

  @override
  Component build(BuildContext context) {
    final String path = Uri.parse(context.url).path;
    final String route = path.startsWith('/') ? path : '/$path';
    final LegalPage? legal = legalPages[route];
    final bool studio = route == studioPath || route == '$studioPath/';
    return div([
      if (!studio) const Glow(),
      SiteHeader(home: legal == null && !studio, studio: studio, studioPath: studioPath),
      if (studio)
        const StudioPage()
      else if (legal != null)
        legal
      else
        const Home(studioPath: studioPath),
      SiteFooter(trademarks: legal == null && !studio),
    ]);
  }
}
