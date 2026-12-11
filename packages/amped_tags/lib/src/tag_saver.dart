import "tag_model.dart";

/// Saves the changed fields of a file.
typedef TagSaver =
    Future<void> Function(
      String path,
      Map<TagField, String> changes,
    );
