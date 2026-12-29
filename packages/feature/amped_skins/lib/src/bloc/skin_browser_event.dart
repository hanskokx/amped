part of "skin_browser_bloc.dart";

/// What the user does in the skin browser.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
sealed class SkinBrowserEvent with SkinBrowserEventMappable {
  const SkinBrowserEvent();
}

/// A page of the listing is wanted: the first when [reset] (a new search or
/// order), else the one after what is shown.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class SkinBrowserLoaded extends SkinBrowserEvent
    with SkinBrowserLoadedMappable {
  const SkinBrowserLoaded({required this.reset});

  final bool reset;
}

/// The search text changed.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class SkinBrowserSearched extends SkinBrowserEvent
    with SkinBrowserSearchedMappable {
  const SkinBrowserSearched(this.text);

  final String text;
}

/// The listing's order changed.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class SkinBrowserSorted extends SkinBrowserEvent
    with SkinBrowserSortedMappable {
  const SkinBrowserSorted(this.sort);

  final SkinSort sort;
}

/// The kind of skin to list changed.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class SkinBrowserFiltered extends SkinBrowserEvent
    with SkinBrowserFilteredMappable {
  const SkinBrowserFiltered(this.kind);

  final SkinKind kind;
}

/// The user wants [skin] installed.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class SkinBrowserDownloaded extends SkinBrowserEvent
    with SkinBrowserDownloadedMappable {
  const SkinBrowserDownloaded(this.skin);

  final ArchiveSkin skin;
}
