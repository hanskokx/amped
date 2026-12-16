import "dart:io";

import "package:amped_skins/src/api/archive_skin_library.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("pages by number, from 1", () {
    expect(ArchiveSkinLibrary.pageNumber(0), 1);
    expect(ArchiveSkinLibrary.pageNumber(24), 2);
    expect(ArchiveSkinLibrary.pageNumber(48), 3);
  });

  test("parses a recorded reply and caps the total", () {
    final body = File("test/fixtures/archive_page.json").readAsStringSync();
    final page = ArchiveSkinLibrary.parsePage(body, 24);
    expect(page.skins, hasLength(2));
    expect(page.total, ArchiveSkinLibrary.deepPagingLimit);
    expect(page.next, 26);
  });

  test("an error reply throws instead of looking like an empty page", () {
    expect(
      () => ArchiveSkinLibrary.parsePage('{"error":"[DEEP_PAGING] limit"}', 0),
      throwsA(isA<ArchiveLibraryException>()),
    );
  });
}
