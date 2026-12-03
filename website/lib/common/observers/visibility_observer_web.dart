import 'dart:js_interop';

import 'package:web/web.dart' as web;

void Function() observeVisible(Object node, void Function() onVisible) {
  final observer = web.IntersectionObserver(
    (JSArray<web.IntersectionObserverEntry> entries, web.IntersectionObserver observer) {
      if (entries.toDart.any((e) => e.isIntersecting)) {
        observer.disconnect();
        onVisible();
      }
    }.toJS,
    web.IntersectionObserverInit(threshold: 0.1.toJS),
  );

  observer.observe(node as web.Element);
  return () => observer.disconnect();
}
