/// What the studio keeps in the browser, so that a reload doesn't lose the
/// work.
library;

import "dart:convert";

import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:web/web.dart" as web;

const String draftKey = "amped.studio.draft";
const String wrapKey = "amped-studio-wrap";

/// What is being worked on, as kept.
class Draft {
  Draft({
    required this.source,
    required this.saved,
    required this.label,
    this.file,
    this.bundled,
    Map<String, int>? values,
    this.sampleTitle = defaultSampleTitle,
  }) : values = values ?? {};

  factory Draft.of(StudioDocument document) => Draft(
    source: document.text,
    saved: document.saved,
    label: document.label,
    file: document.file,
    bundled: document.bundled,
    values: Map.of(document.values),
    sampleTitle: document.sampleTitle,
  );

  final String source;
  final String saved;
  final String label;
  final String? file;
  final String? bundled;
  final Map<String, int> values;
  final String sampleTitle;

  bool get unsaved => source != saved;

  StudioDocument document() => StudioDocument(
    source: source,
    saved: saved,
    label: label,
    file: file,
    bundled: bundled,
    values: Map.of(values),
    sampleTitle: sampleTitle,
  );

  String encode() => jsonEncode({
    "version": 1,
    "source": source,
    "saved": saved,
    "label": label,
    "file": file,
    "bundled": bundled,
    "values": values,
    "sampleTitle": sampleTitle,
  });

  /// The draft [text] holds, or null when it holds none that can be read.
  static Draft? decode(String? text) {
    if (text == null) return null;
    try {
      final data = jsonDecode(text) as Map<String, Object?>;
      return Draft(
        source: data["source"]! as String,
        saved: data["saved"]! as String,
        label: data["label"]! as String,
        file: data["file"] as String?,
        bundled: data["bundled"] as String?,
        values: {
          for (final MapEntry(:key, :value)
              in (data["values"]! as Map<String, Object?>).entries)
            key: (value! as num).toInt(),
        },
        sampleTitle: data["sampleTitle"]! as String,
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

bool get storedWrap {
  try {
    return web.window.localStorage.getItem(wrapKey) == "true";
  } on Object {
    return false;
  }
}

set storedWrap(bool value) {
  try {
    web.window.localStorage.setItem(wrapKey, "$value");
  } on Object {
    // A browser that keeps nothing forgets this too.
  }
}
