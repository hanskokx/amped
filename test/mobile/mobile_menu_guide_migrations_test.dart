import "package:amped/src/mobile/mobile_menu_guide.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  const menuId = "f31621a2-22f3-4edf-a40e-4ed303ab5c22";
  const arrangeId = "ca2e2d2c-334a-4d9a-8635-3a8e7ef81b0c";
  const resizeId = "75b3bfcc-3c8f-43b9-9f20-c0fb46a08778";
  const shadeId = "41490323-cc85-4f98-b435-89314696f179";

  group("the first guide's progress", () {
    test("a finished guide marks all four steps seen", () async {
      final store = MemoryKeyValueStore({MobileMenuGuide.legacySeenKey: true});

      await MobileMenuGuideMigrations.carryOverFirstGuide(store);

      expect(store.getStringList(MobileMenuGuide.seenStepsKey), [
        menuId,
        arrangeId,
        resizeId,
        shadeId,
      ]);
      expect(store.containsKey(MobileMenuGuide.legacySeenKey), isFalse);
    });

    test(
      "an unfinished guide marks the steps before the one reached",
      () async {
        final store = MemoryKeyValueStore({MobileMenuGuide.legacyStepKey: 2});

        await MobileMenuGuideMigrations.carryOverFirstGuide(store);

        expect(store.getStringList(MobileMenuGuide.seenStepsKey), [
          menuId,
          arrangeId,
        ]);
        expect(store.containsKey(MobileMenuGuide.legacyStepKey), isFalse);
      },
    );

    test("a step beyond the last marks all of them", () async {
      final store = MemoryKeyValueStore({MobileMenuGuide.legacyStepKey: 9});

      await MobileMenuGuideMigrations.carryOverFirstGuide(store);

      expect(
        store.getStringList(MobileMenuGuide.seenStepsKey),
        hasLength(4),
      );
    });

    test("keeps the steps already seen", () async {
      final store = MemoryKeyValueStore({
        MobileMenuGuide.legacyStepKey: 1,
        MobileMenuGuide.seenStepsKey: ["another-step"],
      });

      await MobileMenuGuideMigrations.carryOverFirstGuide(store);

      expect(store.getStringList(MobileMenuGuide.seenStepsKey), [
        "another-step",
        menuId,
      ]);
    });

    test("changes nothing when the first guide saved nothing", () async {
      final store = MemoryKeyValueStore({
        MobileMenuGuide.seenStepsKey: [menuId],
      });

      await MobileMenuGuideMigrations.carryOverFirstGuide(store);

      expect(store.getStringList(MobileMenuGuide.seenStepsKey), [menuId]);
    });

    test("is safe to run twice", () async {
      final store = MemoryKeyValueStore({MobileMenuGuide.legacyStepKey: 2});

      await MobileMenuGuideMigrations.carryOverFirstGuide(store);
      await MobileMenuGuideMigrations.carryOverFirstGuide(store);

      expect(store.getStringList(MobileMenuGuide.seenStepsKey), [
        menuId,
        arrangeId,
      ]);
    });
  });
}
