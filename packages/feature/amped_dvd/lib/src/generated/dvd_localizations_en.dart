// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'dvd_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class DvdLocalizationsEn extends DvdLocalizations {
  DvdLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String dvdTitleNumber(int number) {
    return 'Title $number';
  }

  @override
  String get dvdEmpty => 'This disc has no video titles.';

  @override
  String get dvdProtectedMark => 'Copy-protected';

  @override
  String dvdProtectedTitle(String title) {
    return 'Can’t play “$title”';
  }

  @override
  String get dvdProtectedBody =>
      'This disc is copy-protected, and Amped does not decrypt discs. Discs without copy protection play.';

  @override
  String get dvdGoneBody => 'The disc is no longer in the drive.';

  @override
  String get dvdMenuChoose => 'Choose the Film…';

  @override
  String get dvdMenuLookUp => 'Look the Film Up Again';

  @override
  String get dvdChooseTitle => 'Choose the Film';

  @override
  String get dvdChooseHint => 'Search for a film';

  @override
  String get dvdChooseSearch => 'Search';

  @override
  String get dvdChooseNone =>
      'No film found. Try another title, or use what you typed.';

  @override
  String get dvdChooseFailed =>
      'The search did not work. Check the connection, or use what you typed.';

  @override
  String get dvdChooseUseTyped => 'Use This Name';

  @override
  String get dvdChooseCancel => 'Cancel';

  @override
  String get dvdChooseUnsure =>
      'Amped is not sure which film this is. Pick the right one.';

  @override
  String get dvdChooseSource => 'Film details from Wikipedia.';

  @override
  String dvdFilmYear(String title, int year) {
    return '$title ($year)';
  }
}
