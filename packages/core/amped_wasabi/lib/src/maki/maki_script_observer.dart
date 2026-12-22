import "maki_runtime.dart";
import "maki_vm.dart";

/// Watches the scripts of the skins that are put on, so that a debugger can
/// attach to them. Set it as [WasabiScriptRuntime.observer].
abstract interface class WasabiScriptObserver {
  /// [runtime] is about to load its scripts; none has run.
  void runtimeStarted(WasabiScriptRuntime runtime);

  /// [script] was read from the file [path]; none of it has run yet.
  void scriptLoaded(
    WasabiScriptRuntime runtime,
    MakiScript script,
    String path,
  );

  /// [runtime] is gone with its scripts.
  void runtimeDisposed(WasabiScriptRuntime runtime);
}
