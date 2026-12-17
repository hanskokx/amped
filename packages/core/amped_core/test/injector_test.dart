import "package:amped_core/amped_core.dart";
import "package:flutter_test/flutter_test.dart";

class _Thing {
  _Thing(this.name);

  final String name;
}

void main() {
  tearDown(() => injector.reset());

  test("registerLazyOnce builds the object once and keeps the first", () {
    var built = 0;
    injector.registerLazyOnce<_Thing>(() => _Thing("first${++built}"));
    injector.registerLazyOnce<_Thing>(() => _Thing("second${++built}"));

    expect(injector<_Thing>().name, "first1");
    expect(injector<_Thing>(), same(injector<_Thing>()));
    expect(built, 1);
  });

  test("registerOnce keeps the first instance", () {
    final first = _Thing("first");
    injector.registerOnce<_Thing>(first);
    injector.registerOnce<_Thing>(_Thing("second"));

    expect(injector<_Thing>(), same(first));
  });
}
