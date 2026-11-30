/// A member of a MAKI class as the `.mi` headers declare it.
class MakiMemberInfo {
  const MakiMemberInfo(this.name, this.paramTypes, this.returns);

  /// The member's name as declared.
  final String name;

  /// The lower-cased types of its parameters (`int`, `string`, a class...).
  final List<String> paramTypes;

  /// How many parameters it takes.
  int get params => paramTypes.length;

  /// The lower-cased return type, or null for events and void functions.
  final String? returns;
}

/// A MAKI class: its GUID (how compiled scripts name it), parent class and
/// declared members (lower-cased keys).
class MakiClassInfo {
  const MakiClassInfo({
    required this.name,
    required this.guid,
    required this.parent,
    required this.members,
  });

  final String name;

  /// The lower-cased GUID, as `xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx`.
  final String guid;

  /// The lower-cased parent class name, or null for `Object`.
  final String? parent;

  final Map<String, MakiMemberInfo> members;
}
