import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/widgets/offline_badge.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Widget _app(OfflineState? state, List<String> toggled) => MaterialApp(
  localizationsDelegates: const [
    ...AppLocalizations.localizationsDelegates,
    LibraryBrowserLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: OfflineCopies(
      notifier: ValueNotifier(0),
      stateOf: (_) => state,
      onToggle: toggled.add,
      onRetry: (location) => toggled.add("retry:$location"),
      onRemove: (location) => toggled.add("remove:$location"),
      child: const Builder(
        builder: _badge,
      ),
    ),
  ),
);

Widget _badge(BuildContext context) =>
    const OfflineBadge(location: "loc", color: Colors.green);

void main() {
  testWidgets("a finished copy shows the downloaded icon", (tester) async {
    await tester.pumpWidget(_app(const OfflineState(OfflineStage.done), []));
    expect(find.byIcon(Icons.cloud_download_outlined), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets("a running download shows its progress; a tap pauses it", (
    tester,
  ) async {
    final toggled = <String>[];
    await tester.pumpWidget(
      _app(
        const OfflineState(OfflineStage.downloading, progress: 0.4),
        toggled,
      ),
    );
    final ring = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(ring.value, 0.4);
    await tester.tap(find.byKey(const ValueKey("download-progress:loc")));
    expect(toggled, ["loc"]);
  });

  testWidgets("a paused download shows a play mark", (tester) async {
    await tester.pumpWidget(
      _app(const OfflineState(OfflineStage.paused, progress: 0.4), []),
    );
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
  });

  testWidgets("a failed download explains itself and asks to retry", (
    tester,
  ) async {
    final calls = <String>[];
    await tester.pumpWidget(
      _app(
        const OfflineState(OfflineStage.failed, error: "boom", title: "Ep"),
        calls,
      ),
    );
    await tester.tap(find.byKey(const ValueKey("download-failed:loc")));
    await tester.pumpAndSettle();
    expect(find.textContaining("boom"), findsOneWidget);
    await tester.tap(find.text("Retry"));
    await tester.pumpAndSettle();
    expect(calls, ["retry:loc"]);
  });

  testWidgets("saying no to the retry removes the download", (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(
      _app(const OfflineState(OfflineStage.failed, error: "boom"), calls),
    );
    await tester.tap(find.byKey(const ValueKey("download-failed:loc")));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Remove"));
    await tester.pumpAndSettle();
    expect(calls, ["remove:loc"]);
  });
}
