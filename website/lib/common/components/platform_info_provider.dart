import 'package:amped_website/common/platform/arch.dart';
import 'package:amped_website/common/platform/os.dart';
import 'package:amped_website/common/platform/platform.dart';
import 'package:amped_website/home/hero/downloads/download_platform_selector.dart';
import 'package:jaspr/jaspr.dart';

class PlatformScope extends InheritedComponent {
  const PlatformScope({
    required this.info,
    required super.child,
    super.key,
  });

  final PlatformInfo info;

  static PlatformInfo of(BuildContext context) {
    final scope = context.dependOnInheritedComponentOfExactType<PlatformScope>();
    assert(scope != null, 'No PlatformScope found in context');
    return scope!.info;
  }

  static PlatformInfo? maybeOf(BuildContext context) =>
      context.dependOnInheritedComponentOfExactType<PlatformScope>()?.info;

  @override
  bool updateShouldNotify(PlatformScope oldComponent) => info != oldComponent.info;
}

@client
class PlatformProvider extends StatefulComponent {
  const PlatformProvider({required this.child, super.key});

  final Component child;

  @override
  State createState() => _PlatformProviderState();
}

class _PlatformProviderState extends State<PlatformProvider> {
  PlatformInfo info = const PlatformInfo();

  @override
  void initState() {
    super.initState();
    _initial();
  }

  Future<void> _initial() async {
    await _detect();

    DownloadPlatformScope.set(context, info.os);
  }

  Future<void> _detect() async {
    if (!kIsWeb) return;

    try {
      final (os, arch) = await (Os.current, Arch.current).wait;
      if (!mounted) return;

      setState(() => info = PlatformInfo(os: os, arch: arch, isResolved: true));
    } catch (_) {
      if (!mounted) return;

      // resolved, but unknown
      setState(() => info = const PlatformInfo(isResolved: true));
    }
  }

  @override
  Component build(BuildContext context) {
    return PlatformScope(info: info, child: component.child);
  }
}
