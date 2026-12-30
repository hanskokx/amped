import "rule.dart";

/// A declaration in converted code.
class Declared {
  const Declared({
    required this.finding,
    required this.generated,
    required this.allowed,
    required this.entryPoint,
    required this.withOwner,
  });

  /// What to report when nothing uses it.
  final Finding finding;

  /// Whether a tool wrote it: what it uses counts once it is used itself, but
  /// it is not reported.
  final bool generated;

  /// Whether an allowance lets it through.
  final bool allowed;

  /// Whether the platform calls it.
  final bool entryPoint;

  /// Whether it is used as soon as its class is.
  final bool withOwner;
}

/// What refers to what in the workspace.
///
/// A declaration goes by its key: the path of its file, a `#`, its name, and
/// for a member the name of its class before it (`/a/b.dart#Skin.load`). The
/// analyzer has an element of its own for a declaration in each context, so
/// elements can't be compared.
///
/// Starting from what is known to run, [settle] follows the references. So
/// two declarations that only use each other, as a widget and its state do,
/// are both unused, and what only an unused one uses is unused with it.
class Usage {
  /// The user of what is used outside converted code, all of which counts.
  static const String outside = "";

  /// The declarations that are judged, by key.
  final Map<String, Declared> declared = <String, Declared>{};

  final Map<String, Set<String>> _uses = <String, Set<String>>{};
  final Map<String, Set<String>> _names = <String, Set<String>>{};
  final Map<String, Set<String>> _sameSlot = <String, Set<String>>{};
  final Map<String, Set<String>> _alternatives = <String, Set<String>>{};
  final Set<String> _overrides = <String>{};
  final Set<String> _calledFromOutside = <String>{};

  late final Map<String, List<String>> _members = _groupMembers();
  late final Map<String, List<String>> _byName = _groupNames();
  final Set<String> _used = <String>{};
  final Set<String> _waiting = <String>{};
  final List<String> _toFollow = <String>[];

  /// Notes that [user] refers to [key].
  void addUse(String user, String key) =>
      _uses.putIfAbsent(user, () => <String>{}).add(key);

  /// Notes that [user] refers to a member named [name] of an unknown class.
  void addNameUse(String user, String name) =>
      _names.putIfAbsent(user, () => <String>{}).add(name);

  /// Notes that a call to one of the members [keys] can run any of them: one
  /// class has or inherits them all, under one name.
  void addSlot(Set<String> keys) {
    for (final key in keys) {
      _sameSlot.putIfAbsent(key, () => <String>{}).addAll(keys);
    }
  }

  /// Notes that the member [key] overrides another, which is reported instead.
  void addOverride(String key) => _overrides.add(key);

  /// Notes that code outside the workspace, such as Flutter, calls [key].
  void addCalledFromOutside(String key) => _calledFromOutside.add(key);

  /// Notes that the files at [paths] stand in for each other, as a
  /// conditional import has it.
  void addAlternatives(Set<String> paths) {
    for (final path in paths) {
      _alternatives.putIfAbsent(path, () => <String>{}).addAll(paths);
    }
  }

  /// The key of the class that the member [key] is in, or null for a
  /// declaration at the top level.
  static String? ownerOf(String key) {
    final dot = key.indexOf(".", key.indexOf("#"));
    return dot < 0 ? null : key.substring(0, dot);
  }

  Map<String, List<String>> _groupMembers() {
    final members = <String, List<String>>{};
    for (final key in declared.keys) {
      if (ownerOf(key) case final owner?) {
        members.putIfAbsent(owner, () => <String>[]).add(key);
      }
    }
    return members;
  }

  Map<String, List<String>> _groupNames() {
    final names = <String, List<String>>{};
    for (final key in declared.keys) {
      final name = key.substring(
        (ownerOf(key) ?? key.split("#").first).length + 1,
      );
      names.putIfAbsent(name, () => <String>[]).add(key);
    }
    return names;
  }

  void _use(String key) {
    if (_used.add(key)) _toFollow.add(key);
  }

  /// Uses [key], a member that may run but that nothing names, once its class
  /// is used.
  void _useWithOwner(String key) {
    final owner = ownerOf(key);
    if (owner == null ||
        !declared.containsKey(owner) ||
        _used.contains(owner)) {
      _use(key);
    } else {
      _waiting.add(key);
    }
  }

  void _follow(String key) {
    _uses[key]?.forEach(_use);
    for (final name in _names[key] ?? const <String>{}) {
      _byName[name]
          ?.where((each) => ownerOf(each) != null)
          .forEach(_useWithOwner);
    }
    if (key == outside) return;
    _sameSlot[key]?.forEach(_useWithOwner);
    final hash = key.indexOf("#");
    for (final path in _alternatives[key.substring(0, hash)] ?? const {}) {
      _use("$path${key.substring(hash)}");
    }
    if (ownerOf(key) case final owner?) _use(owner);
    for (final member in _members[key] ?? const <String>[]) {
      final starts =
          declared[member]!.withOwner ||
          declared[member]!.allowed ||
          _calledFromOutside.contains(member) ||
          _waiting.contains(member);
      if (starts) _use(member);
    }
  }

  /// Follows every reference from what is known to run, and gives what was not
  /// reached. A member of an unused class is left out, and so is an override.
  List<Finding> settle() {
    _use(outside);
    for (final MapEntry(:key, value: declaration) in declared.entries) {
      if (declaration.entryPoint) _use(key);
      if (declaration.allowed && ownerOf(key) == null) _use(key);
    }
    // A member not converted is not judged, so it runs whenever its class
    // does. One that overrides runs when what it overrides does.
    for (final key in _sameSlot.keys) {
      if (!declared.containsKey(key) && !_overrides.contains(key)) _use(key);
    }
    while (_toFollow.isNotEmpty) {
      _follow(_toFollow.removeLast());
    }
    return [
      for (final MapEntry(:key, value: declaration) in declared.entries)
        if (!_used.contains(key) &&
            !declaration.generated &&
            !_overrides.contains(key) &&
            (ownerOf(key) == null || _used.contains(ownerOf(key))))
          declaration.finding,
    ];
  }
}
