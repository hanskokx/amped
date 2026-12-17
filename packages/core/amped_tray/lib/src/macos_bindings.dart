import "dart:ffi";

import "package:ffi/ffi.dart";

typedef SelectedCallback = Void Function(Int64 id);

@Native<Pointer<Void> Function()>(symbol: "at_create")
external Pointer<Void> atCreate();

@Native<Void Function(Pointer<Void>, Pointer<Uint8>, Int64, Double, Int32)>(
  symbol: "at_set_icon",
)
external void atSetIcon(
  Pointer<Void> handle,
  Pointer<Uint8> png,
  int length,
  double height,
  int template,
);

@Native<Void Function(Pointer<Void>, Pointer<Utf8>)>(symbol: "at_set_tooltip")
external void atSetTooltip(Pointer<Void> handle, Pointer<Utf8> tooltip);

@Native<Void Function(Pointer<Void>, Int32)>(symbol: "at_set_visible")
external void atSetVisible(Pointer<Void> handle, int visible);

@Native<
  Int32 Function(
    Pointer<Void>,
    Pointer<Utf8>,
    Pointer<NativeFunction<SelectedCallback>>,
  )
>(symbol: "at_set_menu")
external int atSetMenu(
  Pointer<Void> handle,
  Pointer<Utf8> json,
  Pointer<NativeFunction<SelectedCallback>> callback,
);

@Native<Void Function(Pointer<Void>, Pointer<Utf8>)>(symbol: "at_update_menu")
external void atUpdateMenu(Pointer<Void> handle, Pointer<Utf8> json);

@Native<Void Function(Pointer<Void>)>(symbol: "at_dispose")
external void atDispose(Pointer<Void> handle);
