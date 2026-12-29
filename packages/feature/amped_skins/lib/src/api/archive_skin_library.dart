import "dart:convert";
import "dart:io";
import "dart:math";
import "dart:typed_data";

import "package:amped_skin/amped_skin.dart";

part "gnome_look_skin_library.dart";

/// One skin on the Internet Archive, where each skin is an item of its own in
/// the collection of classic skins (archive.org/details/winampskins) or of
/// modern ones (archive.org/details/winampskinsmodern).
class ArchiveSkin {
  const ArchiveSkin({
    required this.id,
    required this.name,
    this.modern = false,
  });

  /// Reads one document of the archive's search reply.
  factory ArchiveSkin.fromJson(Map<String, dynamic> json) => ArchiveSkin(
    id: json["identifier"] as String,
    name: _name(json["title"], json["identifier"] as String),
    modern: json["skintype"] == "wal",
  );

  /// The archive's identifier for the item, like `winampskin_Pika_Amp`.
  final String id;

  /// The name the skin goes by, without the extension.
  final String name;

  /// Whether this is a modern (Wasabi, `.wal`) skin rather than a classic one.
  final bool modern;

  /// For display and as the installed name.
  String get title => name;

  /// [name] with the extension of the skin's kind, so a classic skin installs
  /// as the `.wsz` it is whatever it was uploaded as.
  String get installFileName => "$name${modern ? ".wal" : ".wsz"}";

  /// The item's page on archive.org.
  Uri get pageUrl => Uri.https("archive.org", "/details/$id");

  /// The item's preview image, which the archive makes for every item.
  Uri get previewUrl => Uri.https("archive.org", "/services/img/$id");

  /// The item's file listing, which names the skin file to download.
  Uri get filesUrl => Uri.https("archive.org", "/metadata/$id/files");

  static final RegExp _label = RegExp(r"^[^:]{1,20}\sSkin:\s*");
  static final RegExp _extension = RegExp(
    r"\.(wsz|zip|wal)$",
    caseSensitive: false,
  );

  /// Titles read like `<label>: Dark4.wsz` or `<label>: Pika_Amp`; this keeps
  /// the skin's own name.
  static String _name(Object? title, String id) {
    final text = (title is String ? title : id)
        .replaceFirst(_label, "")
        .replaceFirst(_extension, "")
        .trim();
    return text.isEmpty ? id : text;
  }
}

/// A page of skins and how many the whole listing holds.
class ArchiveSkinPage {
  const ArchiveSkinPage(
    this.skins,
    this.total, {
    this.next,
    this.down = const {},
  });

  final List<ArchiveSkin> skins;
  final int total;

  /// Where the page after this one starts, when [skins] leaves out some of
  /// what the archive sent; null when it holds all of it.
  final int? next;

  /// The kinds whose source failed to answer, or lists nothing at all.
  final Set<SkinKind> down;
}

/// Which kinds of skin the listing holds.
enum SkinKind {
  all("", ""),
  classic("winampskins", "wsz"),
  modern("winampskinsmodern", "wal"),
  audacious("", "");

  const SkinKind(this.collection, this.type);

  /// The archive's collection of the kind and its `skintype` there; blank for
  /// what does not come from the archive.
  final String collection;
  final String type;

  /// The kinds that each have a source of their own.
  static const Set<SkinKind> sources = {classic, modern, audacious};
}

/// The orders the listing can come in.
enum SkinSort {
  /// Most downloaded first.
  popular("downloads desc"),

  /// Most recently added first.
  newest("addeddate desc"),

  /// A fresh shuffle on every request.
  random("random");

  const SkinSort(this.order);

  /// The archive's own name for the order.
  final String order;
}

/// Thrown when the archive can't be reached or answers badly.
class ArchiveLibraryException implements Exception {
  const ArchiveLibraryException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A client for the Internet Archive's search and download endpoints.
class ArchiveSkinLibrary {
  ArchiveSkinLibrary({HttpClient Function()? clientFactory})
    : _clientFactory = clientFactory ?? HttpClient.new;

  static final Uri endpoint = Uri.parse(
    "https://archive.org/advancedsearch.php",
  );

