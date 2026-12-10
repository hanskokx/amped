import "dart:typed_data";

/// What a notification says about an item: the lines and the cover.
class SystemNotice {
  const SystemNotice({required this.title, required this.body, this.artwork});

  final String title;
  final String body;

  /// An embedded cover, JPEG or PNG.
  final Uint8List? artwork;
}

/// A modern skin's own notifier, which has options that the skin keeps.
abstract interface class SkinNotifierControl {
  /// Whether the skin has the option [name].
  bool hasOption(String name);

  /// The value of the option [name], or null when the skin has none.
  String? option(String name);

  void setOption(String name, String value);
}

/// What notifications need from the rest of the app: the playlist, the
/// sources and whichever skin is on. The app implements it.
abstract interface class NotificationsHost {
  /// The notifier of the modern skin that is on, or null when there is none.
  SkinNotifierControl? get skinNotifier;

  /// Whether Amped's own popup stands in for the notifier, because the skin
  /// has no notifier container of its own.
  bool get ownsNotifier;

  /// What the system's notification says about [item], one of the items the
  /// host reported playing.
  Future<SystemNotice> noticeFor(Object item);

  /// Adds the items at [locations] to the playlist, and plays the first when
  /// [play].
  Future<void> openItems(List<String> locations, {required bool play});
}
