import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";

/// The kind of file a rip makes.
enum RipFormat {
  /// Lossy and small; the quality is chosen.
  mp3("mp3"),

  /// Lossless and compressed: the disc's audio exactly, in about half the size.
  flac("flac"),

  /// Lossless and uncompressed: the disc's audio as it is.
  wav("wav");

  const RipFormat(this.extension);

  /// What the file names end in.
  final String extension;

  /// Whether the quality settings (bitrate) apply.
  bool get lossy => this == mp3;
}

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

  /// The quality as a file name carries it: "V2", or "192 kbps".
  String get label => vbr ? "V$vbrQuality" : "$bitrate kbps";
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
    this.format = RipFormat.mp3,
    this.template = RipSettings.defaultTemplate,
  });

  final RipFormat format;
  final bool vbr;
  final int bitrate;
  final int vbrQuality;
  final bool embedCover;
  final bool addToLibrary;

  /// How the folders and files are named; see [renderRipTemplate].
  final String template;

  Mp3Quality get quality =>
      Mp3Quality(vbr: vbr, bitrate: bitrate, vbrQuality: vbrQuality);

  RipOptions copyWith({
    RipFormat? format,
    bool? vbr,
    int? bitrate,
    int? vbrQuality,
    bool? embedCover,
    bool? addToLibrary,
    String? template,
  }) => RipOptions(
    format: format ?? this.format,
    vbr: vbr ?? this.vbr,
    bitrate: bitrate ?? this.bitrate,
    vbrQuality: vbrQuality ?? this.vbrQuality,
    embedCover: embedCover ?? this.embedCover,
    addToLibrary: addToLibrary ?? this.addToLibrary,
    template: template ?? this.template,
  );

  @override
  bool operator ==(Object other) =>
      other is RipOptions &&
      other.format == format &&
      other.vbr == vbr &&
      other.bitrate == bitrate &&
      other.vbrQuality == vbrQuality &&
      other.embedCover == embedCover &&
      other.addToLibrary == addToLibrary &&
      other.template == template;

  @override
  int get hashCode => Object.hash(
    format,
    vbr,
    bitrate,
    vbrQuality,
    embedCover,
    addToLibrary,
    template,
  );
}

/// What the user chose for ripping: the MP3 quality and whether the cover goes
/// into the files. Kept in the settings store, and tells its listeners when
/// one changes.
class RipSettings extends ChangeNotifier {
  RipSettings(this._store);

  final KeyValueStore _store;

  static const _formatKey = "amped.rip_format";
  static const _vbrKey = "amped.rip_vbr";
  static const _bitrateKey = "amped.rip_bitrate";
  static const _vbrQualityKey = "amped.rip_vbr_quality";
  static const _coverKey = "amped.rip_embed_cover";
  static const _libraryKey = "amped.rip_add_to_library";
  static const _folderKey = "amped.rip_folder";
  static const _templateKey = "amped.rip_template";

  /// The constant bitrates offered, in kbps.
  static const bitrates = [128, 160, 192, 256, 320];

  /// The variable-bitrate qualities offered, best first.
  static const vbrQualities = [0, 2, 4, 6];

  static const defaultBitrate = 192;
  static const defaultVbrQuality = 2;
  static const defaultTemplate =
      "{artist}/{album} ({year})/{track} - {title}.{type}";

  /// The kind of file ripped: MP3 unless chosen otherwise.
  RipFormat get format {
    final saved = _store.getString(_formatKey);
    return RipFormat.values.where((f) => f.name == saved).firstOrNull ??
        RipFormat.mp3;
  }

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

  /// The folder discs are ripped to unless another is picked for a rip, or
  /// null to ask each time.
  String? get folder {
    final saved = _store.getString(_folderKey);
    return saved == null || saved.isEmpty ? null : saved;
  }

  /// What the user typed for the file names, which may be empty.
  String get templateText => _store.getString(_templateKey) ?? "";

  /// How the folders and files are named; [defaultTemplate] while
  /// [templateText] is blank.
  String get template =>
      templateText.trim().isEmpty ? defaultTemplate : templateText;

  Mp3Quality get quality =>
      Mp3Quality(vbr: vbr, bitrate: bitrate, vbrQuality: vbrQuality);

  /// The settings as the options of a rip.
  RipOptions get options => RipOptions(
    format: format,
    vbr: vbr,
    bitrate: bitrate,
    vbrQuality: vbrQuality,
    embedCover: embedCover,
    addToLibrary: addToLibrary,
    template: template,
  );

  Future<void> setFolder(String? value) =>
      _set(() => _store.setString(_folderKey, value ?? ""));

  Future<void> setTemplate(String value) =>
      _set(() => _store.setString(_templateKey, value));

  Future<void> setFormat(RipFormat value) =>
      _set(() => _store.setString(_formatKey, value.name));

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