  /// The page of the collection of modern skins, for people to browse.
  static final Uri modernCollectionUrl = Uri.parse(
    "https://archive.org/details/winampskinsmodern",
  );

  /// The page of the collection of classic skins, for people to browse.
  static final Uri collectionUrl = Uri.parse(
    "https://archive.org/details/winampskins",
  );

  /// The page of Audacious skins, for people to browse.
  static final Uri gnomeLookUrl = Uri.parse(
    "https://www.gnome-look.org/browse?cat=129",
  );

  /// The skins shown per page.
  static const int pageSize = 24;

  final HttpClient Function() _clientFactory;
  late final _GnomeLookSkins _gnomeLook = _GnomeLookSkins(_getBytes);

  /// The archive's query for skins of [kind] matching [text]: its collection's
  /// skins (leaving out the packs and collections of them), narrowed to titles
  /// holding every word of [text].
  static String queryFor(String text, [SkinKind kind = SkinKind.classic]) {
    // Everything but letters and digits is query syntax to the archive.
    final words = text
        .split(RegExp(r"[^\p{L}\p{N}]+", unicode: true))
        .where((word) => word.isNotEmpty);
    return [
      "collection:${kind.collection}",
      "skintype:${kind.type}",
      if (words.isNotEmpty) "title:(${words.join(" AND ")})",
    ].join(" AND ");
  }

  /// Skins of [kind] matching [query], or all of them when blank, in the order
  /// [sort].
  /// [offset] is the index of the first skin wanted.
  ///
  /// With all kinds, classic, modern and Audacious skins take turns, each in
  /// [sort]'s order among its own kind: there are a hundred times as many
  /// classic ones, which would otherwise bury the others. A source that is
  /// down is left out and named in [ArchiveSkinPage.down]; only all of them
  /// being down fails.
  ///
  /// A source that lists nothing at all, with nothing searched for, is down
  /// too: its collection is gone.
  Future<ArchiveSkinPage> browse({
    String query = "",
    SkinSort sort = SkinSort.popular,
    SkinKind kind = SkinKind.all,
    int offset = 0,
  }) async {
    if (kind != SkinKind.all) {
      final page = await _source(query, sort, kind, offset, pageSize);
      if (_listsNothing(page, query, offset)) {
        throw const ArchiveLibraryException("Nothing is listed");
      }
      return page;
    }
    const share = pageSize ~/ 3;
    final down = <SkinKind>{};
    ArchiveLibraryException? failure;
    final pages = await Future.wait([
      for (final source in SkinKind.sources)
        _source(query, sort, source, offset ~/ pageSize * share, share)
            .then((page) {
              if (_listsNothing(page, query, offset)) down.add(source);
              return page;
            })
            .onError<ArchiveLibraryException>((error, _) {
              down.add(source);
              failure = error;
              return const ArchiveSkinPage([], 0);
            }),
    ]);
    if (down.length == SkinKind.sources.length) {
      throw failure ?? const ArchiveLibraryException("Nothing is listed");
    }
    return ArchiveSkinPage(
      [
        for (var i = 0; i < share; i++)
          for (final page in pages)
            if (i < page.skins.length) page.skins[i],
      ],
      // Three times the longest listing, and no further than the archive lets
      // its share be paged.
      min(
        3 * pages.map((page) => page.total).reduce(max),
        deepPagingLimit ~/ share * pageSize,
      ),
      next: offset + pageSize,
      down: down,
    );
  }

  static bool _listsNothing(ArchiveSkinPage page, String query, int offset) =>
      query.isEmpty && offset == 0 && page.total == 0;

  /// [rows] skins of the one kind, from the site that has them. [offset] is
  /// the archive's index, or gnome-look's own.
  Future<ArchiveSkinPage> _source(
    String query,
    SkinSort sort,
    SkinKind kind,
    int offset,
    int rows,
  ) => kind == SkinKind.audacious
      ? _gnomeLook.browse(query, sort, offset, rows)
      // The archive pages by number, so its offset counts whole pages.
      : _search(query, sort, kind, offset * (pageSize ~/ rows), rows);

