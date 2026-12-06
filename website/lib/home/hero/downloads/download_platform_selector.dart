import 'package:amped_website/common/components/platform_info_provider.dart';
import 'package:amped_website/common/platform/os.dart';
import 'package:jaspr/jaspr.dart';

class DownloadPlatformScope extends InheritedComponent {
  const DownloadPlatformScope({
    required this.os,
    required this.setOs,
    required super.child,
    super.key,
  });

  final Os os;
  final void Function(Os os) setOs;

  static DownloadPlatformScope _scopeOf(BuildContext context) {
    final scope = context.dependOnInheritedComponentOfExactType<DownloadPlatformScope>();
    assert(scope != null, 'No DownloadPlatformScope found in context');
    return scope!;
  }

  /// Reads the current Os and rebuilds when it changes.
  static Os of(BuildContext context) => _scopeOf(context).os;

  static Os? maybeOf(BuildContext context) =>
      context.dependOnInheritedComponentOfExactType<DownloadPlatformScope>()?.os;

  /// Sets the current Os. Does not subscribe the caller to changes,
  /// so it's safe to call from event handlers.
  static void set(BuildContext context, Os os) {
    final scope = context.dependOnInheritedComponentOfExactType<DownloadPlatformScope>();
    assert(scope != null, 'No DownloadPlatformScope found in context');
    scope!.setOs(os);
  }

  @override
  bool updateShouldNotify(DownloadPlatformScope oldComponent) => os != oldComponent.os;
}

@client
class DownloadPlatformProvider extends StatefulComponent {
  const DownloadPlatformProvider({
    required this.child,
    super.key,
  });

  final Component child;

  @override
  State createState() => _PlatformProviderState();
}

class _PlatformProviderState extends State<DownloadPlatformProvider> {
  Os os = Os.unknown;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) os = PlatformScope.maybeOf(context)?.os ?? Os.unknown;
  }

  void _setOs(Os newOs) {
    if (newOs == os) return;
    setState(() => os = newOs);
  }

  @override
  Component build(BuildContext context) {
    return DownloadPlatformScope(os: os, setOs: _setOs, child: component.child);
  }
}
