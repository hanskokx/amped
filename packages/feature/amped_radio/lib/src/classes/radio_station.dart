/// A station of a radio directory, as its listing gives it.
class RadioStation {
  const RadioStation({
    required this.id,
    required this.name,
    required this.streamUrl,
    this.genre = "",
    this.codec = "",
    this.bitrate = 0,
    this.logo,
  });

  /// Reads a station saved by [toJson], or null when [json] is not one.
  static RadioStation? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json["id"];
    final name = json["name"];
    final url = json["streamUrl"];
    if (id is! String || name is! String || url is! String) return null;
    return RadioStation(
      id: id,
      name: name,
      streamUrl: url,
      genre: json["genre"] is String ? json["genre"] as String : "",
      codec: json["codec"] is String ? json["codec"] as String : "",
      bitrate: json["bitrate"] is int ? json["bitrate"] as int : 0,
      logo: json["logo"] is String ? json["logo"] as String : null,
    );
  }

  /// The directory's name for the station, unique across directories.
  final String id;

  final String name;

  /// What the player is given to listen: the stream.
  final String streamUrl;

  final String genre;

  /// The stream's format, such as MP3 or AAC; empty when unknown.
  final String codec;

  /// The stream's bitrate in kilobits per second; 0 when unknown.
  final int bitrate;

  /// The address of the station's picture, if it has one.
  final String? logo;

  /// What is kept of the station as a favorite.
  Map<String, Object?> toJson() => {
    "id": id,
    "name": name,
    "streamUrl": streamUrl,
    "genre": genre,
    "codec": codec,
    "bitrate": bitrate,
    "logo": logo,
  };

  /// Whether [other] is this station: the same id, or the same stream.
  bool sameAs(RadioStation other) =>
      other.id == id || other.streamUrl == streamUrl;

  /// Whether [location] is the address of a stream a station plays.
  static bool isStream(String location) {
    final uri = Uri.tryParse(location);
    return uri != null &&
        (uri.scheme == "http" || uri.scheme == "https") &&
        uri.host.isNotEmpty;
  }

  @override
  bool operator ==(Object other) => other is RadioStation && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
