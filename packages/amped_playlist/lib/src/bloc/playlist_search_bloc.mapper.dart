// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
// ignore_for_file: type=lint
// ignore_for_file: invalid_use_of_protected_member
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter

part of 'playlist_search_bloc.dart';

class PlaylistSearchEventMapper extends ClassMapperBase<PlaylistSearchEvent> {
  PlaylistSearchEventMapper._();

  static PlaylistSearchEventMapper? _instance;
  static PlaylistSearchEventMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = PlaylistSearchEventMapper._());
      PlaylistSearchQueryChangedMapper.ensureInitialized();
      PlaylistSearchPlaylistChangedMapper.ensureInitialized();
      PlaylistSearchHighlightMovedMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'PlaylistSearchEvent';

  @override
  final MappableFields<PlaylistSearchEvent> fields = const {};

  static PlaylistSearchEvent _instantiate(DecodingData data) {
    throw MapperException.missingConstructor('PlaylistSearchEvent');
  }

  @override
  final Function instantiate = _instantiate;
}

mixin PlaylistSearchEventMappable {
  PlaylistSearchEventCopyWith<
    PlaylistSearchEvent,
    PlaylistSearchEvent,
    PlaylistSearchEvent
  >
  get copyWith;
}

abstract class PlaylistSearchEventCopyWith<
  $R,
  $In extends PlaylistSearchEvent,
  $Out
