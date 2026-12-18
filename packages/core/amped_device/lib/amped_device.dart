/// The platform channel the app and the phone's system share.
///
/// On Android, the `AmpedDevicePlugin` in this package answers it on every
/// engine; on iOS, the runner's own `AmpedDevicePlugin` answers it.
const String ampedDeviceChannel = "amped/device";
