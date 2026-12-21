import "package:dart_mappable/dart_mappable.dart";

part "rip_step.mapper.dart";

/// What is being done to a track.
@MappableEnum()
enum RipStep {
  /// Read from the disc and encoded as it comes in.
  ripping,

  /// The finished file is getting its tags and cover.
  tagging,
}
