/// Masks credentials in text: tokens, passwords and keys, wherever a URL, a
/// header or a field holds them. `ReportRedactor` takes the rest of what is
/// private out of a bug report.
abstract final class Redaction {
  /// What replaces a secret.
  static const String redacted = "***";

  /// Query parameters that carry a credential on any URL, in lower case.
  static const List<String> secretParameters = [
    "x-plex-token",
    "x-emby-token",
    "x-mediabrowser-token",
    "api_key",
    "apikey",
    "token",
    "auth",
    "access_token",
    "refresh_token",
    "id_token",
    "auth_token",
    "authtoken",
    "client_secret",
    "password",
    "signature",
  ];

  /// Subsonic's `t` (token), `s` (salt) and `p` (legacy password): too short to
  /// be told apart from other parameters, so only masked beside its `u=` user.
  static const List<String> _subsonicParameters = ["t", "s", "p"];

  static final RegExp _secretQuery = RegExp(
    "([?&;](?:${secretParameters.map(RegExp.escape).join("|")}))=[^&#\\s\"'<>)]*",
    caseSensitive: false,
  );

  static final RegExp _subsonicQuery = RegExp(
    "([?&](?:${_subsonicParameters.join("|")}))=[^&#\\s\"'<>)]*",
    caseSensitive: false,
  );

  static final RegExp _subsonicUser = RegExp(r"[?&]u=", caseSensitive: false);

  /// `Authorization: Bearer abc`, `Authorization: OAuth abc`, `Basic abc`. No two
  /// parts of it match the same white space, which would take time that grows
  /// with the square of its length.
  static final RegExp _authorization = RegExp(
    r"""(authorization["']?(?=[\s:=])[\s:=]*['"]?)"""
    r"""(?:(bearer|oauth|basic|token|mediabrowser|digest)\b\s*)?[^\s,'":=][^\s,'"]*""",
    caseSensitive: false,
  );

  /// A `Cookie` or `Set-Cookie` header, whose value goes on to the end of the
  /// line.
  static final RegExp _cookie = RegExp(
    r"""(cookie\\{0,7}["']?\s*[:=]\s*)[^\s][^\r\n]*""",
    caseSensitive: false,
  );

  /// `Bearer abc` on its own, as an exception may quote a header's value.
  static final RegExp _scheme = RegExp(
    r"\b(Bearer|OAuth|Basic)\s+[A-Za-z0-9._~+/=-]{8,}",
    caseSensitive: false,
  );

  /// Headers and fields written as `Name: value`, `Name = value`, a Dart map's
  /// `{Name: value}` or JSON's `"name": "value"`, also as JSON inside a string. A
  /// value that opens with a quote goes on to the one that closes it, past any
  /// escaped one, or to the end of the line when it was cut off.
  static final RegExp _field = RegExp(
    r"""((?:x-plex-token|x-emby-token|x-mediabrowser-token|api[_-]?key|"""
    r"""access_token|refresh_token|id_token|auth_token|secret|"""
    r"""session_?id|passwd|password|token)\\{0,7}["']?\s*[:=]\s*)"""
    r"""(?:(\\{1,7}["'])(?:(?!\\{1,7}["']\s*[,}\]])[^\r\n])*"""
    r"""|(")(?:[^"\\\r\n]|\\.)*("?)"""
    r"""|(')(?:[^'\\\r\n]|\\.|'(?=\w))*('?)"""
    r"""|(?:[^\s,"'&}\]]|&(?!\w+=))+)""",
    caseSensitive: false,
  );

  /// `Token="abc"` inside Jellyfin's `Authorization` header.
  static final RegExp _quotedToken = RegExp(
    r'(Token=")[^"]*(")',
    caseSensitive: false,
  );

  /// The start of an address up to its password: `https://user:`. The user name
  /// may hold an `@`, and on a network share a `/`, after a Windows domain. On
  /// anything else, digits up to a `/` are a port.
  static final RegExp _login = RegExp(
    r"\b(?:(?:smb|webdavs?|davs?)://[^:\r\n]*:|\w+://[^/:\r\n]*:(?!\d+/))",
    caseSensitive: false,
  );

  static final RegExp _line = RegExp(r"[^\r\n]+");

  /// Masks `password` in `https://user:password@host`. A typed address may hold
  /// characters that should have been encoded, a `/` or an `@` too, so nothing
  /// marks where the password ends: all up to the last `@` of the line goes, and
  /// with it the host when another `@` follows. Better too much than a password.
  static String _maskLogins(String text) => text.replaceAllMapped(_line, (m) {
    final line = m[0]!;
    final end = line.lastIndexOf("@");
    if (end < 0) return line;
    final login = _login.firstMatch(line.substring(0, end));
    return login == null || login.end == end
        ? line
        : line.replaceRange(login.end, end, redacted);
  });

  /// [text] with every credential in it masked: token and key query
  /// parameters, Subsonic's `t`/`s`/`p`, `Authorization` headers and
  /// bearer tokens, `user:password@` in a URL and token fields.
  ///
  /// Use it on anything that may hold a URL or an error that quotes one
  /// before it is logged or shown: a request URL is signed with the login.
  static String redact(String text) {
    if (text.isEmpty) return text;
    var result = _maskLogins(text)
        .replaceAllMapped(_secretQuery, (m) => "${m[1]}=$redacted")
        .replaceAllMapped(_quotedToken, (m) => "${m[1]}$redacted${m[2]}")
        .replaceAllMapped(
          _authorization,
          (m) => "${m[1]}${m[2] == null ? "" : "${m[2]} "}$redacted",
        )
        .replaceAllMapped(_scheme, (m) => "${m[1]} $redacted")
        .replaceAllMapped(_cookie, (m) => "${m[1]}$redacted")
        .replaceAllMapped(
          _field,
          (m) =>
              "${m[1]}${m[2] ?? m[3] ?? m[5] ?? ""}$redacted"
              "${m[4] ?? m[6] ?? ""}",
        );
    if (_subsonicUser.hasMatch(result)) {
      result = result.replaceAllMapped(
        _subsonicQuery,
        (m) => "${m[1]}=$redacted",
      );
    }
    return result;
  }

  /// [error] as text with its credentials masked.
  static String redactError(Object? error) => redact("$error");
}
