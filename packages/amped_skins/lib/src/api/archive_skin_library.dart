import "dart:convert";
import "dart:io";
import "dart:math";
import "dart:typed_data";

/// One skin in the Internet Archive's skin collection
/// (archive.org/details/winampskins), where each skin is an item of its own.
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
  const ArchiveSkinPage(this.skins, this.total, {this.next});

  final List<ArchiveSkin> skins;
  final int total;

  /// Where the page after this one starts, when [skins] leaves out some of
  /// what the archive sent; null when it holds all of it.
  final int? next;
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

  /// The collection page, for people to browse.
  static final Uri collectionUrl = Uri.parse(
    "https://archive.org/details/winampskins",
  );

  /// The skins shown per page.
  static const int pageSize = 24;

  final HttpClient Function() _clientFactory;

  /// The archive's query for skins matching [text]: the collection's skins
  /// (leaving out the packs and collections of them), narrowed to titles
  /// holding every word of [text].
  static String queryFor(String text) {
    // Everything but letters and digits is query syntax to the archive.
    final words = text
        .split(RegExp(r"[^\p{L}\p{N}]+", unicode: true))
        .where((word) => word.isNotEmpty);
    return [
      "collection:winampskins",
      "skintype:(wsz OR wal)",
      if (words.isNotEmpty) "title:(${words.join(" AND ")})",
    ].join(" AND ");
  }

  /// Skins matching [query], or all of them when blank, in the order [sort].
  /// [offset] is the index of the first skin wanted.
  Future<ArchiveSkinPage> browse({
    String query = "",
    SkinSort sort = SkinSort.popular,
    int offset = 0,
  }) async {
    final body = await _getBytes(
      endpoint.replace(
        queryParameters: {
          "q": queryFor(query),
          "fl[]": ["identifier", "title", "skintype"],
          "sort[]": sort.order,
          "rows": "$pageSize",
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
    final name = await fileName(skin);
    if (name == null) throw const ArchiveLibraryException("No skin file");
    return _getBytes(
      Uri.https("archive.org", "/download/${skin.id}/$name"),
    );
  }

  /// The preview image bytes of [skin].
  Future<Uint8List> screenshot(ArchiveSkin skin) => _getBytes(skin.previewUrl);

  Future<Uint8List> _getBytes(Uri url) async {
    final client = _clientFactory()..userAgent = "amped";
    try {
      final request = await client.getUrl(url);
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        throw ArchiveLibraryException("HTTP ${response.statusCode}");
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response) {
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
