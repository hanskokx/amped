import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("pasted addresses are taken apart", () {
    expect(parseShareAddress(r" \\nas\Music\Jazz ").path, ["Music", "Jazz"]);
    expect(parseShareAddress("smb://nas/Music").host, "nas");
    final dav = parseShareAddress("https://nas:8443/dav/files/");
    expect((dav.host, dav.port, dav.secure), ("nas", 8443, true));
    expect(dav.path, ["dav", "files"]);
    expect(parseShareAddress("nas.local").secure, isNull);
    expect(parseShareAddress("   ").host, "");
  });

  test("a scheme says whether the address is encrypted", () {
    expect(parseShareAddress("HTTP://nas").secure, isFalse);
    expect(parseShareAddress("davs://nas").secure, isTrue);
    expect(parseShareAddress("smb://nas").secure, isNull);
  });

  test("a login in a pasted address is not part of the host", () {
    final address = parseShareAddress("smb://me:p%40ss@nas:445/Music");
    expect((address.host, address.port), ("nas", 445));
    expect(address.path, ["Music"]);
  });

  test("escapes are decoded in URLs and kept in typed paths", () {
    expect(parseShareAddress("https://nas/My%20Files/100%").path, [
      "My Files",
      "100%",
    ]);
    expect(parseShareAddress(r"\\nas\50%20off").path, ["50%20off"]);
  });

  test("IPv6 hosts are taken without their brackets", () {
    final bracketed = parseShareAddress("https://[fe80::1]:8443/dav");
    expect((bracketed.host, bracketed.port), ("fe80::1", 8443));
    final bare = parseShareAddress("fe80::1");
    expect((bare.host, bare.port), ("fe80::1", null));
    expect(
      shareUrl(scheme: RemoteScheme.smb, host: "fe80::1"),
      "smb://[fe80::1]",
    );
  });

  test("an IPv6 zone is kept, plain or escaped", () {
    for (final typed in ["fe80::1%en0", "[fe80::1%25en0]:445"]) {
      final host = parseShareAddress(typed).host;
      expect(host, startsWith("fe80::1%"), reason: typed);
      expect(
        shareUrl(scheme: RemoteScheme.smb, host: host),
        "smb://[fe80::1%25en0]",
      );
    }
  });

  test("escapes that are not UTF-8 are kept as typed", () {
    expect(parseShareAddress("https://nas/M%F6tley/%FF").path, [
      "M%F6tley",
      "%FF",
    ]);
  });

  test("an address that names no host has an empty one", () {
    for (final typed in [
      "nas:abc",
      "nas:44a",
      "a:b",
      "nas:99999",
      "nas#1",
      "nas?x",
      "[nas]",
      "[fe80::1",
      "a::b::c",
      "https://nas:abc/dav",
      "fe80::1%%%",
      "fe80::1%a#b",
      "fe80::1%?x",
      "[fe80::1%#]:4",
      "fe80::1%",
      "fe80::1%a b",
    ]) {
      expect(parseShareAddress(typed).host, "", reason: typed);
    }
  });

  test("built URLs round-trip names and logins with reserved signs", () {
    final url = shareUrl(
      scheme: RemoteScheme.smb,
      host: "nas",
      path: ["My Music", "#1 ?%"],
      smb1Only: true,
    );
    final location = RemoteLocation.tryParse(
      url,
    )!.withLogin("DOM;añ@n", "p:@/#?%");
    expect(location.segments, ["My Music", "#1 ?%"]);
    expect(
      (location.domain, location.userName, location.password),
      (
        "DOM",
        "añ@n",
        "p:@/#?%",
      ),
    );
    expect(location.smb1Only, isTrue);
  });

  test("SMB 1 only carries to the files and neighbours of a share", () {
    final folder = RemoteLocation.tryParse("smb://nas/Music?smb=1")!;
    expect(
      RemoteLocation.tryParse(folder.child("a.mp3"))!.smb1Only,
      isTrue,
    );
    expect(
      RemoteLocation.tryParse(folder.sibling("b.mp3"))!.smb1Only,
      isTrue,
    );
    final automatic = RemoteLocation.tryParse("smb://nas/Music/list.m3u")!;
    expect(automatic.smb1Only, isFalse);
    expect(automatic.sibling("b.mp3"), "smb://nas/Music/b.mp3");
  });

  test("webdav is webdavs unless HTTPS is off", () {
    expect(shareUrl(scheme: RemoteScheme.webdav, host: "nas"), "webdavs://nas");
    expect(
      shareUrl(scheme: RemoteScheme.webdav, host: "nas", secure: false),
      "webdav://nas",
    );
  });
}
