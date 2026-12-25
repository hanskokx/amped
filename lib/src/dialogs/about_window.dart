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
    return DefaultTabController(
      // Another skin starts on the first tab again.
      key: ObjectKey(skin),
      length: 2,
      child: Column(
        children: [
          TabBar(
            tabs: [
              Tab(text: localizations.appName),
              Tab(text: localizations.skinMenu),
            ],
          ),
          Expanded(
            child: TabBarView(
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
  const AboutPage({this.reportNote, this.offersCoffee = true, super.key});

  /// What shows under the bug report button before it is pressed.
  final String? reportNote;

  /// Whether the Buy Me a Coffee button shows. A phone leaves it to the main
  /// menu.
  final bool offersCoffee;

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

  @override
  Widget build(BuildContext context) => PlatformLookPreview(
    child: _AboutBody(
      info: _info,
      reportNote: _reportNote,
      offersCoffee: widget.offersCoffee,
      onReportBug: _reportBug,
    ),
  );
}

class _AboutBody extends StatelessWidget {
  const _AboutBody({
    required this.info,
    required this.reportNote,
    required this.offersCoffee,
    required this.onReportBug,
  });

  final Future<PackageInfo> info;
  final String? reportNote;
  final bool offersCoffee;
  final VoidCallback onReportBug;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SelectionArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset("assets/icons/about_icon.png", width: 96, height: 96),
              const SizedBox(height: 16),
              Text(
                localizations.appName,
                style: theme.textTheme.headlineMedium,
              ),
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
                        localizations.aboutVersion(
                          info.version,
                          info.buildNumber,
                        ),
                      ),
                      if (gitCommit.isNotEmpty) const Text(gitCommit),
                    ],
                  );
                },
              ),
              const SizedBox(height: 8),
              Text(localizations.ampedTagline),
              const SizedBox(height: 4),
              PlatformOutlinedButton.icon(
                onPressed: () => launchUrl(
                  Uri.parse(BugReport.website),
                  mode: LaunchMode.externalApplication,
                ),
                icon: const PlatformGlyph(Icons.open_in_browser),
                label: const Text("www.amped-player.com"),
              ),
              if (offersCoffee) ...[
                const SizedBox(height: 8),
                BuyMeACoffeeButton(
                  height: 40,
                  onPressed: () => launchUrl(
                    buyMeACoffeeUrl,
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              PlatformOutlinedButton.icon(
                onPressed: onReportBug,
                icon: const PlatformGlyph(Icons.bug_report_outlined),
                label: Text(localizations.aboutReportBug),
              ),
              if (reportNote != null) ...[
                const SizedBox(height: 12),
                Text(
                  reportNote!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