  Future<ArchiveSkinPage> _search(
    String query,
    SkinSort sort,
    SkinKind kind,
    int offset,
    int rows,
  ) async {
    final body = await _getBytes(
      endpoint.replace(
        queryParameters: {
          "q": queryFor(query, kind),
          "fl[]": ["identifier", "title", "skintype"],
          "sort[]": sort.order,
          "rows": "$rows",
          // The archive ignores `start` and answers with the first page
          // again, which is what kept the browser spinning; it pages by
          // number from 1.
          "page": "${pageNumber(offset)}",
          "output": "json",
        },
      ),
    );
    return parsePage(utf8.decode(body), offset);
  }

  /// The 1-based page of the archive's search that holds [offset].
  static int pageNumber(int offset) => offset ~/ pageSize + 1;

  /// The most results the archive's search lets anyone page through.
  static const int deepPagingLimit = 10000;

  /// Reads a search reply to the request starting at [offset].
  static ArchiveSkinPage parsePage(String body, int offset) {
    final Object? json;
    try {
      json = jsonDecode(body);
    } on FormatException {
      throw const ArchiveLibraryException("Unexpected reply");
    }
    if (json is Map<String, dynamic> && json["error"] != null) {
      throw ArchiveLibraryException("${json["error"]}");
    }
    final response = json is Map<String, dynamic> ? json["response"] : null;
    if (response is! Map<String, dynamic>) {
      throw const ArchiveLibraryException("Unexpected reply");
    }
    final docs = response["docs"] as List<dynamic>? ?? const [];
    return ArchiveSkinPage(
      [
        for (final doc in docs)
          if (doc is Map<String, dynamic> && doc["identifier"] is String)
            ArchiveSkin.fromJson(doc),
      ],
      // Past the limit the archive answers with an error, so stop there.
      min(response["numFound"] as int? ?? 0, deepPagingLimit),
      next: offset + docs.length,
    );
  }

  /// The skin file's name in [skin]'s item, null when it has none.
  Future<String?> fileName(ArchiveSkin skin) async {
    final json = jsonDecode(utf8.decode(await _getBytes(skin.filesUrl)));
    final result = json is Map<String, dynamic> ? json["result"] : null;
    if (result is! List<dynamic>) {
      throw const ArchiveLibraryException("Unexpected reply");
    }
    for (final file in result) {
      final name = file is Map<String, dynamic> ? file["name"] : null;
      if (name is String && RegExp(r"\.(wsz|zip|wal)$").hasMatch(name)) {
        return name;
      }
    }
    return null;
  }

  /// The archive bytes of [skin].
  Future<Uint8List> download(ArchiveSkin skin) async {
    if (skin is GnomeLookSkin) return _gnomeLook.download(skin);
    final name = await fileName(skin);
    if (name == null) throw const ArchiveLibraryException("No skin file");
    return _getBytes(
      Uri.https("archive.org", "/download/${skin.id}/$name"),
    );
  }

  /// Whether the internet answers at all, to tell being offline apart from the
  /// skin sites being down. It opens a connection to a public name server and
  /// sends nothing.
  Future<bool> isOnline() async {
    for (final host in const ["1.1.1.1", "9.9.9.9"]) {
      try {
        final socket = await Socket.connect(
          host,
          443,
          timeout: const Duration(seconds: 5),
        );
        socket.destroy();
        return true;
      } on SocketException {
        continue;
      }
    }
    return false;
  }

  /// The preview image bytes of [skin].
  Future<Uint8List> screenshot(ArchiveSkin skin) => _getBytes(skin.previewUrl);

  Future<Uint8List> _getBytes(Uri url) async {
    final client = _clientFactory()
      ..userAgent = "amped"
      ..connectionTimeout = const Duration(seconds: 15)
      ..idleTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(url);
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        throw ArchiveLibraryException("HTTP ${response.statusCode}");
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(const Duration(seconds: 20))) {
        builder.add(chunk);
      }
      return builder.takeBytes();
    } on ArchiveLibraryException {
      rethrow;
    } on Object catch (error) {
      throw ArchiveLibraryException("$error");
    } finally {
      client.close();
    }
  }
}
