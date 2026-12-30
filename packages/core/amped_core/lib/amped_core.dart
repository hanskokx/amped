/// What every Amped package builds on: the dependency injector, the Arcane
/// service types, and the [Result] and [AppError] types that APIs return.
library;

export "package:arcane_framework/arcane_framework.dart"
    show ArcaneApp, ArcaneService, FutureResult, Result;
export "package:get_it/get_it.dart" show GetIt;

export "src/app_error.dart";
export "src/app_navigator.dart";
export "src/host_platform.dart";
export "src/injector.dart";
export "src/logical_compare.dart";
