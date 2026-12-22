/// How a stream entry of the playlist gets the name of the station that
/// plays at its address, in place of the address itself. The app implements
/// it over a radio directory.
abstract interface class StationNames {
  /// The station names of those of [urls] that have one, by url. A url the
  /// directory knows nothing about is left out, not mapped to an empty
  /// name.
  Future<Map<String, String>> namesFor(Iterable<String> urls);
}
