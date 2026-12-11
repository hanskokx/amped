import "package:amped_website/home/closing.dart";
import "package:amped_website/home/features/features_section.dart";
import "package:amped_website/home/hero/hero.dart";
import "package:amped_website/home/media_ticker.dart";
import "package:amped_website/home/mobile/mobile.dart";
import "package:amped_website/home/skins/skins_section.dart";
import "package:amped_website/home/visualizers/visualizers_section.dart";
import "package:jaspr/jaspr.dart";

/// Everything on the landing page between the top bar and the footer.
class Home extends StatelessComponent {
  const Home({required this.studioPath, super.key});

  /// Where the visualizer studio is served.
  final String studioPath;

  @override
  Component build(BuildContext context) {
    return Component.fragment([
      Hero(),
      const MediaTicker(),
      Mobile(),
      const SkinsSection(),
      const FeaturesSection(),
      VisualizersSection(studioPath: studioPath),
      const Closing(),
    ]);
  }
}
