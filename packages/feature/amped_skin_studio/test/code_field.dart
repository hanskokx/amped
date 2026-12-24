import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_studio_ui/amped_studio_ui.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

/// The text fields of the code editors on screen.
Finder get codeField => find.byWidgetPredicate(
  (w) => w is EditableText && w.controller is CodeController,
);

/// A field of the find bar, by its name.
Finder barField(String label) => find.byWidgetPredicate(
  (w) => w is AmpedTextField && w.semanticLabel == label,
);

/// A button of the find bar, by its name.
Finder barButton(String label) => find.byWidgetPredicate(
  (w) => w is StudioButton && w.label == label,
);
