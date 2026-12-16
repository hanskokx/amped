import "package:amped_core/amped_core.dart";
import "package:flutter_test/flutter_test.dart";

class _Navigator implements AppNavigator {
  final opened = <AppDestination>{};

  @override
  void open(AppDestination destination) => opened.add(destination);

  @override
  void close(AppDestination destination) => opened.remove(destination);

  @override
  bool isOpen(AppDestination destination) => opened.contains(destination);
}

void main() {
  test("a navigator opens and closes each destination", () {
    final navigator = _Navigator();
    for (final destination in AppDestination.values) {
      expect(navigator.isOpen(destination), isFalse);
      navigator.open(destination);
      expect(navigator.isOpen(destination), isTrue);
      navigator.close(destination);
      expect(navigator.isOpen(destination), isFalse);
    }
    expect(AppDestination.values, hasLength(4));
  });
}
