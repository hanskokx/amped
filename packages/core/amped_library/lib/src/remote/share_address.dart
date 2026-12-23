import "remote_location.dart";

/// A typed share address, taken apart. [secure] is null unless a scheme said
/// whether the connection is encrypted.
typedef ShareAddress = ({
  String host,
  int? port,
  List<String> path,
  bool? secure,
});

/// Takes apart what was typed or pasted as a server's address: a host name, a
/// Windows path (`\\nas\Music`) or a URL (`https://nas:8443/dav/`). A name and
/// password in it are left out. The host is empty when there is none.
ShareAddress parseShareAddress(String typed) {
  var rest = typed.trim().replaceAll(r"\", "/");
  String? scheme;
  final separator = rest.indexOf("://");
  if (separator >= 0) {
    scheme = rest.substring(0, separator).toLowerCase();
    rest = rest.substring(separator + 3);
  }
  final parts = rest.split("/").where((part) => part.isNotEmpty).toList();
  var authority = parts.isEmpty ? "" : parts.removeAt(0);
  authority = authority.substring(authority.lastIndexOf("@") + 1);
  final (host, port) = _hostAndPort(authority);
  return (
    host: host,
    port: port,
    // Only a URL has escapes; in a typed path `%` is part of the name.
    path: scheme == null ? parts : [for (final part in parts) _decoded(part)],
    secure: switch (scheme) {
      "https" || "webdavs" || "davs" => true,
      "http" || "webdav" || "dav" => false,
      _ => null,
    },
  );
}

/// The URL of a folder on a share, without credentials. [secure] is for
/// WebDAV and [smb1Only] for Samba.
String shareUrl({
  required RemoteScheme scheme,
  required String host,
  int? port,
  List<String> path = const [],
  bool secure = true,
  bool smb1Only = false,
}) => Uri(
  scheme: switch (scheme) {
    RemoteScheme.smb => "smb",
    RemoteScheme.webdav => secure ? "webdavs" : "webdav",
  },
  host: host,
  port: port,
  pathSegments: path,
  query: scheme == RemoteScheme.smb && smb1Only ? "smb=1" : null,
).toString();

/// `nas:445` and `[fe80::1]:445` have a port; a bare `fe80::1` is all host.
(String, int?) _hostAndPort(String authority) {
  final match = RegExp(
    r"^(?:\[([^\]]*)\]|([^:\[]*))(?::(\d*))?$",
  ).firstMatch(authority);
  if (match == null) return (authority, null);
  return (match[1] ?? match[2] ?? "", int.tryParse(match[3] ?? ""));
}

String _decoded(String part) {
  try {
    return Uri.decodeComponent(part);
  } on ArgumentError {
    // A `%` that starts no escape.
    return part;
  }
}
