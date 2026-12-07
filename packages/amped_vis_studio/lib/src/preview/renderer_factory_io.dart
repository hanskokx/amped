import "renderer.dart";
import "renderer_isolate.dart";

/// A renderer that draws in an isolate of its own, so that a heavy preset
/// can't hold up the editor.
PreviewRenderer? createRenderer() => IsolatePreviewRenderer();
