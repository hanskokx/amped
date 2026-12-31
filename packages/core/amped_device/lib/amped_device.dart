/// The platform channel the app and the phone's system share.
abstract final class DeviceChannel {
  /// The channel's name. On Android, the `AmpedDevicePlugin` in this package
  /// answers it on every engine; on iOS, the runner's own `AmpedDevicePlugin`
  /// answers it.
  static const String name = "amped/device";
}
