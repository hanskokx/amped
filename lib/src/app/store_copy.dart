import "dart:ffi";
import "dart:io";

import "package:ffi/ffi.dart";

/// Whether this computer's copy of the app is from the Mac App Store or the
/// Microsoft Store. Such a copy is paid for and updated by its store.
bool isStoreCopy({
  String? system,
  String? executable,
  int? Function()? packageOrigin,
}) => switch (system ?? Platform.operatingSystem) {
  // The App Store, TestFlight too, puts its receipt in the app.
  "macos" => File(
    "${File(executable ?? Platform.resolvedExecutable).parent.parent.path}"
    "/_MASReceipt/receipt",
  ).existsSync(),
  "windows" => (packageOrigin ?? _windowsPackageOrigin)() == _originStore,
  _ => false,
};

/// `PackageOrigin_Store` of the Windows SDK's appmodel.h.
const int _originStore = 3;

/// `APPMODEL_ERROR_NO_PACKAGE` of the Windows SDK.
const int _noPackage = 15700;

typedef _GetName = Int32 Function(Pointer<Uint32>, Pointer<Utf16>);
typedef _Name = int Function(Pointer<Uint32>, Pointer<Utf16>);
typedef _GetOrigin = Int32 Function(Pointer<Utf16>, Pointer<Int32>);
typedef _Origin = int Function(Pointer<Utf16>, Pointer<Int32>);

/// Where the running MSIX package came from; null when the app is not one.
/// A package whose origin can't be read counts as the store's.
int? _windowsPackageOrigin() {
  try {
    final name = DynamicLibrary.open("kernel32.dll")
        .lookupFunction<_GetName, _Name>("GetCurrentPackageFullName");
    return using((arena) {
      final length = arena<Uint32>();
      // With no room for the name it only says how long the name is.
      if (name(length, nullptr) == _noPackage) return null;
      final fullName = arena<Uint16>(length.value).cast<Utf16>();
      if (name(length, fullName) != 0) return _originStore;
      final origin = arena<Int32>();
      final read = DynamicLibrary.open("kernelbase.dll")
          .lookupFunction<_GetOrigin, _Origin>("GetStagedPackageOrigin");
      return read(fullName, origin) == 0 ? origin.value : _originStore;
    });
  } on ArgumentError {
    // Windows without these functions has no store packages.
    return null;
  }
}
