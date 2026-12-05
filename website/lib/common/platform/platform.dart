import 'package:amped_website/common/platform/arch.dart';
import 'package:amped_website/common/platform/os.dart';

class PlatformInfo {
  const PlatformInfo({
    this.os = Os.unknown,
    this.arch = Arch.unknown,
    this.isResolved = false,
  });

  final Os os;
  final Arch arch;

  /// False until detection has finished (and always false during SSR).
  final bool isResolved;

  String get osName => switch (os) {
    Os.android || Os.chromeos => Os.android.platform,
    _ => os.platform,
  };

  String get archLabel => switch (os) {
    Os.ios || Os.macos => switch (arch) {
      Arch.ARM64 => '(Apple Silicon)',
      _ => '(Universal)',
    },
    Os.windows || Os.linux => switch (arch) {
      Arch.ARM64 => '(ARM)',
      _ => '',
    },
    _ => '',
  };

  @override
  bool operator ==(Object other) =>
      other is PlatformInfo && other.os == os && other.arch == arch && other.isResolved == isResolved;

  @override
  int get hashCode => Object.hash(os, arch, isResolved);
}
