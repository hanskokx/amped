part of "skin_browser_bloc.dart";

/// What the skin browser shows: the skins fetched so far, the search, and
/// which skins are downloading, installed or failed.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class SkinBrowserState with SkinBrowserStateMappable {
  const SkinBrowserState({
    this.skins = const [],
    this.installed = const {},
    this.installing = const {},
    this.failed = const {},
    this.total = 0,
    this.next = 0,
    this.loading = false,
    this.error,
    this.query = "",
    this.sort = SkinSort.popular,
    this.kind = SkinKind.all,
    this.down = const {},
    this.offline = false,
  });

  final List<ArchiveSkin> skins;

  /// The ids of the skins installed from here.
  final Set<String> installed;
  final Set<String> installing;

  /// Why a skin's download or install failed, by its id.
  final Map<String, AppError> failed;

  /// How many skins the whole listing holds.
  final int total;

  /// Where the next page starts in the library's listing, which can hold
  /// more than [skins] does.
  final int next;
  final bool loading;

  /// Why the listing could not be fetched.
  final AppError? error;
  final String query;
  final SkinSort sort;

  /// Which kind of skin was picked. A handheld lists classic ones regardless.
  final SkinKind kind;

  /// The kinds whose source did not answer when last asked.
  final Set<SkinKind> down;

  /// Whether [error] is from having no connection to the internet at all.
  final bool offline;

  /// The kinds that have a source to show, in the filter's order.
  List<SkinKind> get available => [
    for (final kind in SkinKind.sources)
      if (!down.contains(kind)) kind,
  ];

  bool get hasMore => next < total;
}
