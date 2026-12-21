// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'skin_studio_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class SkinStudioLocalizationsEn extends SkinStudioLocalizations {
  SkinStudioLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get skinStudioFiles => 'Files';

  @override
  String get skinStudioProblems => 'Problems';

  @override
  String get skinStudioNoProblems => 'No problems';

  @override
  String skinStudioProblemPlace(String path, int line) {
    return '$path, line $line';
  }

  @override
  String get skinStudioWarning => 'Warning';

  @override
  String get skinStudioReference => 'Reference';

  @override
  String get skinStudioSearchReference => 'Search the reference';

  @override
  String get skinStudioEvents => 'Events';

  @override
  String get skinStudioFunctions => 'Functions';

  @override
  String skinStudioExtends(String parent) {
    return 'extends $parent';
  }

  @override
  String get skinStudioNoReferenceMatches =>
      'Nothing in the reference matches.';

  @override
  String get skinStudioSave => 'Save';

  @override
  String get skinStudioCompile => 'Compile';

  @override
  String get skinStudioFormat => 'Format';

  @override
  String get skinStudioExport => 'Export';

  @override
  String skinStudioCompiled(String file) {
    return 'Compiled $file';
  }

  @override
  String skinStudioCompileFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count errors',
      one: '1 error',
    );
    return '$_temp0';
  }

  @override
  String get skinStudioNotAScript => 'Open a Maki script (.m) to compile it.';

  @override
  String get skinStudioUnsaved => 'Unsaved changes';

  @override
  String skinStudioCloseTab(String name) {
    return 'Close $name';
  }

  @override
  String get skinStudioKindClassic => 'Classic skin';

  @override
  String get skinStudioKindModern => 'Modern skin';

  @override
  String get skinStudioNothingOpen => 'Choose a file from the list to open it.';

  @override
  String get skinStudioCannotShow => 'This file can\'t be shown here.';

  @override
  String skinStudioImageSize(int width, int height) {
    return '$width × $height pixels';
  }

  @override
  String get skinStudioEditor => 'Code editor';

  @override
  String get skinStudioSuggestions => 'Suggestions';

  @override
  String get skinStudioOpen => 'Open...';

  @override
  String get skinStudioNew => 'New';

  @override
  String get skinStudioSplitRight => 'Split side by side';

  @override
  String get skinStudioSplitDown => 'Split top and bottom';

  @override
  String get skinStudioUnsplit => 'Close the split';

  @override
  String get skinStudioResizeSplit => 'Resize the split';

  @override
  String get skinStudioLeaveTitle => 'Save your changes?';

  @override
  String skinStudioLeaveBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files have changes that aren’t saved.',
      one: '1 file has changes that aren’t saved.',
    );
    return '$_temp0';
  }

  @override
  String get skinStudioDontSave => 'Don’t save';

  @override
  String get skinStudioCancel => 'Cancel';

  @override
  String get skinStudioPreview => 'Preview';

  @override
  String get skinStudioStopPreview => 'Stop preview';

  @override
  String get skinStudioConsole => 'Console';

  @override
  String get skinStudioClearConsole => 'Clear';

  @override
  String get skinStudioConsoleEmpty => 'Nothing reported yet';

  @override
  String get skinStudioPreviewStarted => 'Preview started';

  @override
  String get skinStudioPreviewStopped => 'Preview stopped';
}
