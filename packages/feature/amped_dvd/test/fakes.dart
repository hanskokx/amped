import "dart:convert";

import "package:amped_disc/amped_disc.dart";
import "package:amped_dvd/amped_dvd.dart";
import "package:flutter/foundation.dart";

/// A disc with one feature title and one short extra.
InsertedDisc dvdDisc({
  String label = "THE_MATRIX",
  bool encrypted = false,
  String id = "abc123",
  String? vob,
}) => InsertedDisc(
  mountPath: "/Volumes/$label",
  volumeName: label,
  video: VideoDvd(
    id: id,
    titles: [
      DvdTitle(
        number: 1,
        vobs: ["/Volumes/$label/VIDEO_TS/VTS_01_1.VOB"],
        duration: const Duration(minutes: 3),
      ),
      DvdTitle(
        number: 2,
        vobs: [
          vob ?? "/Volumes/$label/VIDEO_TS/VTS_02_1.VOB",
          "/Volumes/$label/VIDEO_TS/VTS_02_2.VOB",
        ],
        duration: const Duration(hours: 2, minutes: 16),
        chapters: 34,
        encrypted: encrypted,
      ),
      const DvdTitle(
        number: 3,
        vobs: ["/x/VTS_03_1.VOB"],
        duration: Duration(seconds: 4),
      ),
    ],
  ),
);

/// The answer of Wikipedia's search for [pages]: (title, description).
String wikipediaAnswer(List<(String, String)> pages) => jsonEncode({
  "query": {
    "pages": [
      for (final (i, (title, description)) in pages.indexed)
        {
          "pageid": i + 1,
          "title": title,
          "index": i + 1,
          "description": description,
          "extract": "About $title.",
          "fullurl":
              "https://en.wikipedia.org/wiki/${Uri.encodeComponent(title)}",
          "thumbnail": {"source": "https://upload.example/$i.jpg"},
        },
    ],
  },
});

/// Answers a search from [search] by the text searched for, a picture with a
/// few bytes and anything else with a 404; remembers what was asked.
class FakeHttp {
  FakeHttp(this.search);

  final Map<String, String> search;
  final List<Uri> asked = [];
  bool offline = false;

  Future<DvdHttpResponse> call(Uri uri) async {
    asked.add(uri);
    if (offline) throw Exception("no network");
    if (uri.host == "upload.example") {
      return DvdHttpResponse(200, Uint8List.fromList([1, 2, 3]));
    }
    final answer = search[uri.queryParameters["gsrsearch"]];
    return answer == null
        ? DvdHttpResponse(404, Uint8List(0))
        : DvdHttpResponse(200, Uint8List.fromList(utf8.encode(answer)));
  }
}

class FakeMonitor extends ValueNotifier<List<InsertedDisc>> {
  FakeMonitor([super.value = const []]);
}
