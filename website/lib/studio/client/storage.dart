/// Keeps the user's work in the browser, so that a reload doesn't lose it.
library;

import 'dart:convert';

import 'package:universal_web/web.dart' as web;

const String draftKey = 'amped.studio.draft';

/// What is being worked on.
class Draft {
  Draft({
    required this.source,
    required this.saved,
    required this.label,
    this.file,
    this.bundled,
    Map<String, int>? values,
    this.sampleTitle = 'Sample Artist - Sample Song',
  }) : values = values ?? {};

  /// The text in the editor.
  String source;

  /// The text as it was opened or last downloaded. While [source] differs,
  /// there is work that only this browser holds.
  String saved;

  /// What the document is called on the page.
  String label;

  /// The name to download it under, once it has one.
  String? file;

  /// The file of the preset that comes with Amped which this began as, if it
  /// did.
  String? bundled;

  /// The settings the user has changed, by control ID, and the title's switch.
  final Map<String, int> values;

  String sampleTitle;

  bool get unsaved => source != saved;

  String encode() => jsonEncode({
    'version': 1,
    'source': source,
    'saved': saved,
    'label': label,
    'file': file,
    'bundled': bundled,
    'values': values,
    'sampleTitle': sampleTitle,
  });

  /// The draft [text] holds, or null when it holds none that can be read.
  static Draft? decode(String? text) {
    if (text == null) return null;
    try {
      final data = jsonDecode(text) as Map<String, Object?>;
      return Draft(
        source: data['source']! as String,
        saved: data['saved']! as String,
        label: data['label']! as String,
        file: data['file'] as String?,
        bundled: data['bundled'] as String?,
        values: {
          for (final MapEntry(:key, :value) in (data['values']! as Map<String, Object?>).entries)
            key: (value! as num).toInt(),
        },
        sampleTitle: data['sampleTitle']! as String,
      );
    } on Object {
      return null;
    }
  }
}

/// Reads the saved draft. Browser storage can be missing or refuse, in a
/// private window for one.
Draft? readDraft() {
  try {
    return Draft.decode(web.window.localStorage.getItem(draftKey));
  } on Object {
    return null;
  }
}

/// Saves [draft]. Returns whether the browser took it.
bool writeDraft(Draft draft) {
  try {
    web.window.localStorage.setItem(draftKey, draft.encode());
    return true;
  } on Object {
    return false;
  }
}
