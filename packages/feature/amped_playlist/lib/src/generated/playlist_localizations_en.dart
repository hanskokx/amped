// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'playlist_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class PlaylistLocalizationsEn extends PlaylistLocalizations {
  PlaylistLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get cropSelected => 'Crop selected';

  @override
  String get removeMissingFiles => 'Remove missing files from playlist';

  @override
  String get physicallyRemoveFiles => 'Physically remove selected file(s)';

  @override
  String get playlistEntryEllipsis => 'Playlist entry...';

  @override
  String get generateHtmlPlaylist => 'Generate HTML playlist';

  @override
  String get jumpToFileHint => 'Search the playlist';

  @override
  String get jumpToFileNoMatches => 'No matches';
}
