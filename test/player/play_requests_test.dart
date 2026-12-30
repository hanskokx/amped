import "package:amped/src/player/play_requests.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late PlayRequests requests;

  setUp(() => requests = PlayRequests());

  test("nothing loads at first", () {
    expect(requests.isLoading, isFalse);
    expect(requests.isCurrent(requests.current), isTrue);
  });

  test("a request is current, and loads until it says it has", () {
    final int request = requests.begin();
    expect(request, requests.current);
    expect(requests.isCurrent(request), isTrue);
    expect(requests.isLoading, isTrue);

    requests.loaded(request);

    expect(requests.isCurrent(request), isTrue);
    expect(requests.isLoading, isFalse);
  });

  test("a new request takes the place of the one before", () {
    final int first = requests.begin();
    final int second = requests.begin();
    expect(requests.isCurrent(first), isFalse);
    expect(requests.isCurrent(second), isTrue);

    // The one before is done late: the new one still loads.
    requests.loaded(first);

    expect(requests.isLoading, isTrue);
  });

  test("a stop leaves no request current, and nothing loading", () {
    final int request = requests.begin();
    requests.supersede();
    expect(requests.isCurrent(request), isFalse);
    expect(requests.isLoading, isFalse);
  });
}
