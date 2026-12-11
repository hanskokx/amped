import "package:amped_storage/amped_storage.dart";
import "package:flutter_secure_storage/flutter_secure_storage.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  group("MemorySecureStore", () {
    test("writes, reads and deletes", () async {
      final SecureStore store = MemorySecureStore();

      await store.write("k", "secret");
      expect(await store.read("k"), "secret");

      await store.delete("k");
      expect(await store.read("k"), isNull);
    });

    test("starts with its initial values", () async {
      final SecureStore store = MemorySecureStore({"k": "v"});

      expect(await store.read("k"), "v");
    });
  });

  group("SystemSecureStore", () {
    test("passes reads and writes to the system storage", () async {
      FlutterSecureStorage.setMockInitialValues({"k": "saved"});
      final SecureStore store = SystemSecureStore(
        storage: const FlutterSecureStorage(),
      );

      expect(await store.read("k"), "saved");

      await store.write("k", "changed");
      expect(await store.read("k"), "changed");

      await store.delete("k");
      expect(await store.read("k"), isNull);
    });
  });
}
