import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:material_ui/material_ui.dart";
import "package:package_info_plus/package_info_plus.dart";
import "package:url_launcher/url_launcher.dart";

import "bug_report.dart";

/// The About window: what Amped is and, for a modern skin that draws a
/// panel about itself, that panel on a tab of its own. The window has a fixed
/// size ([AmpedDialog.about]), which all of it has to fit.
class AboutWindow extends StatelessWidget {
  const AboutWindow({
    required this.skin,
    required this.host,
    this.reportNote,
    this.offersCoffee = true,
    super.key,
  });

  /// The active skin, when it is a modern one.
  final WasabiSkinData? skin;
  final WasabiHost host;

  /// Whether the Buy Me a Coffee button shows.
  final bool offersCoffee;

  /// What shows under the bug report button before it is pressed.
  @visibleForTesting
  final String? reportNote;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final skin = this.skin;
    final page = AboutPage(
      reportNote: reportNote,
      offersCoffee: offersCoffee,
    );
    if (skin == null || !WasabiAboutPanel.isIn(skin)) return page;
    return PlatformTabController(
      // Another skin starts on the first tab again.
      key: ObjectKey(skin),
      length: 2,
      child: Column(
        children: [
          PlatformTabBar(
            tabs: [
              PlatformTab(text: localizations.appName),
              PlatformTab(text: localizations.skinMenu),
            ],
          ),
          Expanded(
            child: PlatformTabView(
              children: [
                page,
                Center(
                  child: WasabiAboutPanel(skin: skin, host: host),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What Amped is, its version, and where to report a bug.
class AboutPage extends StatefulWidget {
  const AboutPage({
    this.reportNote,
    this.offersCoffee = true,
    this.fillHeight = false,
    super.key,
  });

  /// What shows under the bug report button before it is pressed.
  final String? reportNote;

  /// Whether the Buy Me a Coffee button shows. A phone leaves it to the main
  /// menu.
  final bool offersCoffee;

  /// Whether the page fills a phone's or tablet's screen: the buttons then sit
  /// at the bottom, in reach, and what Amped is centers above them.
  final bool fillHeight;

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  late final Future<PackageInfo> _info = PackageInfo.fromPlatform();
  late String? _reportNote = widget.reportNote;

  Future<void> _reportBug() async {
    final localizations = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final opened = await BugReport.openForApp(locale: locale);
    if (!mounted) return;
    setState(() {
      _reportNote = opened
          ? localizations.aboutReportBugNote
          : localizations.aboutReportBugFailed;
    });
  }

  Future<void> _showLicenses() async {
    registerPlatformLicenses();
    final localizations = AppLocalizations.of(context);
    final info = await _info;
    if (!mounted) return;
    showPlatformLicensePage(
      context: context,
      applicationName: localizations.appName,
      applicationVersion: info.version,
    );
  }

  @override
  Widget build(BuildContext context) => PlatformLookPreview(
    child: _AboutBody(
      info: _info,
      reportNote: _reportNote,
      offersCoffee: widget.offersCoffee,
      fillHeight: widget.fillHeight,
      onReportBug: _reportBug,
      onLicenses: _showLicenses,
    ),
  );
}

class _AboutBody extends StatelessWidget {
  const _AboutBody({
    required this.info,
    required this.reportNote,
    required this.offersCoffee,
    required this.fillHeight,
    required this.onReportBug,
    required this.onLicenses,
  });

  final Future<PackageInfo> info;
  final String? reportNote;
  final bool offersCoffee;
  final bool fillHeight;
  final VoidCallback onReportBug;
  final VoidCallback onLicenses;

  /// The widest the buttons of a full screen get, with the margins.
  static const double _screenWidth = 408;

  static const EdgeInsets _margins = EdgeInsets.symmetric(
    horizontal: 24,
    vertical: 16,
  );

  @override
  Widget build(BuildContext context) {
    final identity = _Identity(info: info);
    final actions = _Actions(
      reportNote: reportNote,
      offersCoffee: offersCoffee,
      large: fillHeight,
      onReportBug: onReportBug,
      onLicenses: onLicenses,
    );
    if (!fillHeight) {
      // What Amped is centers in the room above the buttons.
      return PlatformSelectionArea(
        child: Padding(
          padding: _margins,
          child: Column(
            children: [
              Expanded(child: Center(child: identity)),
              actions,
            ],
          ),
        ),
      );
    }
    return PlatformSelectionArea(
      // It scrolls, as a phone on its side is too short for all of it.
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: box.maxHeight,
                maxWidth: _screenWidth,
              ),
              child: Padding(
                padding: _margins,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 24,
                  // The empty first child centers what follows it in the room
                  // above the buttons.
                  children: [const SizedBox.shrink(), identity, actions],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The icon, name, version and tagline.
class _Identity extends StatelessWidget {
  const _Identity({required this.info});

  final Future<PackageInfo> info;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset("assets/icons/about_icon.png", width: 96, height: 96),
        const SizedBox(height: 16),
        Text(localizations.appName, style: theme.textTheme.headlineMedium),
        const SizedBox(height: 8),
        FutureBuilder<PackageInfo>(
          future: info,
          builder: (context, snapshot) {
            final info = snapshot.data;
            if (info == null) return const SizedBox.shrink();
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  localizations.aboutVersion(info.version, info.buildNumber),
                ),
                if (gitCommit.isNotEmpty) const Text(gitCommit),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        Text(localizations.ampedTagline, textAlign: TextAlign.center),
      ],
    );
  }
}

/// The coffee button over the links: the website, the bug report and the
/// licenses, as the rows of one card.
class _Actions extends StatelessWidget {
  const _Actions({
    required this.reportNote,
    required this.offersCoffee,
    required this.large,
    required this.onReportBug,
    required this.onLicenses,
  });

  final String? reportNote;
  final bool offersCoffee;

  /// Whether the rows are sized for a finger, and as wide as the column.
  final bool large;

  final VoidCallback onReportBug;
  final VoidCallback onLicenses;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 20,
      children: [
        if (offersCoffee)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: BuyMeACoffeeButton(
              height: 40,
              onPressed: () => launchUrl(
                buyMeACoffeeUrl,
                mode: LaunchMode.externalApplication,
              ),
            ),
          ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: PlatformCard(
            margin: EdgeInsets.zero,
            child: PlatformMaterial(
              type: MaterialType.transparency,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PlatformListTile(
                    dense: !large,
                    leading: const PlatformGlyph(Icons.open_in_browser),
                    title: const Text("www.amped-player.com"),
                    onTap: () => launchUrl(
                      Uri.parse(BugReport.website),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  const PlatformDivider(height: 1),
                  PlatformListTile(
                    dense: !large,
                    leading: const PlatformGlyph(Icons.bug_report_outlined),
                    title: Text(localizations.aboutReportBug),
                    onTap: onReportBug,
                  ),
                  const PlatformDivider(height: 1),
                  PlatformListTile(
                    dense: !large,
                    leading: const PlatformGlyph(Icons.description_outlined),
                    title: Text(localizations.aboutLicenses),
                    trailing: const PlatformGlyph(Icons.chevron_right),
                    onTap: onLicenses,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (reportNote != null)
          Text(
            reportNote!,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }
}

/// The license list, with the fonts' licenses in it: the window the macOS
/// About panel opens.
class AmpedLicenses extends StatefulWidget {
  const AmpedLicenses({super.key});

  @override
  State<AmpedLicenses> createState() => _AmpedLicensesState();
}

class _AmpedLicensesState extends State<AmpedLicenses> {
  @override
  void initState() {
    super.initState();
    registerPlatformLicenses();
  }

  @override
  Widget build(BuildContext context) => PlatformLicensePage(
    applicationName: AppLocalizations.of(context).appName,
  );
}
