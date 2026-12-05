import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart';

void Function() observeVisible(Object node, void Function() onVisible) {
  final observer = IntersectionObserver(
    (JSArray<IntersectionObserverEntry> entries, IntersectionObserver observer) {
      if (entries.toDart.any((e) => e.isIntersecting)) {
        observer.disconnect();
        onVisible();
      }
    }.toJS,
    IntersectionObserverInit(threshold: 0.1.toJS),
  );

  observer.observe(node as Element);
  return () => observer.disconnect();
}
