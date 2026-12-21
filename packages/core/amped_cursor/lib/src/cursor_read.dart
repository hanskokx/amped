/// Why a cursor file could not be read. No words: the caller words each one.
enum CursorProblem {
  /// The bytes are not this kind of file (wrong signature or type).
  notACursor,

  /// The file ends before its own structure does.
  truncated,

  /// The structure contradicts itself (bad sizes, offsets or indexes).
  malformed,

  /// A valid file that uses something not supported (a color depth, raw
  /// animation frames).
  unsupported,

  /// A dimension or the file's total size is beyond [CursorLimits].
  tooLarge,

  /// More images or frames than [CursorLimits] allows, or none at all.
  tooManyFrames,
}

/// The outcome of reading a cursor file: a value, or the reason there is none.
/// Reading never throws.
sealed class CursorRead<T> {
  const CursorRead();
}

/// A cursor file that was read.
class CursorReadSucceeded<T> extends CursorRead<T> {
  const CursorReadSucceeded(this.value);

  final T value;
}

/// A cursor file that could not be read.
class CursorReadFailed<T> extends CursorRead<T> {
  const CursorReadFailed(this.problem);

  final CursorProblem problem;

  @override
  String toString() => "CursorReadFailed($problem)";
}

/// Thrown inside the readers and caught at their edge; never escapes.
class CursorFailure implements Exception {
  const CursorFailure(this.problem);

  final CursorProblem problem;
}
