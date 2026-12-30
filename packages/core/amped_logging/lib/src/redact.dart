/// What replaces a secret.
const String redacted = "***";

/// Query parameters that carry a credential on any URL, in lower case.
const List<String> secretParameters = [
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
const List<String> _subsonicParameters = ["t", "s", "p"];

final RegExp _secretQuery = RegExp(
  "([?&;](?:${secretParameters.map(RegExp.escape).join("|")}))=[^&#\\s\"'<>)]*",
  caseSensitive: false,
);

final RegExp _subsonicQuery = RegExp(
  "([?&](?:${_subsonicParameters.join("|")}))=[^&#\\s\"'<>)]*",
  caseSensitive: false,
);

final RegExp _subsonicUser = RegExp(r"[?&]u=", caseSensitive: false);

/// `Authorization: Bearer abc`, `Authorization: OAuth abc`, `Basic abc`. No two
/// parts of it match the same white space, which would take time that grows
/// with the square of its length.
final RegExp _authorization = RegExp(
  r"""(authorization["']?(?=[\s:=])[\s:=]*['"]?)"""
  r"""(?:(bearer|oauth|basic|token|mediabrowser|digest)\b\s*)?[^\s,'":=][^\s,'"]*""",
  caseSensitive: false,
);

/// A `Cookie` or `Set-Cookie` header, whose value goes on to the end of the
/// line.
final RegExp _cookie = RegExp(
  r"""(cookie\\{0,7}["']?\s*[:=]\s*)[^\s][^\r\n]*""",
  caseSensitive: false,
);

/// `Bearer abc` on its own, as an exception may quote a header's value.
final RegExp _scheme = RegExp(
  r"\b(Bearer|OAuth|Basic)\s+[A-Za-z0-9._~+/=-]{8,}",
  caseSensitive: false,
);

/// Headers and fields written as `Name: value`, `Name = value`, a Dart map's
/// `{Name: value}` or JSON's `"name": "value"`, also as JSON inside a string. A
/// value that opens with a quote goes on to the one that closes it, past any
/// escaped one, or to the end of the line when it was cut off.
final RegExp _field = RegExp(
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
final RegExp _quotedToken = RegExp(r'(Token=")[^"]*(")', caseSensitive: false);

/// `https://user:password@host`. A typed address may hold a space or an `@`
/// that is not encoded, so the password goes on to the last `@` before the
/// path.
final RegExp _userInfo = RegExp(r"(\b\w+://[^/:@\r\n]*:)[^/\r\n]+(@)");

/// [text] with every credential in it masked: token and key query
/// parameters, Subsonic's `t`/`s`/`p`, `Authorization` headers and
/// bearer tokens, `user:password@` in a URL and token fields.
///
/// Use it on anything that may hold a URL or an error that quotes one
/// before it is logged or shown: a request URL is signed with the login.
String redact(String text) {
  if (text.isEmpty) return text;
  var result = text
      .replaceAllMapped(_secretQuery, (m) => "${m[1]}=$redacted")
      .replaceAllMapped(_quotedToken, (m) => "${m[1]}$redacted${m[2]}")
      .replaceAllMapped(_userInfo, (m) => "${m[1]}$redacted${m[2]}")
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
String redactError(Object? error) => redact("$error");
