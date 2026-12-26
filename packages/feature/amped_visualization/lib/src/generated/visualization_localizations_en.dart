// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'visualization_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class VisualizationLocalizationsEn extends VisualizationLocalizations {
  VisualizationLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get startStopPlugin => 'Start/Stop plug-in';

  @override
  String get selectPlugin => 'Visualizers...';

  @override
  String get visActive => 'Active';

  @override
  String visPresetAuthor(String author) {
    return 'By $author';
  }

  @override
  String get copyVisPreset => 'Copy';

  @override
  String visPresetCopyName(String name) {
    return '$name copy';
  }

  @override
  String get editVisPreset => 'Edit in the studio';

  @override
  String get importVisPreset => 'Import preset...';

  @override
  String get pluginNoConfiguration => 'This plug-in has no configuration.';

  @override
  String get applyAction => 'Apply';

  @override
  String get visualizersHint =>
      'Pick the visualizer that plays, tune its settings, or make your own in the studio.';

  @override
  String get visualizers => 'Visualizers';

  @override
  String get launchVisStudio => 'Launch Visualization Studio';

  @override
  String get visShowSongTitle => 'Show song title';

  @override
  String get renameVisPreset => 'Rename…';
}
