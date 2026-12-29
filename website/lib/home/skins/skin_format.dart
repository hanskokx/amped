/// The skin families Amped wears, and where to find more of each.
enum SkinFormat {
  classic(
    title: "Classic",
    description:
        "The skins of the desktop player that defined the late 1990s. People "
        "have made tens of thousands of them, and Amped draws them pixel for "
        "pixel, so your old favorites look the way you remember.",
    linkLabel: "Browse classic skins",
    url: "https://archive.org/details/winampskins",
  ),
  modern(
    title: "Modern (Wasabi)",
    description:
        "That player's next generation brought Wasabi: free-form skins with "
        "sliding drawers, color themes and animation. Amped runs their "
        "scripts, so they behave as their authors meant them to. ClassicPro "
        "skins work too. Desktop only: macOS, Windows and Linux.",
    linkLabel: "Browse modern skins",
    url: "https://archive.org/details/winampskinsmodern",
  ),
  audacious(
    title: "Audacious",
    description:
        "Audacious is a free, open source audio player, long a favorite on "
        "Linux, with a collection of skins of its own. Amped wears them, so "
        "they can come with you to macOS and Windows too. Desktop only: "
        "macOS, Windows and Linux.",
    linkLabel: "Browse Audacious skins",
    url: "https://www.gnome-look.org/browse?cat=129&ord=rating",
  ),
  bamp(
    title: "BAMP",
    description:
        "BAMP is a newer, open source way to make classic skins, with artwork "
        "layered the way the finished player looks, ready for your favorite "
        "image editor. Amped loads BAMP skins as they are, so there's no "
        "converting them yourself.",
    linkLabel: "Visit bamp.skin",
    url: "https://bamp.skin/",
  );

  const SkinFormat({
    required this.title,
    required this.description,
    required this.linkLabel,
    required this.url,
  });

  final String title;
  final String description;

  /// What the link to find out more or get skins says.
  final String linkLabel;
  final String url;
}
