/// Marks a Bloc event that arrives many times a second, such as a value in the
/// middle of a drag: `LoggingBlocObserver` does not log it. What ends the burst
/// is an event without this mark.
abstract interface class ContinuousEvent {}
