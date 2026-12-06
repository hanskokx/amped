/// The studio's toasts: what it has to say about what just happened.
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';

import 'package:universal_web/web.dart' as web;

import '../classes.dart';
import '../components/studio_icon.dart';
import 'dom.dart';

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

/// A stack of toasts in a corner of the window. The oldest is on top, and
/// each leaves only once the ones above it have gone. A toast slides away on
/// a swipe, or when its ring, which runs down while it waits, is pressed.
class Toasts {
  Toasts(this._host);

  final web.HTMLElement _host;

  /// Toasts whose time is up but which wait for the ones above them.
  final Set<web.Element> _due = {};

  /// How far a swipe must go, in pixels, to take the toast with it.
  static const double _swipeAway = 80;

  List<web.HTMLElement> get _toasts {
    final all = _host.querySelectorAll('.${StudioClasses.toast}');
    return [for (var i = 0; i < all.length; i++) all.item(i)! as web.HTMLElement];
  }

  void show(ToastKind kind, String title, String message) {
    final before = {for (final toast in _toasts) toast: toast.getBoundingClientRect().top};

    final toast = element('div', classes: StudioClasses.toast);
    final card = element('div', classes: StudioClasses.toastCard)..setAttribute('data-kind', kind.name);
    final icon = element('span', classes: StudioClasses.toastIcon)..innerHTML = kind.icon.svg().toJS;
    final text = element('div', classes: StudioClasses.toastText)
      ..innerHTML = '<strong>${escapeHtml(title)}</strong><span>${escapeHtml(message)}</span>'.toJS;
    final close = element('button', classes: StudioClasses.toastClose)
      ..setAttribute('type', 'button')
      ..setAttribute('aria-label', 'Dismiss')
      ..innerHTML =
          ('<svg viewBox="0 0 24 24" data-when="ring" aria-hidden="true">'
                  '<circle class="${StudioClasses.toastTrack}" cx="12" cy="12" r="10"/>'
                  '<circle class="${StudioClasses.toastRing}" cx="12" cy="12" r="10" pathLength="100"/>'
                  '</svg>${StudioIcon.close.svg(when: 'x')}')
              .toJS;
    toast.style.setProperty('--studio-toast-life', '${kind.seconds}s');
    card.append(icon);
    card.append(text);
    card.append(close);
    toast.append(card);
    _host.append(toast);

    _slideUp(before);
    _wire(toast, card, close);
  }

  /// Makes the older toasts, which the new one pushes up, glide instead of
  /// jump.
  void _slideUp(Map<web.HTMLElement, double> before) {
    for (final MapEntry(key: toast, value: was) in before.entries) {
      if (toast.classList.contains(StudioClasses.toastLeaving)) continue;
      final moved = was - toast.getBoundingClientRect().top;
      if (moved == 0) continue;
      final card = toast.firstElementChild;
      if (card == null) continue;
      (card as JSObject).callMethod<JSAny?>(
        'animate'.toJS,
        [
          {'transform': 'translateY(${moved}px)'},
          {'transform': 'none'},
        ].jsify(),
        {'duration': 260, 'easing': 'cubic-bezier(.2,.8,.2,1)'}.jsify(),
      );
    }
  }

  void _wire(web.HTMLElement toast, web.HTMLElement card, web.HTMLElement close) {
    listen(card, 'animationend', (event) {
      if ((event as web.AnimationEvent).animationName == 'studio-toast-ring') _expire(toast);
    });
    listen(close, 'click', (_) => _dismiss(toast));

    var dragging = false;
    var startX = 0.0;
    var offset = 0.0;
    double x(web.Event event) => ((event as JSObject).getProperty('clientX'.toJS) as JSNumber).toDartDouble;

    listen(card, 'pointerdown', (event) {
      if ((event.target as web.Element?)?.closest('.${StudioClasses.toastClose}') != null) return;
      dragging = true;
      startX = x(event);
      offset = 0;
      card.style.transition = 'none';
      toast.classList.add(StudioClasses.toastHeld);
      card.setPointerCapture((event as web.PointerEvent).pointerId);
    });
    listen(card, 'pointermove', (event) {
      if (!dragging) return;
      offset = x(event) - startX;
      card.style.transform = 'translateX(${offset}px)';
      card.style.opacity = '${max(0.2, 1 - offset.abs() / 320)}';
    });
    void release(web.Event event) {
      if (!dragging) return;
      dragging = false;
      toast.classList.remove(StudioClasses.toastHeld);
      if (offset.abs() >= _swipeAway) {
        _swipeOff(toast, card, offset > 0 ? 1 : -1);
      } else {
        card.style.transition = 'transform 0.2s ease, opacity 0.2s ease';
        card.style.transform = 'none';
        card.style.opacity = '1';
      }
    }

    listen(card, 'pointerup', release);
    listen(card, 'pointercancel', release);
  }

  /// A toast whose time is up goes, unless there are older ones, which go
  /// first.
  void _expire(web.HTMLElement toast) {
    if (_toasts.first == toast) {
      _dismiss(toast);
    } else {
      _due.add(toast);
    }
  }

  /// Slides the toast off to the right.
  void _dismiss(web.HTMLElement toast) {
    if (toast.classList.contains(StudioClasses.toastLeaving) || toast.classList.contains(StudioClasses.toastSwiped)) {
      return;
    }
    toast.classList.add(StudioClasses.toastLeaving);
    // With no motion to wait for, or if the browser never says it is done.
    Timer(const Duration(milliseconds: 500), () => _remove(toast));
    listen(toast, 'animationend', (event) {
      if ((event as web.AnimationEvent).animationName == 'studio-toast-out') _remove(toast);
    });
  }

  /// Carries the toast off in the direction it was swiped.
  void _swipeOff(web.HTMLElement toast, web.HTMLElement card, int direction) {
    toast.classList.add(StudioClasses.toastSwiped);
    final far = (card.offsetWidth + 80) * direction;
    card.style.transition = 'transform 0.22s ease-in, opacity 0.22s ease-in';
    card.style.transform = 'translateX(${far}px)';
    card.style.opacity = '0';
    Timer(const Duration(milliseconds: 240), () => _remove(toast));
  }

  void _remove(web.HTMLElement toast) {
    if (!toast.isConnected) return;
    _due.remove(toast);
    toast.remove();
    // The next one in line may go now, if its time is up.
    final next = _toasts.firstOrNull;
    if (next != null && _due.contains(next)) _dismiss(next);
  }
}
