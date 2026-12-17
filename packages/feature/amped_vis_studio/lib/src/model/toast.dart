import "../theme/icons.dart";

/// What a toast is about, which gives it its icon and its color.
enum ToastKind {
  success(StudioIcon.success, 5),
  info(StudioIcon.info, 5),
  warning(StudioIcon.warning, 8),
  error(StudioIcon.error, 8);

  const ToastKind(this.icon, this.seconds);

  final StudioIcon icon;

  /// How long the toast stays.
  final int seconds;
}

/// Something the studio has to say about what just happened.
class StudioToast {
  StudioToast(this.kind, this.title, this.message);

  final ToastKind kind;
  final String title;
  final String message;
}

/// One of the buttons of a question.
class StudioChoice {
  const StudioChoice(this.value, this.label, {this.focused = false});

  /// What the question answers when it is chosen.
  final String value;
  final String label;

  /// Whether the button has the focus to begin with.
  final bool focused;
}

/// A question the studio asks in a box over the page.
class StudioQuestion {
  const StudioQuestion({
    required this.title,
    required this.body,
    required this.choices,
  });

  final String title;

  /// The words of the question; `{name}` marks nothing, it is plain text.
  final String body;
  final List<StudioChoice> choices;
}
