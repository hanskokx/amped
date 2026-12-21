import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";

/// How an MP3 is made: a constant bitrate, or a variable one that follows the
/// music for a quality.
@immutable
class Mp3Quality {
  const Mp3Quality({
    required this.vbr,
    required this.bitrate,
    required this.vbrQuality,
  });

  /// Whether the bitrate varies with the music.
  final bool vbr;

  /// The constant bitrate in kbps, when [vbr] is false.
  final int bitrate;

  /// LAME's variable-bitrate quality, 0 (best, largest) to 9, when [vbr] is
  /// true.
  final int vbrQuality;
}

/// How one rip is made: the settings of the user, as they stand when the rip is
/// asked for, or changed for just that rip.
@immutable
class RipOptions {
  const RipOptions({
    required this.vbr,
    required this.bitrate,
    required this.vbrQuality,
    required this.embedCover,
    required this.addToLibrary,
  });

  final bool vbr;
  final int bitrate;
  final int vbrQuality;
  final bool embedCover;
  final bool addToLibrary;

  Mp3Quality get quality =>
      Mp3Quality(vbr: vbr, bitrate: bitrate, vbrQuality: vbrQuality);

  RipOptions copyWith({
    bool? vbr,
    int? bitrate,
    int? vbrQuality,
    bool? embedCover,
    bool? addToLibrary,
  }) => RipOptions(
    vbr: vbr ?? this.vbr,
    bitrate: bitrate ?? this.bitrate,
    vbrQuality: vbrQuality ?? this.vbrQuality,
    embedCover: embedCover ?? this.embedCover,
    addToLibrary: addToLibrary ?? this.addToLibrary,
  );

  @override
  bool operator ==(Object other) =>
      other is RipOptions &&
      other.vbr == vbr &&
      other.bitrate == bitrate &&
      other.vbrQuality == vbrQuality &&
      other.embedCover == embedCover &&
      other.addToLibrary == addToLibrary;

  @override
  int get hashCode =>
      Object.hash(vbr, bitrate, vbrQuality, embedCover, addToLibrary);
}

/// What the user chose for ripping: the MP3 quality and whether the cover goes
/// into the files. Kept in the settings store, and tells its listeners when
/// one changes.
class RipSettings extends ChangeNotifier {
  RipSettings(this._store);

  final KeyValueStore _store;

  static const _vbrKey = "amped.rip_vbr";
  static const _bitrateKey = "amped.rip_bitrate";
  static const _vbrQualityKey = "amped.rip_vbr_quality";
  static const _coverKey = "amped.rip_embed_cover";
  static const _libraryKey = "amped.rip_add_to_library";

  /// The constant bitrates offered, in kbps.
  static const bitrates = [128, 160, 192, 256, 320];

  /// The variable-bitrate qualities offered, best first.
  static const vbrQualities = [0, 2, 4, 6];

  static const defaultBitrate = 192;
  static const defaultVbrQuality = 2;

  /// Whether the bitrate varies with the music (variable) rather than staying
  /// the same (constant). Variable by default: smaller files at the same
  /// quality.
  bool get vbr => _store.getBool(_vbrKey) ?? true;

  /// The constant bitrate, one of [bitrates].
  int get bitrate {
    final saved = _store.getInt(_bitrateKey);
    return bitrates.contains(saved) ? saved! : defaultBitrate;
  }

  /// The variable-bitrate quality, one of [vbrQualities].
  int get vbrQuality {
    final saved = _store.getInt(_vbrQualityKey);
    return vbrQualities.contains(saved) ? saved! : defaultVbrQuality;
  }

  /// Whether the cover is put in each file.
  bool get embedCover => _store.getBool(_coverKey) ?? true;

  /// Whether the ripped files are added to the Media Library when the rip is
  /// done. Off by default: the folder may not be one the user keeps music in.
  bool get addToLibrary => _store.getBool(_libraryKey) ?? false;

  Mp3Quality get quality =>
      Mp3Quality(vbr: vbr, bitrate: bitrate, vbrQuality: vbrQuality);

  /// The settings as the options of a rip.
  RipOptions get options => RipOptions(
    vbr: vbr,
    bitrate: bitrate,
    vbrQuality: vbrQuality,
    embedCover: embedCover,
    addToLibrary: addToLibrary,
  );

  Future<void> setVbr(bool value) => _set(() => _store.setBool(_vbrKey, value));

  Future<void> setBitrate(int value) =>
      _set(() => _store.setInt(_bitrateKey, value));

  Future<void> setVbrQuality(int value) =>
      _set(() => _store.setInt(_vbrQualityKey, value));

  Future<void> setEmbedCover(bool value) =>
      _set(() => _store.setBool(_coverKey, value));

  Future<void> setAddToLibrary(bool value) =>
      _set(() => _store.setBool(_libraryKey, value));

  Future<void> _set(Future<void> Function() write) async {
    await write();
    notifyListeners();
  }
}
