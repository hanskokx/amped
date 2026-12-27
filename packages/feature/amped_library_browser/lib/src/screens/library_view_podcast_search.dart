import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;

import "../generated/library_browser_localizations.dart";
import "library_view_compact.dart";
import "library_view_controls.dart" show Tap;
import "library_view_podcast_results.dart";
import "library_view_toolbar.dart";
import "library_view_touch.dart";

/// How the library finds and adds podcasts, for the app to hand it: a search
/// of the podcast directory, what subscribing to a result does, and what the
/// button next to the search field opens.
@immutable
class PodcastDiscovery {
  const PodcastDiscovery({
    required this.search,
    required this.onSubscribe,
    required this.onAdd,
    required this.details,
  });

  /// The podcasts that match a term.
  final Future<Result<List<PodcastSearchResult>, AppError>> Function(
    String term,
  )
  search;

  /// What the feed of a podcast a search found says of it.
  final Future<Result<Podcast, AppError>> Function(PodcastSearchResult podcast)
  details;

  /// Subscribes to a podcast a search found.
  final void Function(PodcastSearchResult podcast) onSubscribe;

  /// Opens the dialog that searches for podcasts and subscribes to them.
  final VoidCallback onAdd;
}

/// What the search fields below it offer for podcasts, and the library they
/// search first.
class PodcastDiscoveryScope extends InheritedWidget {
  const PodcastDiscoveryScope({
    super.key,
    required this.discovery,
    required this.library,
    required super.child,
    this.addInSourceLine = false,
  });

  /// Whether a phone has the add button beside the source picked, so that the
  /// search field needs none.
  final bool addInSourceLine;

  /// What there is to find podcasts with; null where there is none.
  final PodcastDiscovery? discovery;

  /// The library the search field filters, or null where it filters none (a
  /// playlist).
  final MediaLibrary? library;

  static PodcastDiscoveryScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PodcastDiscoveryScope>();

  @override
  bool updateShouldNotify(PodcastDiscoveryScope old) =>
      discovery != old.discovery ||
      library != old.library ||
      addInSourceLine != old.addInSourceLine;
}

/// The button right of the search field that opens the dialog for adding
/// podcasts, or nothing where the library can't add any.
class AddPodcastButton extends StatelessWidget {
  const AddPodcastButton({
    super.key,
    required this.colors,
    this.height = barButtonHeight,
    this.gap = 0,
  });

  final PlEditConfig colors;
  final double height;

  /// The room before the button, which goes with it.
  final double gap;

  @override
  Widget build(BuildContext context) {
    final scope = PodcastDiscoveryScope.maybeOf(context);
    final discovery = scope?.discovery;
    if (discovery == null ||
        (scope!.addInSourceLine &&
            (Touch.maybeOf(context)?.compact ?? false))) {
      return const SizedBox.shrink();
    }
    final label = LibraryBrowserLocalizations.of(context).mlAddPodcast;
    return Padding(
      padding: EdgeInsets.only(left: gap),
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: HoverTip(
          message: label,
          colors: colors,
          child: Tap(
            behavior: HitTestBehavior.opaque,
            onTap: discovery.onAdd,
            child: DecoratedBox(
              key: const ValueKey("add-podcast-button"),
              decoration: BoxDecoration(
                borderRadius: barRadius,
                color: colors.normalBg,
                border: Border.all(color: colors.normal.withAlpha(90)),
              ),
              child: SizedBox(
                width: height,
                height: height,
                child: Center(
                  child: PlatformGlyph(
                    Icons.add,
                    size: barIconSize,
                    color: colors.normal,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [child], or in its place the podcasts that match what was searched when
/// the library has nothing that does.
class PodcastSearchResults extends StatefulWidget {
  const PodcastSearchResults({
    super.key,
    required this.query,
    required this.colors,
    required this.child,
    this.coverProvider,
  });

  /// The library, shown while it has something that matches.
  final Widget child;

  /// Gives the picture at an address.
  final ImageProvider Function(String url)? coverProvider;

  /// The text of the search field.
  final TextEditingController query;
  final PlEditConfig colors;

  /// How long the text rests before the directory is searched.
  static const delay = Duration(milliseconds: 600);

  /// The shortest term the directory is searched for.
  static const minLength = 2;

  @override
  State<PodcastSearchResults> createState() => _PodcastSearchResultsState();
}

class _PodcastSearchResultsState extends State<PodcastSearchResults> {
  Timer? _timer;

  /// The library the search field filters, listened to so that a library
  /// that comes to match (or stops matching) is noticed.
  MediaLibrary? _library;

  /// The term the results are for, and what the search of it found.
  String _term = "";
  List<PodcastSearchResult>? _found;
  bool _searching = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    widget.query.addListener(_check);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final library = PodcastDiscoveryScope.maybeOf(context)?.library;
    if (library != _library) {
      _library?.removeListener(_check);
      _library = library?..addListener(_check);
    }
    _plan();
  }

  @override
  void didUpdateWidget(PodcastSearchResults old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query) {
      old.query.removeListener(_check);
      widget.query.addListener(_check);
      _plan();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.query.removeListener(_check);
    _library?.removeListener(_check);
    super.dispose();
  }

  /// Whether the directory is to be searched: the field holds a term, and
  /// the library has nothing that matches it.
  bool get _wanted {
    final scope = PodcastDiscoveryScope.maybeOf(context);
    final library = scope?.library;
    return scope?.discovery != null &&
        library != null &&
        _term.length >= PodcastSearchResults.minLength &&
        library.search(query: _term).isEmpty;
  }

  /// Something changed: what is searched for and shown follows.
  void _check() {
    if (!mounted) return;
    setState(_plan);
  }

  /// Takes the term typed, and starts the wait before searching for it when
  /// it is wanted and not searched for yet; a term no longer wanted cancels
  /// the wait.
  void _plan() {
    final term = widget.query.text.trim();
    if (term != _term) {
      _timer?.cancel();
      _timer = null;
      _term = term;
      _found = null;
      _failed = false;
      _searching = false;
    }
    if (!_wanted) {
      _timer?.cancel();
      _timer = null;
    } else if (_found == null && !_failed && !_searching && _timer == null) {
      _timer = Timer(
        PodcastSearchResults.delay,
        () => unawaited(_search(term)),
      );
    }
  }

  Future<void> _search(String term) async {
    _timer = null;
    final discovery = PodcastDiscoveryScope.maybeOf(context)?.discovery;
    if (discovery == null || !mounted || term != _term || !_wanted) return;
    setState(() => _searching = true);
    final result = await discovery.search(term);
    // Typing on has made another term the one that counts.
    if (!mounted || term != _term) return;
    setState(() {
      _searching = false;
      _failed = result.isFailure;
      _found = result.isFailure ? null : result.value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final discovery = PodcastDiscoveryScope.maybeOf(context)?.discovery;
    if (discovery == null || !_wanted) return widget.child;
    return PodcastResultsPanel(
      // A new search starts with nothing picked.
      key: ValueKey(_term),
      colors: widget.colors,
      coverProvider: widget.coverProvider,
      details: discovery.details,
      searching: _searching || (_found == null && !_failed),
      failed: _failed,
      found: _found,
      onSubscribe: discovery.onSubscribe,
    );
  }
}
