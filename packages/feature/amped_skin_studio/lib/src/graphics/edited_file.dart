import "dart:typed_data";

/// A file the studio edits as something other than text.
// A marker with the one thing the studio needs of each editor's document.
// ignore: one_member_abstracts
abstract interface class EditedFile {
  /// The bytes to write.
  Uint8List encode();
}
