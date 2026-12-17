import "dart:ui";

import "package:amped_notifications/amped_notifications.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  const area = Rect.fromLTWH(0, 0, 1000, 800);
  const size = Size(200, 100);

  test("places the notification in each corner and column", () {
    expect(
      NotificationPosition.topLeft.originIn(area, size),
      const Offset(16, 16),
    );
    expect(
      NotificationPosition.topCenter.originIn(area, size),
      const Offset(400, 16),
    );
    expect(
      NotificationPosition.bottomRight.originIn(area, size),
      const Offset(784, 684),
    );
    expect(
      NotificationPosition.bottomLeft.originIn(area, size),
      const Offset(16, 684),
    );
  });

  test("falls back to bottom right for unknown names", () {
    expect(
      NotificationPosition.fromName(null),
      NotificationPosition.bottomRight,
    );
    expect(
      NotificationPosition.fromName("topCenter"),
      NotificationPosition.topCenter,
    );
  });
}
