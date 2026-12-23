import "dart:async";

import "remote_credentials.dart";

/// Puts the questions for logins to the user in the app's one sign-in dialog,
/// one after the other.
///
/// A question waits for the open one to be answered, unless that one is not
/// wanted any more: then it takes its place.
class RemoteLoginQueue {
  RemoteLoginQueue({required this._show, required this._close});

  /// Opens the dialog for a request; false when there is nobody to ask.
  final bool Function(RemoteLoginRequest request) _show;

  /// Takes the open dialog down.
  final void Function() _close;

  final List<_Question> _waiting = [];
  _Question? _open;

  /// Asks for the login of [request]; a [RemoteLoginPrompt]. A dialog that
  /// fails to open is the question's error, and the next is asked.
  Future<RemoteLogin?> ask(RemoteLoginRequest request) {
    final question = _Question(request);
    _waiting.add(question);
    _next();
    return question.answer.future;
  }

  void _next() {
    if (_waiting.isEmpty) return;
    if (_open case final open?) {
      if (open.request.isWanted) return;
      _open = null;
      open.answer.completeError(const RemoteLoginNotAsked());
      _close();
    }
    while (_open == null && _waiting.isNotEmpty) {
      final question = _waiting.removeAt(0);
      final bool shown;
      try {
        shown = question.request.isWanted && _show(question.request);
      } on Object catch (error, stack) {
        question.answer.completeError(error, stack);
        continue;
      }
      if (shown) {
        _open = question;
      } else {
        question.answer.completeError(const RemoteLoginNotAsked());
      }
    }
  }

  /// The open dialog was answered with [login], or cancelled (null).
  void answer(RemoteLogin? login) {
    final open = _open;
    if (open == null) return;
    _open = null;
    open.answer.complete(login);
    _close();
    // Not at once: the window may be in the middle of closing.
    scheduleMicrotask(_next);
  }
}

class _Question {
  _Question(this.request);

  final RemoteLoginRequest request;
  final Completer<RemoteLogin?> answer = Completer();
}