>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call();
  PlaylistSearchEventCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class PlaylistSearchQueryChangedMapper
    extends ClassMapperBase<PlaylistSearchQueryChanged> {
  PlaylistSearchQueryChangedMapper._();

  static PlaylistSearchQueryChangedMapper? _instance;
  static PlaylistSearchQueryChangedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = PlaylistSearchQueryChangedMapper._(),
      );
      PlaylistSearchEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'PlaylistSearchQueryChanged';

  static String _$query(PlaylistSearchQueryChanged v) => v.query;
  static const Field<PlaylistSearchQueryChanged, String> _f$query = Field(
    'query',
    _$query,
  );

  @override
  final MappableFields<PlaylistSearchQueryChanged> fields = const {
    #query: _f$query,
  };

  static PlaylistSearchQueryChanged _instantiate(DecodingData data) {
    return PlaylistSearchQueryChanged(data.dec(_f$query));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin PlaylistSearchQueryChangedMappable {
  PlaylistSearchQueryChangedCopyWith<
    PlaylistSearchQueryChanged,
    PlaylistSearchQueryChanged,
    PlaylistSearchQueryChanged
  >
  get copyWith =>
      _PlaylistSearchQueryChangedCopyWithImpl<
        PlaylistSearchQueryChanged,
        PlaylistSearchQueryChanged
      >(this as PlaylistSearchQueryChanged, $identity, $identity);
  @override
  String toString() {
    return PlaylistSearchQueryChangedMapper.ensureInitialized().stringifyValue(
      this as PlaylistSearchQueryChanged,
    );
  }

  @override
  bool operator ==(Object other) {
    return PlaylistSearchQueryChangedMapper.ensureInitialized().equalsValue(
      this as PlaylistSearchQueryChanged,
      other,
    );
  }

  @override
  int get hashCode {
    return PlaylistSearchQueryChangedMapper.ensureInitialized().hashValue(
      this as PlaylistSearchQueryChanged,
    );
  }
}

extension PlaylistSearchQueryChangedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, PlaylistSearchQueryChanged, $Out> {
  PlaylistSearchQueryChangedCopyWith<$R, PlaylistSearchQueryChanged, $Out>
  get $asPlaylistSearchQueryChanged => $base.as(
    (v, t, t2) => _PlaylistSearchQueryChangedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class PlaylistSearchQueryChangedCopyWith<
  $R,
  $In extends PlaylistSearchQueryChanged,
  $Out
>
    implements PlaylistSearchEventCopyWith<$R, $In, $Out> {
  @override
  $R call({String? query});
  PlaylistSearchQueryChangedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _PlaylistSearchQueryChangedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, PlaylistSearchQueryChanged, $Out>
    implements
        PlaylistSearchQueryChangedCopyWith<
          $R,
          PlaylistSearchQueryChanged,
          $Out
        > {
  _PlaylistSearchQueryChangedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<PlaylistSearchQueryChanged> $mapper =
      PlaylistSearchQueryChangedMapper.ensureInitialized();
  @override
  $R call({String? query}) =>
      $apply(FieldCopyWithData({if (query != null) #query: query}));
  @override
  PlaylistSearchQueryChanged $make(CopyWithData data) =>
      PlaylistSearchQueryChanged(data.get(#query, or: $value.query));

  @override
  PlaylistSearchQueryChangedCopyWith<$R2, PlaylistSearchQueryChanged, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _PlaylistSearchQueryChangedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class PlaylistSearchPlaylistChangedMapper
    extends ClassMapperBase<PlaylistSearchPlaylistChanged> {
  PlaylistSearchPlaylistChangedMapper._();

  static PlaylistSearchPlaylistChangedMapper? _instance;
  static PlaylistSearchPlaylistChangedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = PlaylistSearchPlaylistChangedMapper._(),
      );
      PlaylistSearchEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'PlaylistSearchPlaylistChanged';

  @override
  final MappableFields<PlaylistSearchPlaylistChanged> fields = const {};

  static PlaylistSearchPlaylistChanged _instantiate(DecodingData data) {
    return PlaylistSearchPlaylistChanged();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin PlaylistSearchPlaylistChangedMappable {
  PlaylistSearchPlaylistChangedCopyWith<
    PlaylistSearchPlaylistChanged,
    PlaylistSearchPlaylistChanged,
    PlaylistSearchPlaylistChanged
  >
  get copyWith =>
      _PlaylistSearchPlaylistChangedCopyWithImpl<
        PlaylistSearchPlaylistChanged,
        PlaylistSearchPlaylistChanged
      >(this as PlaylistSearchPlaylistChanged, $identity, $identity);
  @override
  String toString() {
    return PlaylistSearchPlaylistChangedMapper.ensureInitialized()
        .stringifyValue(this as PlaylistSearchPlaylistChanged);
  }

  @override
  bool operator ==(Object other) {
    return PlaylistSearchPlaylistChangedMapper.ensureInitialized().equalsValue(
      this as PlaylistSearchPlaylistChanged,
      other,
    );
  }

  @override
  int get hashCode {
    return PlaylistSearchPlaylistChangedMapper.ensureInitialized().hashValue(
      this as PlaylistSearchPlaylistChanged,
    );
  }
}

extension PlaylistSearchPlaylistChangedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, PlaylistSearchPlaylistChanged, $Out> {
  PlaylistSearchPlaylistChangedCopyWith<$R, PlaylistSearchPlaylistChanged, $Out>
  get $asPlaylistSearchPlaylistChanged => $base.as(
    (v, t, t2) =>
        _PlaylistSearchPlaylistChangedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class PlaylistSearchPlaylistChangedCopyWith<
  $R,
  $In extends PlaylistSearchPlaylistChanged,
  $Out
>
    implements PlaylistSearchEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  PlaylistSearchPlaylistChangedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _PlaylistSearchPlaylistChangedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, PlaylistSearchPlaylistChanged, $Out>
    implements
        PlaylistSearchPlaylistChangedCopyWith<
          $R,
          PlaylistSearchPlaylistChanged,
          $Out
        > {
  _PlaylistSearchPlaylistChangedCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<PlaylistSearchPlaylistChanged> $mapper =
      PlaylistSearchPlaylistChangedMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  PlaylistSearchPlaylistChanged $make(CopyWithData data) =>
      PlaylistSearchPlaylistChanged();

  @override
  PlaylistSearchPlaylistChangedCopyWith<
    $R2,
    PlaylistSearchPlaylistChanged,
    $Out2
  >
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _PlaylistSearchPlaylistChangedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class PlaylistSearchHighlightMovedMapper
    extends ClassMapperBase<PlaylistSearchHighlightMoved> {
  PlaylistSearchHighlightMovedMapper._();

  static PlaylistSearchHighlightMovedMapper? _instance;
  static PlaylistSearchHighlightMovedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = PlaylistSearchHighlightMovedMapper._(),
      );
      PlaylistSearchEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'PlaylistSearchHighlightMoved';

  static int _$delta(PlaylistSearchHighlightMoved v) => v.delta;
  static const Field<PlaylistSearchHighlightMoved, int> _f$delta = Field(
    'delta',
    _$delta,
    opt: true,
    def: 0,
  );
  static int? _$to(PlaylistSearchHighlightMoved v) => v.to;
  static const Field<PlaylistSearchHighlightMoved, int> _f$to = Field(
    'to',
    _$to,
    opt: true,
  );

  @override
  final MappableFields<PlaylistSearchHighlightMoved> fields = const {
    #delta: _f$delta,
    #to: _f$to,
  };

  static PlaylistSearchHighlightMoved _instantiate(DecodingData data) {
    return PlaylistSearchHighlightMoved(
      delta: data.dec(_f$delta),
      to: data.dec(_f$to),
    );
  }

  @override
  final Function instantiate = _instantiate;
}

mixin PlaylistSearchHighlightMovedMappable {
  PlaylistSearchHighlightMovedCopyWith<
    PlaylistSearchHighlightMoved,
    PlaylistSearchHighlightMoved,
    PlaylistSearchHighlightMoved
  >
  get copyWith =>
      _PlaylistSearchHighlightMovedCopyWithImpl<
        PlaylistSearchHighlightMoved,
        PlaylistSearchHighlightMoved
      >(this as PlaylistSearchHighlightMoved, $identity, $identity);
  @override
  String toString() {
    return PlaylistSearchHighlightMovedMapper.ensureInitialized()
        .stringifyValue(this as PlaylistSearchHighlightMoved);
  }

  @override
  bool operator ==(Object other) {
    return PlaylistSearchHighlightMovedMapper.ensureInitialized().equalsValue(
      this as PlaylistSearchHighlightMoved,
      other,
    );
  }

  @override
  int get hashCode {
    return PlaylistSearchHighlightMovedMapper.ensureInitialized().hashValue(
      this as PlaylistSearchHighlightMoved,
    );
  }
}

extension PlaylistSearchHighlightMovedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, PlaylistSearchHighlightMoved, $Out> {
  PlaylistSearchHighlightMovedCopyWith<$R, PlaylistSearchHighlightMoved, $Out>
  get $asPlaylistSearchHighlightMoved => $base.as(
    (v, t, t2) => _PlaylistSearchHighlightMovedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class PlaylistSearchHighlightMovedCopyWith<
  $R,
  $In extends PlaylistSearchHighlightMoved,
  $Out
>
    implements PlaylistSearchEventCopyWith<$R, $In, $Out> {
  @override
  $R call({int? delta, int? to});
  PlaylistSearchHighlightMovedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _PlaylistSearchHighlightMovedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, PlaylistSearchHighlightMoved, $Out>
    implements
        PlaylistSearchHighlightMovedCopyWith<
          $R,
          PlaylistSearchHighlightMoved,
          $Out
        > {
  _PlaylistSearchHighlightMovedCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<PlaylistSearchHighlightMoved> $mapper =
      PlaylistSearchHighlightMovedMapper.ensureInitialized();
  @override
  $R call({int? delta, Object? to = $none}) => $apply(
    FieldCopyWithData({
      if (delta != null) #delta: delta,
      if (to != $none) #to: to,
    }),
  );
  @override
  PlaylistSearchHighlightMoved $make(CopyWithData data) =>
      PlaylistSearchHighlightMoved(
        delta: data.get(#delta, or: $value.delta),
        to: data.get(#to, or: $value.to),
      );

  @override
  PlaylistSearchHighlightMovedCopyWith<$R2, PlaylistSearchHighlightMoved, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _PlaylistSearchHighlightMovedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class PlaylistSearchStateMapper extends ClassMapperBase<PlaylistSearchState> {
  PlaylistSearchStateMapper._();

  static PlaylistSearchStateMapper? _instance;
  static PlaylistSearchStateMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = PlaylistSearchStateMapper._());
      PlaylistMatchMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'PlaylistSearchState';

  static String _$query(PlaylistSearchState v) => v.query;
  static const Field<PlaylistSearchState, String> _f$query = Field(
    'query',
    _$query,
    opt: true,
    def: "",
  );
  static List<PlaylistMatch> _$matches(PlaylistSearchState v) => v.matches;
  static const Field<PlaylistSearchState, List<PlaylistMatch>> _f$matches =
      Field('matches', _$matches, opt: true, def: const []);
  static int _$highlight(PlaylistSearchState v) => v.highlight;
  static const Field<PlaylistSearchState, int> _f$highlight = Field(
    'highlight',
    _$highlight,
    opt: true,
    def: 0,
  );

  @override
  final MappableFields<PlaylistSearchState> fields = const {
    #query: _f$query,
    #matches: _f$matches,
    #highlight: _f$highlight,
  };

  static PlaylistSearchState _instantiate(DecodingData data) {
    return PlaylistSearchState(
      query: data.dec(_f$query),
      matches: data.dec(_f$matches),
      highlight: data.dec(_f$highlight),
    );
  }

  @override
  final Function instantiate = _instantiate;
}

mixin PlaylistSearchStateMappable {
  PlaylistSearchStateCopyWith<
    PlaylistSearchState,
    PlaylistSearchState,
    PlaylistSearchState
  >
  get copyWith =>
      _PlaylistSearchStateCopyWithImpl<
        PlaylistSearchState,
        PlaylistSearchState
      >(this as PlaylistSearchState, $identity, $identity);
  @override
  String toString() {
    return PlaylistSearchStateMapper.ensureInitialized().stringifyValue(
      this as PlaylistSearchState,
    );
  }

  @override
  bool operator ==(Object other) {
    return PlaylistSearchStateMapper.ensureInitialized().equalsValue(
      this as PlaylistSearchState,
      other,
    );
  }

  @override
  int get hashCode {
    return PlaylistSearchStateMapper.ensureInitialized().hashValue(
      this as PlaylistSearchState,
    );
  }
}

extension PlaylistSearchStateValueCopy<$R, $Out>
    on ObjectCopyWith<$R, PlaylistSearchState, $Out> {
  PlaylistSearchStateCopyWith<$R, PlaylistSearchState, $Out>
  get $asPlaylistSearchState => $base.as(
    (v, t, t2) => _PlaylistSearchStateCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class PlaylistSearchStateCopyWith<
  $R,
  $In extends PlaylistSearchState,
  $Out
>
    implements ClassCopyWith<$R, $In, $Out> {
  ListCopyWith<
    $R,
    PlaylistMatch,
    PlaylistMatchCopyWith<$R, PlaylistMatch, PlaylistMatch>
  >
  get matches;
  $R call({String? query, List<PlaylistMatch>? matches, int? highlight});
  PlaylistSearchStateCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _PlaylistSearchStateCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, PlaylistSearchState, $Out>
    implements PlaylistSearchStateCopyWith<$R, PlaylistSearchState, $Out> {
  _PlaylistSearchStateCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<PlaylistSearchState> $mapper =
      PlaylistSearchStateMapper.ensureInitialized();
  @override
  ListCopyWith<
    $R,
    PlaylistMatch,
    PlaylistMatchCopyWith<$R, PlaylistMatch, PlaylistMatch>
  >
  get matches => ListCopyWith(
    $value.matches,
    (v, t) => v.copyWith.$chain(t),
    (v) => call(matches: v),
  );
  @override
  $R call({String? query, List<PlaylistMatch>? matches, int? highlight}) =>
      $apply(
        FieldCopyWithData({
          if (query != null) #query: query,
          if (matches != null) #matches: matches,
          if (highlight != null) #highlight: highlight,
        }),
      );
  @override
  PlaylistSearchState $make(CopyWithData data) => PlaylistSearchState(
    query: data.get(#query, or: $value.query),
    matches: data.get(#matches, or: $value.matches),
    highlight: data.get(#highlight, or: $value.highlight),
  );

  @override
  PlaylistSearchStateCopyWith<$R2, PlaylistSearchState, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _PlaylistSearchStateCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

