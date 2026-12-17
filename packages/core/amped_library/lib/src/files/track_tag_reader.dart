import "dart:io";
import "dart:isolate";

import "package:amped_media_source/amped_media_source.dart";
import "package:amped_tags/amped_tags.dart";
import "package:audio_metadata_reader/audio_metadata_reader.dart";

import "media_files.dart";

/// [files]' tags, read in a background isolate (null for a file that can't
/// be read).
Future<List<TrackTags?>> readTagsInBackground(List<String> files) =>
    Isolate.run(() => [for (final path in files) _readTrackTags(path)]);

const Set<String> _mp4Extensions = {"mp4", "m4v", "mov"};

/// What the tags of the file at [path] say, or null when it can't be read
/// at all (missing, or on a volume that isn't mounted), so that nothing is
/// cached for it.
TrackTags? _readTrackTags(String path) {
  // The tag readers know audio files and MP4; handing them a film in
  // another container (Matroska, AVI, ...) makes them parse a file of many
  // gigabytes, over a network share perhaps, for no tags. Its length is
  // known once it plays.
  if (MediaFiles.isVideo(path) &&
      !_mp4Extensions.contains(MediaFiles.extensionOf(path))) {
    return TrackTags(path);
  }
  final read = _readTrackTagsWithReader(path);
  if (read?.title != null && read?.artist != null) return read;
  // The general tag reader missed some of the text, which it also does for
  // tags it can't parse (an ID3v2.4 tag with an unusual frame, say). The
  // File Info dialog's own reader copes with more: fill in what is missing
  // from it.
  try {
    final fields = readFileTags(path).fields;
    final title = read?.title ?? fields[TagField.title];
    final artist = read?.artist ?? fields[TagField.artist];
    final album = read?.album ?? fields[TagField.album];
    if (title == null && artist == null && album == null) return read;
    int? number(TagField field) =>
        int.tryParse(fields[field]?.split("/").first.trim() ?? "");
    final genres = read?.genres ?? const <String>[];
    return TrackTags(
      path,
      artist: artist,
      album: album,
      title: title,
      genres: [
        if (genres.isNotEmpty)
          ...genres
        else if (fields[TagField.genre] case final genre?)
          genre,
      ],
      trackNumber: read?.trackNumber ?? number(TagField.track),
      discNumber: read?.discNumber ?? number(TagField.disc),
      year: read?.year ?? _yearOfText(fields[TagField.year]),
      duration: read?.duration,
      bitrate: read?.bitrate,
      sampleRate: read?.sampleRate,
      channels: read?.channels,
    );
  } on Object {
    return read;
  }
}

/// The year in [metadata], whichever kind it is.
int? _yearOf(AudioMetadata metadata) => switch (metadata) {
  Mp3Metadata(:final year) => year,
  Mp4Metadata(:final year) => year?.year,
  VorbisMetadata(:final date) => date.isEmpty ? null : date.first.year,
  RiffMetadata(:final year) => year?.year,
  ApeMetadata(:final date) => date?.year,
  _ => null,
};

/// The year at the start of [text] (`2016`, `2016-05-01`), or null.
int? _yearOfText(String? text) {
  final year = int.tryParse(text?.trim().split(RegExp(r"\D")).first ?? "");
  return year != null && year > 0 ? year : null;
}

TrackTags? _readTrackTagsWithReader(String path) {
  final first = _readTrackTagsOnce(path);
  // An MP3 that came back without any text may have been read badly (a
  // network share can answer short): once more before it is cached so.
  if (first != null &&
      path.toLowerCase().endsWith(".mp3") &&
      first.title == null &&
      first.artist == null &&
      first.album == null) {
    return _readTrackTagsOnce(path) ?? first;
  }
  return first;
}

TrackTags? _readTrackTagsOnce(String path) {
  // The tag reader gets FLAC wrong (a PCM bitrate, or nothing at all when
  // it trips over a block it doesn't know), so FLAC's stream info is read
  // here.
  // Nothing here may throw: one odd file would lose its whole batch.
  T? orNull<T>(T Function() read) {
    try {
      return read();
    } on Object {
      return null;
    }
  }

  final flac = orNull(() => readFlacStreamInfo(path));
  final channels = orNull(() => readChannelCount(path));
  final isMp3 = path.toLowerCase().endsWith(".mp3");
  // The tag reader answers a tag it can't decode with a blank string, not
  // null, which would pass for text that is there.
  String? text(String? value) =>
      value == null || value.trim().isEmpty ? null : value;
  try {
    final metadata = readMetadata(File(path));
    final bitrate = metadata.bitrate;
    // Fall back to the MP3's own frame headers when the tags have no
    // length.
    final mp3 = isMp3 && metadata.duration == null
        ? orNull(() => readMp3StreamInfo(path))
        : null;
    // It also misreads some tags without failing (an ID3v2.2 tag can come
    // back empty), so an MP3 with no text gets its ID3 tag read here.
    final id3 =
        isMp3 &&
            (text(metadata.artist) == null ||
                text(metadata.title) == null ||
                text(metadata.album) == null)
        ? orNull(() => readId3Text(path))
        : null;
    return TrackTags(
      path,
      artist: text(metadata.artist) ?? id3?.artist,
      album: text(metadata.album) ?? id3?.album,
      title: text(metadata.title) ?? id3?.title,
      genres: [
        for (final genre in metadata.genres)
          if (genre.trim().isNotEmpty) genre.trim(),
      ],
      trackNumber: metadata.trackNumber,
      discNumber: metadata.discNumber,
      year: _yearOf(metadata),
      duration: flac?.duration ?? metadata.duration ?? mp3?.duration,
      // Tags report bits per second; the classic player shows kbps.
      bitrate:
          flac?.bitrate ??
          (bitrate == null
              ? mp3?.bitrate
              : (bitrate >= 10000 ? bitrate ~/ 1000 : bitrate)),
      sampleRate: flac?.sampleRate ?? metadata.sampleRate ?? mp3?.sampleRate,
      channels: channels,
    );
  } on Object {
    // The tag reader can't parse everything, e.g. the ID3v2.2 tags older
    // iTunes versions wrote, so MP3s get their tags and length read here.
    final mp3 = isMp3 ? orNull(() => readMp3StreamInfo(path)) : null;
    final id3 = isMp3 ? orNull(() => readId3Text(path)) : null;
    if (flac == null && channels == null && mp3 == null && id3 == null) {
      return null;
    }
    return TrackTags(
      path,
      artist: id3?.artist,
      album: id3?.album,
      title: id3?.title,
      duration: flac?.duration ?? mp3?.duration,
      bitrate: flac?.bitrate ?? mp3?.bitrate,
      sampleRate: flac?.sampleRate ?? mp3?.sampleRate,
      channels: channels,
    );
  }
}
