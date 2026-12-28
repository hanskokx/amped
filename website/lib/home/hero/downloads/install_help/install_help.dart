import "package:amped_website/common/components/modal.dart";
import "package:amped_website/common/platform/os.dart";
import "package:amped_website/common/styles/button.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/home/hero/downloads/install_help/android_install_help.dart";
import "package:amped_website/home/hero/downloads/install_help/ios_install_help.dart";
import "package:amped_website/home/hero/downloads/install_help/macos_install_help.dart";
import "package:amped_website/home/hero/downloads/install_help/windows_install_help.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// The steps for getting past a system's warning about an unsigned app.
///
/// Each system that needs help has its own subclass, which fills in the
/// [title], [intro] and [steps]. The base class lays them out the same way
/// for every system and drives the [Modal] that shows them.
abstract class InstallHelp {
  const InstallHelp();

  /// The help for [os], or `null` when it needs none.
  static InstallHelp? forOs(Os? os) => switch (os) {
    Os.android || Os.chromeos => const AndroidInstallHelp(),
    Os.ios => const IosInstallHelp(),
    Os.macos => const MacosInstallHelp(),
    Os.windows => const WindowsInstallHelp(),
    Os.linux || Os.webos || Os.unknown || null => null,
  };

  /// The modal's heading.
  String get title;

  /// Why the system warns about Amped, shown above the steps.
  String get intro;

  /// The numbered steps. Each step is the components of one line.
  List<List<Component>> get steps;

  /// Shown after the steps, such as how to update.
  String? get after => null;

  /// A link to the system's own instructions, shown last.
  Component? get more => null;

  /// The help as a [Modal], which stays closed until [open] is true.
  Modal modal({required bool open, required VoidCallback onClose}) => Modal(
    open: open,
    onClose: onClose,
    title: Component.text(title),
    actions: [
      Button.primary(onClick: onClose, const [Component.text("Got it")]),
    ],
    children: [body()],
  );

  /// The intro, steps and caution, without the modal around them.
  Component body() => div(
    styles: const Styles(color: AppColors.muted),
    [
      p([Component.text(intro)]),
      ol(
        classes: "install-steps",
        styles: Styles(
          padding: Spacing.only(left: 1.4.em),
          boxSizing: BoxSizing.borderBox,
          color: AppColors.text,
          textAlign: TextAlign.start,
          lineHeight: 1.55.em,
        ),
        [
          for (final step in steps)
            li(
              styles: Styles(
                margin: Margin.symmetric(vertical: 8.px),
                color: AppColors.text,
                fontWeight: FontWeight.normal,
              ),
              step,
            ),
        ],
      ),
      if (after case final after?) p([Component.text(after)]),
      p(
        styles: Styles(fontSize: 0.9.rem),
        const [
          Component.text(
            "Only do this for a copy you downloaded from this site or from "
            "Amped's releases on GitHub.",
          ),
        ],
      ),
      ?more,
    ],
  );

  @css
  static List<StyleRule> get styles => [
    css(".install-steps li::marker").styles(
      color: AppColors.accentSoft,
      fontWeight: FontWeight.w700,
    ),
  ];

  /// Plain words in a step.
  static Component text(String words) => Component.text(words);

  /// The name of a button, menu or message, as the system shows it.
  static Component name(String words) => strong([Component.text(words)]);

  /// A link that opens in a new tab.
  static Component link(String words, String href) => a(href: href, target: Target.blank, [Component.text(words)]);
}
