/// Where a shared preset goes in the page's address.
library;

/// The longest link that goes through the server, which would refuse a much
/// longer one.
const int _longest = 8000;

/// The link for [fragment] (`p=...`) on the site at [origin]: in the query of
/// `/s`, where the website can draw the preset's preview, or, when it is too
/// long for that, in the fragment of the studio's address.
String shareAddress(String origin, String fragment) {
  final link = "$origin/s?$fragment";
  return link.length <= _longest ? link : "$origin/studio#$fragment";
}

/// The preset an address carries, as `p=...`, given its [search] (`?...`) and
/// [hash] (`#...`). A hash that holds something else is given as it is.
String? linkIn(String search, String hash) {
  for (final part in _parts(search)) {
    if (part.startsWith("p=")) return part;
  }
  return hash.length > 1 ? hash.substring(1) : null;
}

/// [search] without the preset.
String withoutLink(String search) {
  final rest = _parts(search).where((part) => !part.startsWith("p=")).join("&");
  return rest.isEmpty ? "" : "?$rest";
}

// Split by hand: a preset is written with no character a query escapes, and
// what else is there is passed on as it is.
Iterable<String> _parts(String search) => search.startsWith("?")
    ? search.substring(1).split("&").where((part) => part.isNotEmpty)
    : const [];
