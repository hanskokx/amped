import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_remote_sources/src/widgets/remote_source_card.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

RemoteSourceConfig _plex({String? account}) => RemoteSourceConfig(
  id: "p",
  type: RemoteSourceType.plex,
  name: "Plex",
  server: "https://plex.example",
  user: LibrarySourceManager.plexUser,
  account: account,
);

void main() {
  Future<void> pump(WidgetTester tester, RemoteSourceConfig config) =>
      tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            RemoteSourcesLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: RemoteSourceCard(source: config, onEdit: () {}),
          ),
        ),
      );

  testWidgets("a Plex source presenting as a Home user names them", (
    tester,
  ) async {
    await pump(tester, _plex(account: "Kid"));
    expect(find.text("Plex · Kid · https://plex.example"), findsOneWidget);
  });

  testWidgets("a Plex source of the account's own shows the server", (
    tester,
  ) async {
    await pump(tester, _plex());
    expect(find.text("Plex · https://plex.example"), findsOneWidget);
  });

  testWidgets("a share shows its address without the options", (tester) async {
    await pump(
      tester,
      RemoteSourceConfig(
        id: "s",
        type: RemoteSourceType.smb,
        name: "NAS",
        server: "smb://nas/Music?smb=1",
        user: "ann",
      ),
    );
    expect(find.text("Samba share · smb://nas/Music"), findsOneWidget);
  });
}
