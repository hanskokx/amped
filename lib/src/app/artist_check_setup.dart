import "package:amped_library/amped_library.dart";
import "package:amped_tags/amped_tags.dart" show ArtistLookup, MusicBrainzGate;

import "../player/player_state.dart";
import "../player/player_tag_cache.dart";

/// Makes the check that asks MusicBrainz which names are one artist's, with
/// the answers kept beside the tags of [player]. It is off until the user
/// turns it on.
void setUpArtistCheck(PlayerState player) => ArtistCheck.shared = ArtistCheck(
  lookup: ArtistLookup(gate: MusicBrainzGate.shared).call,
  store: player.tagCacheAs<ArtistNameStore>,
);
