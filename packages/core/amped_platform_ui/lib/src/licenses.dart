import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "containers.dart";
import "platform_look.dart";
import "rows.dart";
import "structure.dart";

bool _registered = false;

/// Lists, with the app's licenses, the one of the Roboto fonts carried here.
/// Only the first call does.
void registerPlatformLicenses({AssetBundle? bundle}) {
  if (_registered) return;
  _registered = true;
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      const ["Roboto"],
      await (bundle ?? rootBundle).loadString(
        "packages/amped_platform_ui/fonts/Roboto_LICENSE.txt",
      ),
    );
  });
}

/// The page that lists the licenses, by package.
class PlatformLicensePage extends StatefulWidget {
  const PlatformLicensePage({
    this.applicationName,
    this.applicationVersion,
    super.key,
  });

  final String? applicationName;
  final String? applicationVersion;

  @override
  State<PlatformLicensePage> createState() => _PlatformLicensePageState();
}

class _PlatformLicensePageState extends State<PlatformLicensePage> {
  late final Future<Map<String, List<LicenseEntry>>> _licenses = _byPackage();

  static Future<Map<String, List<LicenseEntry>>> _byPackage() async {
    final found = <String, List<LicenseEntry>>{};
    await for (final license in LicenseRegistry.licenses) {
      for (final package in license.packages) {
        (found[package] ??= []).add(license);
      }
    }
    final names = found.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return {for (final name in names) name: found[name]!};
  }

  @override
  Widget build(BuildContext context) => PlatformLookPreview(
    child: PlatformScaffold(
      appBar: PlatformAppBar(
        title: Text(MaterialLocalizations.of(context).licensesPageTitle),
      ),
      body: FutureBuilder(
        future: _licenses,
        builder: (context, snapshot) => _LicenseList(
          applicationName: widget.applicationName,
          applicationVersion: widget.applicationVersion,
          licenses: snapshot.data,
        ),
      ),
    ),
  );
}

/// The app's name over a row for each package, once they have loaded.
class _LicenseList extends StatelessWidget {
  const _LicenseList({
    required this.applicationName,
    required this.applicationVersion,
    required this.licenses,
  });

  final String? applicationName;
  final String? applicationVersion;
  final Map<String, List<LicenseEntry>>? licenses;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = MaterialLocalizations.of(context);
    final names = licenses?.keys.toList() ?? const <String>[];
    return ListView.builder(
      itemCount: names.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              spacing: 4,
              children: [
                if (applicationName case final name?)
                  Text(name, style: theme.textTheme.headlineSmall),
                if (applicationVersion case final version?) Text(version),
                if (licenses == null) const PlatformProgressRing(),
              ],
            ),
          );
        }
        final name = names[index - 1];
        final entries = licenses![name]!;
        return PlatformListTile(
          title: Text(name),
          subtitle: Text(text.licensesPackageDetailText(entries.length)),
          onTap: () => Navigator.of(context).push(
            platformPageRoute<void>(
              context: context,
              builder: (context) => _PackageLicenses(name, entries),
            ),
          ),
        );
      },
    );
  }
}

/// What one package's licenses say.
class _PackageLicenses extends StatelessWidget {
  const _PackageLicenses(this.name, this.entries);

  final String name;
  final List<LicenseEntry> entries;

  @override
  Widget build(BuildContext context) {
    final paragraphs = [
      for (final entry in entries) ...entry.paragraphs,
    ];
    return PlatformLookPreview(
      child: PlatformScaffold(
        appBar: PlatformAppBar(title: Text(name)),
        body: PlatformSelectionArea(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: paragraphs.length,
            itemBuilder: (context, index) {
              final paragraph = paragraphs[index];
              final centered =
                  paragraph.indent == LicenseParagraph.centeredIndent;
              return Padding(
                padding: EdgeInsetsDirectional.only(
                  start: centered ? 0 : 16.0 * paragraph.indent,
                  bottom: 8,
                ),
                child: Text(
                  paragraph.text,
                  textAlign: centered ? TextAlign.center : TextAlign.start,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Opens a [PlatformLicensePage].
void showPlatformLicensePage({
  required BuildContext context,
  String? applicationName,
  String? applicationVersion,
}) => unawaited(
  Navigator.of(context).push(
    platformPageRoute<void>(
      context: context,
      builder: (context) => PlatformLicensePage(
        applicationName: applicationName,
        applicationVersion: applicationVersion,
      ),
    ),
  ),
);
