import "package:amped_core/amped_core.dart";
import "package:flutter_test/flutter_test.dart";

class _Thing {
  _Thing(this.name);

  final String name;
}

void main() {
  tearDown(() => Injector.instance.reset());

  test("registerOnce keeps the first instance", () {
    final first = _Thing("first");
    Injector.instance.registerOnce<_Thing>(first);
    Injector.instance.registerOnce<_Thing>(_Thing("second"));

    expect(Injector.instance<_Thing>(), same(first));
  });
}
