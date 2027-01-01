// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'file_info_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class FileInfoLocalizationsEn extends FileInfoLocalizations {
  FileInfoLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get tagLookupRetry => 'Retry';

  @override
  String get tagLookupPrivacy =>
      'Looking up a song sends its fingerprint and length to AcoustID and the matching recording\'s ID to MusicBrainz. Nothing else about you or your files is sent.';

  @override
  String get metadataGroup => 'Metadata';

  @override
  String get formatInfoGroup => 'Format Info';

  @override
  String get replayGainGroup => 'Replay Gain';

  @override
  String get genreListTooltip => 'Genres';

  @override
  String get formatMp3 => 'MPEG audio';

  @override
  String get formatFlac => 'FLAC';

  @override
  String get formatOggVorbis => 'Ogg Vorbis';

  @override
  String get formatOggOpus => 'Ogg Opus';

  @override
  String get formatOggSpeex => 'Ogg Speex';

  @override
  String get formatOggFlac => 'Ogg FLAC';

  @override
  String get formatApeTagged => 'APE-tagged audio';

  @override
  String get formatWav => 'WAV';

  @override
  String get formatMp4 => 'MPEG-4';

  @override
  String get formatUnknown => 'Unknown format';

  @override
  String formatInfoTags(String tags) {
    return 'Tags: $tags';
  }

  @override
  String get formatInfoNoTags => 'Tags: none';

  @override
  String formatInfoSize(int bytes) {
    return 'Size: $bytes bytes';
  }

  @override
  String formatInfoLength(int seconds) {
    return 'Length: $seconds seconds';
  }

  @override
  String formatInfoBitrate(int kbps) {
    return 'Bitrate: $kbps kbps';
  }

  @override
  String formatInfoSampleRate(int hz) {
    return 'Sample rate: $hz Hz';
  }

  @override
  String get channelsMono => 'Mono';

  @override
  String get channelsStereo => 'Stereo';

  @override
  String channelsCount(int count) {
    return '$count channels';
  }

  @override
  String replayGainTrack(String gain) {
    return 'Track gain: $gain';
  }

  @override
  String replayGainAlbum(String gain) {
    return 'Album gain: $gain';
  }

  @override
  String fileInfoReadError(String error) {
    return 'Can\'t read this file\'s tags: $error';
  }

  @override
  String fileInfoWriteError(String error) {
    return 'Couldn\'t save the tags: $error';
  }

  @override
  String get fileInfoNoRawTags => 'This file has no tags.';

  @override
  String get includeId3v1 => 'Include ID3v1 tag in file';

  @override
  String get includeId3v2 => 'Include ID3v2 tag in file';

  @override
  String get copyToId3v1 => 'Copy to ID3v1';

  @override
  String get copyToId3v2 => 'Copy to ID3v2';

  @override
  String get artworkEditorGroup => 'Artwork editor';

  @override
  String get artworkTypeLabel => 'Artwork type:';

  @override
  String get downloadArtwork => 'Download';

  @override
  String get artworkStoredInDatabase =>
      'This file can\'t hold artwork, so the cover was kept in Amped\'s database.';

  @override
  String get artworkNotFound =>
      'No artwork found. Check the Artist and Album fields.';

  @override
  String get changeArtwork => 'Change...';

  @override
  String get deleteArtwork => 'Delete';

  @override
  String get noImage => '(no image)';

  @override
  String artworkDetails(
    String type,
    String width,
    String height,
    String origin,
    String format,
  ) {
    return '$type: ${width}x$height, origin: $origin, type: $format';
  }

  @override
  String get artworkOriginEmbedded => 'embedded';

  @override
  String get unknownMime => 'unknown';

  @override
  String get artworkNotAnImage => 'That file isn\'t an image amped can embed.';

  @override
  String get artworkNotEditable => 'Pictures can\'t be stored in this file.';

  @override
  String fileInfoPicturesReadError(String error) {
    return 'Couldn\'t read the pictures: $error';
  }

  @override
  String get artworkTypeOther => 'Other';

  @override
  String get artworkTypeFileIcon => 'File icon (32x32 PNG)';

  @override
  String get artworkTypeOtherFileIcon => 'Other file icon';

  @override
  String get artworkTypeFrontCover => 'Front cover';

  @override
  String get artworkTypeBackCover => 'Back cover';

  @override
  String get artworkTypeLeaflet => 'Leaflet page';

  @override
  String get artworkTypeMedia => 'Media (label side)';

  @override
  String get artworkTypeLeadArtist => 'Lead artist';

  @override
  String get artworkTypeArtist => 'Artist';

  @override
  String get artworkTypeConductor => 'Conductor';

  @override
  String get artworkTypeBand => 'Band';

  @override
  String get artworkTypeComposer => 'Composer';

  @override
  String get artworkTypeLyricist => 'Lyricist';

  @override
  String get artworkTypeRecordingLocation => 'Recording location';

  @override
  String get artworkTypeDuringRecording => 'During recording';

  @override
  String get artworkTypeDuringPerformance => 'During performance';

  @override
  String get artworkTypeVideoCapture => 'Video screen capture';

  @override
  String get artworkTypeBrightFish => 'A bright colored fish';

  @override
  String get artworkTypeIllustration => 'Illustration';

  @override
  String get artworkTypeBandLogo => 'Band logo';

  @override
  String get artworkTypePublisherLogo => 'Publisher logo';

  @override
  String get fileInfoNotEditable =>
      'This field can\'t be stored in this file type.';

  @override
  String get tagNameColumn => 'Name';

  @override
  String get tagValueColumn => 'Value';

  @override
  String get lookUpTagsEllipsis => 'Look up tags...';

  @override
  String get lookUpTagsTooltip =>
      'Identify this song by its sound (AcoustID) and fetch its tags from MusicBrainz.';

  @override
  String get tagLookupTitle => 'Look Up Tags';

  @override
  String get tagLookupSearching =>
      'Fingerprinting the song and searching MusicBrainz...';

  @override
  String get tagLookupNoMatch =>
      'AcoustID doesn\'t know this recording, so there are no tags to suggest.';

  @override
  String get tagLookupMissingKey =>
      'Tag lookup isn\'t available in this build of Amped: it has no AcoustID API key.';

  @override
  String get tagLookupInvalidKey =>
      'AcoustID didn\'t accept this build\'s API key, so tags can\'t be looked up.';

  @override
  String tagLookupFingerprintFailed(String error) {
    return 'This file couldn\'t be fingerprinted: $error';
  }

  @override
  String get tagLookupBusy =>
      'The lookup service is busy right now. Wait a moment, then try again.';

  @override
  String get tagLookupUnreachable =>
      'Couldn\'t reach the lookup service. Check your internet connection, then try again.';

  @override
  String get tagLookupPickHint =>
      'Pick the release this file is from. Its tags go into the fields; nothing is saved until you press OK.';

  @override
  String get tagLookupUse => 'Use these tags';

  @override
  String get tagLookupMatchLabel => 'match';

  @override
  String tagLookupAlbum(String album) {
    return 'Album: $album';
  }

  @override
  String tagLookupReleasedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Released $dateString';
  }

  @override
  String tagLookupReleasedMonth(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMM(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Released $dateString';
  }

  @override
  String tagLookupReleasedYear(String year) {
    return 'Released $year';
  }

  @override
  String tagLookupTrackOf(String track, String total) {
    return 'Track $track of $total';
  }

  @override
  String tagLookupTrack(String track) {
    return 'Track $track';
  }

  @override
  String tagLookupDisc(String disc) {
    return 'Disc $disc';
  }

  @override
  String get tagLookupApplied =>
      'Filled in from MusicBrainz. Press OK to save them.';

  @override
  String get advancedTab => 'Advanced';

  @override
  String get artworkTab => 'Artwork';

  @override
  String get basicInfo => 'Basic Info';

  @override
  String get id3v1Tab => 'ID3v1';

  @override
  String get id3v2Tab => 'ID3v2';

  @override
  String get uploadArtwork => 'Choose...';

  @override
  String get authorLabel => 'Author';

  @override
  String get narratorLabel => 'Narrator';

  @override
  String get bookLabel => 'Book';

  @override
  String get seriesLabel => 'Series';

  @override
  String get partLabel => 'Part';

  @override
  String get descriptionLabel => 'Description';

  @override
  String chaptersTab(int count) {
    return 'Chapters ($count)';
  }

  @override
  String get videoTab => 'Video';

  @override
  String get showLabel => 'Show';

  @override
  String get seasonLabel => 'Season';

  @override
  String get episodeLabel => 'Episode';

  @override
  String get airDateLabel => 'Air date';

  @override
  String get taglineLabel => 'Tagline';

  @override
  String get directorLabel => 'Director';

  @override
  String get writersLabel => 'Writers';

  @override
  String get castLabel => 'Cast';

  @override
  String get studioLabel => 'Studio';

  @override
  String get ratingLabel => 'Rating';

  @override
  String get certificateLabel => 'Rated';

  @override
  String get resolutionLabel => 'Resolution';

  @override
  String get plotLabel => 'Plot';

  @override
  String chapterNumber(int number) {
    return 'Chapter $number';
  }
}
