/// What Amped does, in the cards under "Plays what you have."
enum Feature {
  everySource(
    title: "Every source",
    description:
        "Your files, your servers, your podcasts and your radio streams, "
        "all in one player.",
  ),
  equalizerAndVisuals(
    title: "Equalizer and visuals",
    description:
        "An equalizer with volume and playback speed, and visualizations you can "
        "write yourself and share as small preset files.",
  ),
  networkShares(
    title: "Network shares",
    description:
        "On computers, play straight from SMB and WebDAV shares. Logins are "
        "kept in your system's secure storage.",
  ),
  video(
    title: "Video too",
    description:
        "MKV, MP4, WebM, AVI and more play in their own video window, on "
        "computers, phones and tablets.",
  ),
  tags(
    title: "Tags",
    description: "Read and write tags, from ID3 and Vorbis comments to APEv2.",
  ),
  everywhere(
    title: "At home everywhere",
    description:
        "Built with Flutter for computers, phones and tablets. On computers, "
        "your file manager shows what each skin looks like.",
  );

  const Feature({required this.title, required this.description});

  final String title;
  final String description;
}
