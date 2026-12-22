import "package:amped_playlist/amped_playlist.dart";
import "package:amped_radio/amped_radio.dart";

/// Resolves the names of the stations that play at stream addresses, over
/// the Radio Browser directory. It asks the directory one address at a
/// time, so it is not asked too much of, and keeps the names it found for
/// the run, so each address is asked once.
class DirectoryStationNames implements StationNames {
  DirectoryStationNames({required this._directory, this._known});

  final RadioBrowserApi _directory;

  /// Where the app's own radio already knows a station by its address, so
  /// its name is taken without asking the directory.
  final RadioStation? Function(String url)? _known;

  /// The names found this run, by url. Only hits are kept: a miss may be a
  /// network failure, and the address is asked again later.
  final Map<String, String> _found = {};

  @override
  Future<Map<String, String>> namesFor(Iterable<String> urls) async {
    final names = <String, String>{};
    for (final url in urls.toSet()) {
      // Only streams: not source tracks or other schemes.
      if (!RadioStation.isStream(url)) continue;
      final cached = _found[url];
      if (cached != null) {
        names[url] = cached;
        continue;
      }
      final known = _known?.call(url);
      if (known != null) {
        _found[url] = known.name;
        names[url] = known.name;
        continue;
      }
      final result = await _directory.byUrl(url);
      if (result.isSuccess) {
        for (final station in result.value) {
          if (station.name.isNotEmpty) {
            _found[url] = station.name;
            names[url] = station.name;
            break;
          }
        }
      }
    }
    return names;
  }
}
