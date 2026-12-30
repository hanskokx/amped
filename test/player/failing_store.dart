import "package:amped_storage/amped_storage.dart";

/// A store that reads as usual, and fails at every write.
class FailingStore extends MemoryKeyValueStore {
  /// A store that starts with [initial].
  FailingStore([super.initial]);

  static Never _fail() => throw const FormatException("the disk is full");

  @override
  Future<void> setBool(String key, bool value) async => _fail();

  @override
  Future<void> setInt(String key, int value) async => _fail();

  @override
  Future<void> setDouble(String key, double value) async => _fail();

  @override
  Future<void> setStringList(String key, List<String> value) async => _fail();
}
