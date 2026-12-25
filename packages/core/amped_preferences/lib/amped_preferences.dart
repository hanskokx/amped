/// The preferences every feature's pages are built from: the declarative
/// model of a preference — a toggle, a choice or an action — grouped into
/// sections, and the widgets both platforms render them with.
library;

export "package:amped_shared_ui/design.dart"
    show
        PreferencesColumn,
        PreferencesGroup,
        PreferencesList,
        PreferencesPageHeader,
        PreferencesStudioButton,
        PrefsHeading,
        PrefsOptionBox,
        PrefsRadio,
        PrefsToggle,
        maxPreferencesWidth;

export "src/contracts/preference_group.dart";
export "src/contracts/preference_item.dart";
export "src/preferences_page.dart";
export "src/widgets/mobile_preferences_group_view.dart";
export "src/widgets/preference_token_field.dart";
export "src/widgets/preferences_group_view.dart";
export "src/widgets/preferences_groups_page.dart";
