import 'package:amped_website/common/styles/colors.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

class AndroidInstructionsModal extends StatelessComponent {
  const AndroidInstructionsModal();

  @override
  Component build(BuildContext context) {
    return div(
      styles: Styles(
        color: AppColors.muted,
      ),
      [
        p([
          Component.text(
            'Google Play is the simplest way to get Amped. If you install the APK file from GitHub instead, Android asks you to allow that first.',
          ),
        ]),
        ol(
          styles: Styles(
            padding: Spacing.only(left: 1.4.em),
            boxSizing: BoxSizing.borderBox,
            color: AppColors.text,
            textAlign: TextAlign.start,
            lineHeight: 1.55.em,
          ),
          [
            li([Component.text("Download the APK on your phone or tablet and open it.")]),
            li([
              Component.text("If Android says it can't install unknown apps, tap "),
              span(styles: Styles(fontWeight: FontWeight.bold), [Component.text("Settings")]),
              Component.text(" and allow your browser or file app to install them."),
            ]),
            li([
              Component.text("Tap "),
              span(styles: Styles(fontWeight: FontWeight.bold), [Component.text("Install")]),
              Component.text(
                ". If Google Play Protect asks about the app, you can choose to install it anyway. ",
              ),
            ]),
            li([
              Component.text("You may first need to "),
              a(
                href: "https://support.google.com/android/answer/17588095",
                target: Target.blank,
                [Component.text("allow app installs from unverified developers")],
              ),
              Component.text(" on your device."),
            ]),
          ],
        ),
        p([Component.text("To update, install the newer APK over the old one. Your settings stay.")]),
        p([
          Component.text(
            "Only do this for a copy you downloaded from this site or from Amped's releases on GitHub.",
          ),
        ]),
      ],
    );
  }
}
