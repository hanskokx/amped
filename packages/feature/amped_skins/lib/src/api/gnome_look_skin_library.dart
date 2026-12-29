part of "archive_skin_library.dart";

/// One Audacious skin listed on gnome-look.org.
class GnomeLookSkin extends ArchiveSkin {
  const GnomeLookSkin({
    required super.id,
    required super.name,
    required this.contentId,
    required this.fileName,
    this.preview,
  });

  /// gnome-look's own number for the skin.
  final String contentId;

  /// The skin file's name, whose ending tells what kind of archive it is.
  final String fileName;

  /// A picture of the skin, when its author gave one.
  final Uri? preview;

  @override
  String get installFileName => fileName;

  @override
  Uri get pageUrl => Uri.https("www.gnome-look.org", "/p/$contentId");

  @override
  Uri get previewUrl =>
      preview ?? (throw const ArchiveLibraryException("No preview"));
}

/// The Audacious skins on gnome-look.org, read through the OpenDesktop API it
/// runs on. The listing is a few hundred skins, and the API serves no page
/// smaller than ten, so a whole listing is fetched once and paged here.
class _GnomeLookSkins {
  _GnomeLookSkins(this._get);

  final Future<Uint8List> Function(Uri url) _get;

  static const String _host = "api.opendesktop.org";

  /// The category of skins for Audacious and its relatives.
  static const String _category = "129";

  /// The most skins the API answers with at once.
  static const int _batch = 100;

  String? _listed;
  Future<List<GnomeLookSkin>>? _listing;

  /// [rows] skins matching [query] from index [start] on, in the order [sort].
  Future<ArchiveSkinPage> browse(
    String query,
    SkinSort sort,
    int start,
    int rows,
  ) async {
    final key = "${sort.name} $query";
    // A shuffle is new every time it is started over.
    if (_listed != key || (sort == SkinSort.random && start == 0)) {
      _listed = key;
      _listing = _list(query, sort);
    }
    final List<GnomeLookSkin> all;
    try {
      all = await _listing!;
    } on Object {
      _listed = null;
      rethrow;
    }
    final from = min(start, all.length);
    final to = min(start + rows, all.length);
    return ArchiveSkinPage(
      all.sublist(from, to),
      all.length,
      next: start + rows,
    );
  }

  Future<List<GnomeLookSkin>> _list(String query, SkinSort sort) async {
    final skins = <GnomeLookSkin>[];
    var seen = 0;
    for (var page = 0; ; page++) {
      final json = await _json(
        Uri.https(_host, "/ocs/v1/content/data", {
          "categories": _category,
          "sortmode": sort == SkinSort.popular ? "down" : "new",
          if (query.isNotEmpty) "search": query,
          "pagesize": "$_batch",
          "page": "$page",
          "format": "json",
        }),
      );
      final data = json["data"] as List<dynamic>? ?? const [];
      seen += data.length;
      skins.addAll([
        for (final item in data)
          if (item is Map<String, dynamic>) ?_skin(item),
      ]);
      final total = int.tryParse("${json["totalitems"]}") ?? 0;
      if (data.isEmpty || seen >= total) break;
    }
    if (sort == SkinSort.random) skins.shuffle();
    return skins;
  }

  /// The skin of one listed [item], null when it offers no file Amped opens.
  static GnomeLookSkin? _skin(Map<String, dynamic> item) {
    final file = _file(item);
    if (file == null) return null;
    final id = "${item["id"]}";
    final name = "${item["name"] ?? ""}".trim();
    final preview = "${item["smallpreviewpic1"] ?? item["previewpic1"] ?? ""}";
    return GnomeLookSkin(
      id: "gnomelook_$id",
      contentId: id,
      name: name.isEmpty ? file.name : name,
      fileName: file.name,
      preview: preview.isEmpty ? null : Uri.tryParse(preview),
    );
  }

  /// The first of [item]'s files that is a skin archive.
  static ({String name, String link})? _file(Map<String, dynamic> item) {
    for (var i = 1; item.containsKey("downloadname$i"); i++) {
      final name = "${item["downloadname$i"]}".split(RegExp(r"[\\/]")).last;
      final link = "${item["downloadlink$i"] ?? ""}";
      final opens = SkinFileType.values.any(
        (type) => type != SkinFileType.wal && type.matches(name),
      );
      if (opens && link.isNotEmpty) return (name: name, link: link);
    }
    return null;
  }

  /// The skin's archive. Download links expire, so a fresh one is asked for.
  Future<Uint8List> download(GnomeLookSkin skin) async {
    final json = await _json(
      Uri.https(_host, "/ocs/v1/content/data/${skin.contentId}", {
        "format": "json",
      }),
    );
    final data = json["data"];
    final item = data is List<dynamic> && data.isNotEmpty ? data.first : null;
    final file = item is Map<String, dynamic> ? _file(item) : null;
    if (file == null) throw const ArchiveLibraryException("No skin file");
    return _get(Uri.parse(file.link));
  }

  Future<Map<String, dynamic>> _json(Uri url) async {
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(await _get(url)));
    } on FormatException {
      throw const ArchiveLibraryException("Unexpected reply");
    }
    if (json is! Map<String, dynamic> || json["status"] != "ok") {
      throw const ArchiveLibraryException("Unexpected reply");
    }
    return json;
  }
}
