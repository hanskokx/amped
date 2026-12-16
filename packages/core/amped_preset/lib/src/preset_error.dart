/// Why a preset didn't load, and where.
class PresetError implements Exception {
  const PresetError(this.line, this.column, this.message);

  /// From 1.
  final int line;
  final int column;

  /// A plain sentence, in English.
  final String message;

  @override
  String toString() => "Line $line, column $column: $message";
}
