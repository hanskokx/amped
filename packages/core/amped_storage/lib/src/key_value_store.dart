import "package:shared_preferences/shared_preferences.dart";

/// Where settings are kept: small values by name, read right away and written
/// in the background.
///
/// Code asks the injector for this instead of calling
/// `SharedPreferences.getInstance()`, so a test can hand it a
/// [MemoryKeyValueStore].
abstract interface class KeyValueStore {
  /// The bool saved under [key], or null when there is none.
  bool? getBool(String key);

  /// The int saved under [key], or null when there is none.
  int? getInt(String key);

  /// The double saved under [key], or null when there is none.
  double? getDouble(String key);

  /// The string saved under [key], or null when there is none.
  String? getString(String key);

  /// The list of strings saved under [key], or null when there is none.
  List<String>? getStringList(String key);

  /// What is saved under [key], whatever its kind: a bool, an int, a double,
  /// a string, a list of strings, or null.
  Object? getValue(String key);

  /// Whether anything is saved under [key].
  bool containsKey(String key);

  /// Every name that has a value.
  Set<String> get keys;

  /// Saves [value], a bool, under [key].
  Future<void> setBool(String key, bool value);

  /// Saves [value], an int, under [key].
  Future<void> setInt(String key, int value);

  /// Saves [value], a double, under [key].
  Future<void> setDouble(String key, double value);

  /// Saves [value], a string, under [key].
  Future<void> setString(String key, String value);

  /// Saves [value], a list of strings, under [key].
  Future<void> setStringList(String key, List<String> value);

  /// Forgets [key].
  Future<void> remove(String key);

  /// Reads the settings from disk again, for what another isolate wrote since
  /// this store was opened (the system's background refresh runs in one).
  Future<void> reload();
}

/// The settings on disk, through `shared_preferences`.
class SharedPreferencesStore implements KeyValueStore {
  /// A store over [preferences], already loaded.
  SharedPreferencesStore(this._preferences);

  /// Loads the saved settings and returns a store over them.
  static Future<SharedPreferencesStore> open() async =>
      SharedPreferencesStore(await SharedPreferences.getInstance());

  final SharedPreferences _preferences;

  @override
  bool? getBool(String key) => _preferences.getBool(key);

  @override
  int? getInt(String key) => _preferences.getInt(key);

  @override
  double? getDouble(String key) => _preferences.getDouble(key);

  @override
  String? getString(String key) => _preferences.getString(key);

  @override
  List<String>? getStringList(String key) => _preferences.getStringList(key);

  @override
  Object? getValue(String key) => switch (_preferences.get(key)) {
    final List<Object?> list => list.cast<String>().toList(),
    final value => value,
  };

  @override
  bool containsKey(String key) => _preferences.containsKey(key);

  @override
  Set<String> get keys => _preferences.getKeys();

  @override
  Future<void> setBool(String key, bool value) =>
      _preferences.setBool(key, value);

  @override
  Future<void> setInt(String key, int value) => _preferences.setInt(key, value);

  @override
  Future<void> setDouble(String key, double value) =>
      _preferences.setDouble(key, value);

  @override
  Future<void> setString(String key, String value) =>
      _preferences.setString(key, value);

  @override
  Future<void> setStringList(String key, List<String> value) =>
      _preferences.setStringList(key, value);

  @override
  Future<void> remove(String key) => _preferences.remove(key);

  @override
  Future<void> reload() => _preferences.reload();
}

/// Settings held in memory, for tests and previews.
class MemoryKeyValueStore implements KeyValueStore {
  /// A store that starts with [initial].
  MemoryKeyValueStore([Map<String, Object> initial = const {}])
    : _values = {...initial};

  final Map<String, Object> _values;

  T? _get<T extends Object>(String key) {
    final Object? value = _values[key];
    return value is T ? value : null;
  }

  @override
  bool? getBool(String key) => _get<bool>(key);

  @override
  int? getInt(String key) => _get<int>(key);

  @override
  double? getDouble(String key) => _get<double>(key);

  @override
  String? getString(String key) => _get<String>(key);

  @override
  List<String>? getStringList(String key) => _get<List<String>>(key);

  @override
  Object? getValue(String key) => switch (_values[key]) {
    final List<String> list => [...list],
    final value => value,
  };

  @override
  bool containsKey(String key) => _values.containsKey(key);

  @override
  Set<String> get keys => _values.keys.toSet();

  @override
  Future<void> setBool(String key, bool value) async => _values[key] = value;

  @override
  Future<void> setInt(String key, int value) async => _values[key] = value;

  @override
  Future<void> setDouble(String key, double value) async =>
      _values[key] = value;

  @override
  Future<void> setString(String key, String value) async =>
      _values[key] = value;

  @override
  Future<void> setStringList(String key, List<String> value) async =>
      _values[key] = [...value];

  @override
  Future<void> remove(String key) async => _values.remove(key);

  @override
  Future<void> reload() async {}
}
