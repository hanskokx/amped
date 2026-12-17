import "dart:ui";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:amped_video_cast/src/generated/video_cast_localizations.dart";
import "package:dart_cast/dart_cast.dart";
import "package:fake_async/fake_async.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "fake_cast.dart";

void main() {
  final l = lookupVideoCastLocalizations(const Locale("en"));
  final app = lookupAppLocalizations(const Locale("en"));

  VideoCastController controller(FakeDiscovery discovery) =>
      VideoCastController(
        service: CastService(discoveryProviders: [discovery]),
      );

  NativeMenuItem menu(
    VideoCastController device, {
    bool canStart = true,
    Future<void> Function(CastTarget)? onCast,
  }) => CastMenu.item(
    localizations: app,
    device: device,
    canStart: canStart,
    onCast: onCast ?? (_) async {},
  );

  test("opening the menu looks for devices", () async {
    final discovery = FakeDiscovery([device("1", "Living room")]);
    final cast = controller(discovery);
    addTearDown(cast.dispose);

    final item = menu(cast);
    expect(discovery.scans, 1);
    expect(item.label, l.videoCast);
    // Searching: only a note that says so.
    expect(item.children.map((c) => c.label), [l.videoCastSearching]);
    expect(item.children.single.enabled, isFalse);
  });

  test("the devices found are listed, with a way to search again", () {
    fakeAsync((async) {
      final cast = controller(FakeDiscovery([device("1", "Living room")]));
      cast.discover();
      async.elapse(const Duration(seconds: 7));

      final item = menu(cast);
      final labels = item.children.map((c) => c.label).toList();
      expect(labels.first, "Living room");
      expect(labels.last, l.videoCastSearchAgain);
      expect(item.children.any((c) => c.separator), isTrue);
      cast.dispose();
    });
  });

  test("choosing a device casts to it", () {
    fakeAsync((async) {
      final cast = controller(FakeDiscovery([device("1", "Living room")]));
      cast.discover();
      async.elapse(const Duration(seconds: 7));
      CastTarget? chosen;

      final item = menu(cast, onCast: (t) async => chosen = t);
      item.children.first.onSelected!();

      expect(chosen?.name, "Living room");
      cast.dispose();
    });
  });

  test("with nothing found, opening the menu again searches again", () {
    fakeAsync((async) {
      final discovery = FakeDiscovery(const []);
      final cast = controller(discovery);
      cast.discover();
      async.elapse(const Duration(seconds: 7));
      expect(cast.discovering, isFalse);
      expect(discovery.scans, 1);

      final item = menu(cast);

      expect(discovery.scans, 2);
      expect(item.children.single.label, l.videoCastSearching);
      expect(item.children.single.enabled, isFalse);
      cast.dispose();
    });
  });

  test("the item is off when what plays can't be sent", () async {
    final cast = controller(FakeDiscovery(const []));
    addTearDown(cast.dispose);

    expect(menu(cast, canStart: false).enabled, isFalse);
    expect(menu(cast).enabled, isTrue);
  });
}
