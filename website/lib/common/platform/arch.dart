import 'package:jaspr/jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart';

enum Arch {
  x86_64,
  // ignore: constant_identifier_names
  ARM64,
  unknown;

  /// Returns the host CPU architecture (e.g. `'arm'`, `'x86'`) when supported
  /// by User-Agent Client Hints, or `null` otherwise.
  static Future<Arch> get current async {
    if (!kIsWeb) return Arch.unknown;

    final _NavigatorUAData? uaData = (window.navigator as _NavigatorUA).userAgentData;
    if (uaData == null) return Arch.unknown;

    final JSArray<JSString> hints = ['architecture'.toJS].toJS;
    final _HighEntropyValues values = await uaData.getHighEntropyValues(hints).toDart;
    final String? arch = values.architecture;

    switch (arch) {
      case 'x86':
      case 'x86_64':
        return Arch.x86_64;
      case 'aarch64':
      case 'arm':
      case 'arm64':
        return Arch.ARM64;
      default:
        return Arch.unknown;
    }
  }

  @encoder
  String toJson() => name;

  @decoder
  static Arch fromJson(String value) => Arch.values.byName(value);
}

extension type _NavigatorUA(Navigator _) implements Navigator {
  external _NavigatorUAData? get userAgentData;
}

extension type _NavigatorUAData(JSObject _) implements JSObject {
  external JSPromise<_HighEntropyValues> getHighEntropyValues(
    JSArray<JSString> hints,
  );
}

extension type _HighEntropyValues(JSObject _) implements JSObject {
  external String? get architecture;
}
