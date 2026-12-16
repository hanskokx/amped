import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'playlist_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of PlaylistLocalizations
/// returned by `PlaylistLocalizations.of(context)`.
///
/// Applications need to include `PlaylistLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/playlist_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: PlaylistLocalizations.localizationsDelegates,
///   supportedLocales: PlaylistLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the PlaylistLocalizations.supportedLocales
/// property.
abstract class PlaylistLocalizations {
  PlaylistLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static PlaylistLocalizations of(BuildContext context) {
    return Localizations.of<PlaylistLocalizations>(
      context,
      PlaylistLocalizations,
    )!;
  }

  static const LocalizationsDelegate<PlaylistLocalizations> delegate =
      _PlaylistLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// Playlist menu entry that keeps only the selected items.
  ///
  /// In en, this message translates to:
  /// **'Crop selected'**
  String get cropSelected;

  /// Playlist menu entry that removes items whose files no longer exist.
  ///
  /// In en, this message translates to:
  /// **'Remove missing files from playlist'**
  String get removeMissingFiles;

  /// Playlist menu entry that deletes the selected files from disk, not just from the playlist.
  ///
  /// In en, this message translates to:
  /// **'Physically remove selected file(s)'**
  String get physicallyRemoveFiles;

  /// Menu entry that opens the playlist entry editor. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Playlist entry...'**
  String get playlistEntryEllipsis;

  /// Playlist menu entry that writes the playlist as an HTML page.
  ///
  /// In en, this message translates to:
  /// **'Generate HTML playlist'**
  String get generateHtmlPlaylist;

  /// Placeholder in the search field of the Jump to file dialog.
  ///
  /// In en, this message translates to:
  /// **'Search the playlist'**
  String get jumpToFileHint;

  /// Message shown in Jump to file when nothing matches.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get jumpToFileNoMatches;
}

class _PlaylistLocalizationsDelegate
    extends LocalizationsDelegate<PlaylistLocalizations> {
  const _PlaylistLocalizationsDelegate();

  @override
  Future<PlaylistLocalizations> load(Locale locale) {
    return SynchronousFuture<PlaylistLocalizations>(
      lookupPlaylistLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_PlaylistLocalizationsDelegate old) => false;
}

PlaylistLocalizations lookupPlaylistLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return PlaylistLocalizationsEn();
  }

  throw FlutterError(
    'PlaylistLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
