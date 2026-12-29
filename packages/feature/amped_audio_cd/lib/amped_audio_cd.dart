/// Audio CDs: an inserted disc as a source in the Media Library, named by
/// MusicBrainz with its cover from the Cover Art Archive, playing from the
/// disc, and the window that rips it to tagged MP3 files.
library;

export "src/api/disc_lookup_api.dart"
    show DiscHttp, DiscHttpResponse, DiscLookupApi, ioDiscHttp;
export "src/bloc/rip_bloc.dart";
export "src/classes/audio_disc.dart";
export "src/classes/disc_edits.dart";
export "src/classes/disc_metadata.dart";
export "src/flow/edit_flow.dart";
export "src/flow/rip_flow.dart";
export "src/generated/audio_cd_localizations.dart";
export "src/rip/lossless_encoders.dart";
export "src/rip/mp3_encoder.dart";
export "src/rip/rip_api.dart";
export "src/rip/rip_step.dart";
export "src/rip/rip_template.dart";
export "src/screens/rip_button.dart";
export "src/screens/rip_preferences_page.dart"
    show opticalDiscsPage, opticalDiscsPageSpec, ripPreferences;
export "src/services/audio_cd_service.dart";
export "src/settings/rip_settings.dart";
export "src/store/disc_metadata_store.dart";
export "src/store/disc_records.dart";
