/// MAKI, the scripting language of Wasabi modern skins, without anything that
/// needs the file system: the class tables, and a compiler that reads its
/// source from a [MakiSourceProvider]. This is the library for the web.
/// `package:amped_maki/amped_maki.dart` adds the file-based `compileMaki` and
/// [MakiFileSources].
library;

export "src/compiler.dart"
    show
        MakiCompilation,
        MakiCompileError,
        MakiDiagnostic,
        MakiSeverity,
        analyzeMaki,
        compileMakiSources;
export "src/debug_info.dart";
export "src/formatter.dart" show formatMaki;
export "src/language_service.dart";
export "src/maki_class_info.dart";
export "src/maki_classes.g.dart";
export "src/runtime_members.g.dart";
export "src/source_provider.dart";
export "src/tokenizer.dart";
