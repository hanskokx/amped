import 'package:amped_website/common/components/platform_info_provider.dart';
import 'package:amped_website/home/hero/downloads/download_platform_selector.dart';
import 'package:jaspr/jaspr.dart';

@client
class HeroProvider extends StatefulComponent {
  const HeroProvider(this.child, {super.key});

  final Component child;

  @override
  State<HeroProvider> createState() => _HeroProviderState();
}

class _HeroProviderState extends State<HeroProvider> {
  @override
  Component build(BuildContext context) {
    return DownloadPlatformProvider(
      child: PlatformProvider(
        child: component.child,
      ),
    );
  }
}
