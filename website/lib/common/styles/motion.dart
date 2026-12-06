/// Animation settings Jaspr's typed [Animation] can't write.
abstract class Motion {
  /// Jaspr writes an endless count as "infinity", which CSS doesn't accept.
  static const Map<String, String> infinite = {'animation-iteration-count': 'infinite'};
}
