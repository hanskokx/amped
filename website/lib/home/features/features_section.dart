import 'package:amped_website/common/styles/wrap.dart';
import 'package:amped_website/home/features/formats_section.dart';
import 'package:amped_website/home/features/internet_radio.dart';
import 'package:amped_website/home/features/plays_what_you_have.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Internet radio, the features and the formats Amped plays.
class FeaturesSection extends StatelessComponent {
  const FeaturesSection({super.key});

  @override
  Component build(BuildContext context) {
    return section(id: 'features', [
      Wrap([
        const InternetRadio(),
        const PlaysWhatYouHave(),
        const FormatsSection(),
      ]),
    ]);
  }
}
