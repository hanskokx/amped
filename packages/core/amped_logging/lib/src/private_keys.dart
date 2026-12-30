/// The keys whose value a bug report replaces whole, in metadata and in text,
/// and what each is replaced with. `ReportRedactor` lists them with the
/// reasons.
abstract final class PrivateKeys {
  /// Replaces a path.
  static const String path = "<path>";

  /// Replaces an address with a scheme.
  static const String url = "<url>";

  /// Replaces a host name or an IP address.
  static const String host = "<host>";

  /// Replaces any other name.
  static const String name = "<name>";

  /// Replaces a credential.
  static const String secret = "***";

  static const List<String> _hosts = [
    "host",
    "address",
    "server",
    "hostname",
  ];

  static const List<String> _links = ["url", "uri", "link"];

  static const List<String> _places = [
    "path",
    "file",
    "folder",
    "directory",
    "location",
  ];

  static const List<String> _names = [
    "title",
    "album",
    "artist",
    "podcast",
    "episode",
    "station",
    "device",
    "username",
    "filename",
  ];

  /// Names that are replaced in metadata only: in the text of an exception
  /// these words mean other things.
  static const List<String> _metadataNames = [
    "name",
    "user",
    "source",
    "playlist",
    "preset",
    "disc",
    "release",
    "message",
  ];

  /// Credentials, as patterns that match in any case.
  static const List<String> _secrets = [
    "token",
    "password",
    "passwd",
    "passphrase",
    "pwd",
    "secret",
    "credential",
    "cookie",
    "authorization",
    "api[_-]?key",
    "access[_-]?key",
    "private[_-]?key",
    "session[_-]?id",
  ];

  /// Credentials whose word means other things in the text of an exception.
  static const List<String> _metadataSecrets = [
    "auth",
    "signature",
    "session",
    "login",
  ];

  /// Matches a private key in text, without groups.
  static final String pattern =
      "(?:${_ending([..._hosts, ..._links, ..._places, ..._names])}"
      "|\\w*(?:${_anyCase(_secrets.join("|"))})"
      "|host lookup|Command)s?";

  static final RegExp _whole = RegExp(
    "^(?:${_ending([
      ..._hosts,
      ..._links,
      ..._places,
      ..._names,
      ..._metadataNames,
    ])})s?\$",
  );

  static final RegExp _secretEnd = RegExp(
    "(?:${[..._secrets, ..._metadataSecrets].join("|")})s?\$",
    caseSensitive: false,
  );

  /// Whether metadata under [key] is a credential.
  static bool isSecret(String key) => _secretEnd.hasMatch(key);

  /// Whether metadata under [key] is private.
  static bool isPrivate(String key) => isSecret(key) || _whole.hasMatch(key);

  /// Whether [key] names a file, which is replaced with its number.
  static bool isFile(String key) => _isOne(key, const ["file"]);

  /// The placeholder for [value], which [key] says is private.
  static String placeholder(String key, String value) {
    if (_secretEnd.hasMatch(key)) return secret;
    if (_isOne(key, _hosts) || key == "host lookup") return host;
    if (value.contains("://") || _isOne(key, _links)) return url;
    return _isOne(key, _names) || _isOne(key, _metadataNames) ? name : path;
  }

  /// Whether [key] is one of [keys], its plural, or a longer name ending so.
  static bool _isOne(String key, List<String> keys) {
    final String lower = key.toLowerCase();
    return keys.any((end) => lower.endsWith(end) || lower.endsWith("${end}s"));
  }

  /// Matches any of [keys], or a longer name that ends in one.
  static String _ending(List<String> keys) {
    final String lower = keys.join("|");
    final String capital = [
      for (final String key in keys)
        "${key[0].toUpperCase()}${key.substring(1)}",
    ].join("|");
    return "(?:\\w*_)?(?:$lower)|\\w*(?:$capital)"
        "|\\w*(?:${lower.toUpperCase()})";
  }

  /// [pattern] with each letter matching either case, for a pattern whose
  /// other parts tell them apart.
  static String _anyCase(String pattern) => pattern.replaceAllMapped(
    RegExp("[a-z]"),
    (letter) => "[${letter[0]}${letter[0]!.toUpperCase()}]",
  );
}
