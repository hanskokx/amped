/// Codec for the introduction and companion-hello messages.
///
/// Covers `SenderIntroduction`, `ReceiverIntroduction`,
/// `CompanionHelloRequest` and `CompanionHelloResponse`, plus the shared
/// `DeviceInfo` table helper. `ReceiverIntroduction.capabilities` (slot 1) and
/// the companion-resource negotiation are not modeled.
library;

import "package:flat_buffers/flat_buffers.dart" as fb;

import "fcast_codec.dart";
import "fcast_schema.dart";

/// Writes a `DeviceInfo` table and returns its offset. All three fields are
/// optional strings.
int writeFcastDeviceInfo(fb.Builder b, FcastDeviceInfo info) {
  final displayName =
      info.displayName == null ? null : b.writeString(info.displayName!);
  final appName = info.appName == null ? null : b.writeString(info.appName!);
  final appVersion =
      info.appVersion == null ? null : b.writeString(info.appVersion!);
  b.startTable(3);
  if (displayName != null) {
    b.addOffset(0, displayName);
  }
  if (appName != null) {
    b.addOffset(1, appName);
  }
  if (appVersion != null) {
    b.addOffset(2, appVersion);
  }
  return b.endTable();
}

/// Reads a `DeviceInfo` table at [offset]. Every field is optional, so this
/// always returns a (possibly empty) value.
FcastDeviceInfo readFcastDeviceInfo(fb.BufferContext bc, int offset) =>
    FcastDeviceInfo(
      displayName: const fb.StringReader().vTableGetNullable(bc, offset, 4),
      appName: const fb.StringReader().vTableGetNullable(bc, offset, 6),
      appVersion: const fb.StringReader().vTableGetNullable(bc, offset, 8),
    );

/// Writes a `SenderIntroduction` message and returns its offset.
int writeFcastSenderIntroduction(
  fb.Builder b,
  FcastSenderIntroductionMessage message,
) {
  final info = writeFcastDeviceInfo(b, message.deviceInfo);
  b.startTable(1);
  b.addOffset(0, info);
  return b.endTable();
}

/// Reads a `SenderIntroduction` message at [offset], or null when the required
/// `device_info` table is missing.
FcastSenderIntroductionMessage? readFcastSenderIntroduction(
  fb.BufferContext bc,
  int offset,
) {
  final info = readFcastTableOffset(bc, offset, 4);
  return info == null
      ? null
      : FcastSenderIntroductionMessage(readFcastDeviceInfo(bc, info));
}

/// Writes a `ReceiverIntroduction` message and returns its offset. The
/// optional `capabilities` table (slot 1) is not modeled.
int writeFcastReceiverIntroduction(
  fb.Builder b,
  FcastReceiverIntroductionMessage message,
) {
  final info = writeFcastDeviceInfo(b, message.deviceInfo);
  b.startTable(2);
  b.addOffset(0, info);
  return b.endTable();
}

/// Reads a `ReceiverIntroduction` message at [offset], or null when the
/// required `device_info` table is missing.
FcastReceiverIntroductionMessage? readFcastReceiverIntroduction(
  fb.BufferContext bc,
  int offset,
) {
  final info = readFcastTableOffset(bc, offset, 4);
  return info == null
      ? null
      : FcastReceiverIntroductionMessage(readFcastDeviceInfo(bc, info));
}

/// Writes an empty `CompanionHelloRequest` table and returns its offset.
int writeFcastCompanionHelloRequest(fb.Builder b) {
  b.startTable(0);
  return b.endTable();
}

/// Reads a `CompanionHelloRequest` message at [offset]. The table is empty, so
/// this always returns a message.
FcastCompanionHelloRequestMessage readFcastCompanionHelloRequest(
  fb.BufferContext bc,
  int offset,
) => const FcastCompanionHelloRequestMessage();

/// Writes a `CompanionHelloResponse` message and returns its offset.
int writeFcastCompanionHelloResponse(
  fb.Builder b,
  FcastCompanionHelloResponseMessage message,
) {
  b.startTable(1);
  b.addUint16(0, message.providerId);
  return b.endTable();
}

/// Reads a `CompanionHelloResponse` message at [offset]. `provider_id` is
/// optional, so this always returns a message.
FcastCompanionHelloResponseMessage readFcastCompanionHelloResponse(
  fb.BufferContext bc,
  int offset,
) => FcastCompanionHelloResponseMessage(
  providerId: const fb.Uint16Reader().vTableGetNullable(bc, offset, 4),
);
