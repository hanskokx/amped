enum MediaSources {
  local('Local files'),
  plex('Plex'),
  jellyfin('Jellyfin'),
  subsonic('Subsonic'),
  navidrome('Navidrome'),
  soundcloud('SoundCloud'),
  audiobookshelf('Audiobookshelf'),
  podcasts('Podcasts'),
  smbAndWebdav('SMB & WebDAV'),
  internetStreams('Internet streams');

  final String label;

  const MediaSources(this.label);
}
