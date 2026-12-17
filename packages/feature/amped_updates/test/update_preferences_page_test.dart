import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_updates/amped_updates.dart";
import "package:amped_updates/src/generated/updates_localizations.dart";
import "package:amped_updates/src/update_downloader.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("the page opens with a header matching its spec", (
    tester,
  ) async {
    final updates = UpdatesBloc(
      checker: UpdateChecker(
        releaseUrl: UpdatesApi.website,
        interval: const Duration(hours: 1),
        currentVersion: "0.1.1",
        platform: "macos",
        fetch: (_) async => "{}",
      ),
      api: UpdatesApi(
        downloader: UpdateDownloader(
          source: UpdatesApi.releaseFiles,
          open: (_) async => const Stream<List<int>>.empty(),
        ),
        detect: () async => null,
        downloads: () async => throw UnimplementedError(),
        launch: (_) async => true,
      ),
      store: MemoryKeyValueStore(),
      announce: (_) {},
    );
    addTearDown(updates.close);
    final spec = updatePreferencesPageSpec(updates: updates);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          UpdatesLocalizations.delegate,
        ],
        home: Scaffold(
          body: Builder(
            builder: (context) => spec.builder(context, active: true),
          ),
        ),
      ),
    );

    final l = lookupAppLocalizations(const Locale("en"));
    final header = tester.widget<PreferencesPageHeader>(
      find.byType(PreferencesPageHeader),
    );
    expect(header.icon, spec.icon);
    expect(header.text, spec.title(l));
    expect(
      tester.getTopLeft(find.byType(PreferencesPageHeader)).dy,
      lessThan(tester.getTopLeft(find.byType(PreferencesGroup).first).dy),
    );
  });
}
