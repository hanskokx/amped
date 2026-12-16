# MAKI headers

The `.mi` files in `lib/` declare the MAKI script API: classes and their IDs,
function and event signatures, and constants. `makic` compiles scripts against
them. Existing scripts and compiled skins depend on these names, IDs and types.

They are Amped's own files. Their declarations were extracted by a script from
the headers skins are normally compiled with. Comments, parameter names,
function bodies and the original ordering were not carried over. Parameters are
named `p1`, `p2` and so on.

The script libraries that usually come with such headers (`lib/exd.mi` and
`lib/com/*.m`) are not included. A script that includes one needs its own copy,
given with `-I` or `MAKI_INCLUDE`.

`lib/ClassicProFile.mi` declares the ClassicPro plugin's file object (see its
comment).

The headers are embedded into `lib/src/wasabi_headers.g.dart` so the compiler
needs no files at run time. After changing anything here, regenerate it:

    dart run tool/embed_headers.dart

and refresh the compiler's built-in class table the same way:

    dart run tool/gen_maki_classes.dart headers/lib
