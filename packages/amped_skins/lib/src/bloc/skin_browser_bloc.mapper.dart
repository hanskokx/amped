// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
// ignore_for_file: type=lint
// ignore_for_file: invalid_use_of_protected_member
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter

part of 'skin_browser_bloc.dart';

class SkinBrowserEventMapper extends ClassMapperBase<SkinBrowserEvent> {
  SkinBrowserEventMapper._();

  static SkinBrowserEventMapper? _instance;
  static SkinBrowserEventMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = SkinBrowserEventMapper._());
      SkinBrowserLoadedMapper.ensureInitialized();
      SkinBrowserSearchedMapper.ensureInitialized();
      SkinBrowserSortedMapper.ensureInitialized();
      SkinBrowserDownloadedMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'SkinBrowserEvent';

  @override
  final MappableFields<SkinBrowserEvent> fields = const {};

  static SkinBrowserEvent _instantiate(DecodingData data) {
    throw MapperException.missingConstructor('SkinBrowserEvent');
  }

  @override
  final Function instantiate = _instantiate;
}

mixin SkinBrowserEventMappable {
  SkinBrowserEventCopyWith<SkinBrowserEvent, SkinBrowserEvent, SkinBrowserEvent>
  get copyWith;
}

abstract class SkinBrowserEventCopyWith<$R, $In extends SkinBrowserEvent, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call();
  SkinBrowserEventCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class SkinBrowserLoadedMapper extends ClassMapperBase<SkinBrowserLoaded> {
  SkinBrowserLoadedMapper._();

  static SkinBrowserLoadedMapper? _instance;
  static SkinBrowserLoadedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = SkinBrowserLoadedMapper._());
      SkinBrowserEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'SkinBrowserLoaded';

  static bool _$reset(SkinBrowserLoaded v) => v.reset;
  static const Field<SkinBrowserLoaded, bool> _f$reset = Field(
    'reset',
    _$reset,
  );

  @override
  final MappableFields<SkinBrowserLoaded> fields = const {#reset: _f$reset};

  static SkinBrowserLoaded _instantiate(DecodingData data) {
    return SkinBrowserLoaded(reset: data.dec(_f$reset));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin SkinBrowserLoadedMappable {
  SkinBrowserLoadedCopyWith<
    SkinBrowserLoaded,
    SkinBrowserLoaded,
    SkinBrowserLoaded
  >
  get copyWith =>
      _SkinBrowserLoadedCopyWithImpl<SkinBrowserLoaded, SkinBrowserLoaded>(
        this as SkinBrowserLoaded,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return SkinBrowserLoadedMapper.ensureInitialized().stringifyValue(
      this as SkinBrowserLoaded,
    );
  }

  @override
  bool operator ==(Object other) {
    return SkinBrowserLoadedMapper.ensureInitialized().equalsValue(
      this as SkinBrowserLoaded,
      other,
    );
  }

  @override
  int get hashCode {
    return SkinBrowserLoadedMapper.ensureInitialized().hashValue(
      this as SkinBrowserLoaded,
    );
  }
}

extension SkinBrowserLoadedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, SkinBrowserLoaded, $Out> {
  SkinBrowserLoadedCopyWith<$R, SkinBrowserLoaded, $Out>
  get $asSkinBrowserLoaded => $base.as(
    (v, t, t2) => _SkinBrowserLoadedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class SkinBrowserLoadedCopyWith<
  $R,
  $In extends SkinBrowserLoaded,
  $Out
>
    implements SkinBrowserEventCopyWith<$R, $In, $Out> {
  @override
  $R call({bool? reset});
  SkinBrowserLoadedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _SkinBrowserLoadedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, SkinBrowserLoaded, $Out>
    implements SkinBrowserLoadedCopyWith<$R, SkinBrowserLoaded, $Out> {
  _SkinBrowserLoadedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<SkinBrowserLoaded> $mapper =
      SkinBrowserLoadedMapper.ensureInitialized();
  @override
  $R call({bool? reset}) =>
      $apply(FieldCopyWithData({if (reset != null) #reset: reset}));
  @override
  SkinBrowserLoaded $make(CopyWithData data) =>
      SkinBrowserLoaded(reset: data.get(#reset, or: $value.reset));

  @override
  SkinBrowserLoadedCopyWith<$R2, SkinBrowserLoaded, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _SkinBrowserLoadedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class SkinBrowserSearchedMapper extends ClassMapperBase<SkinBrowserSearched> {
  SkinBrowserSearchedMapper._();

  static SkinBrowserSearchedMapper? _instance;
  static SkinBrowserSearchedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = SkinBrowserSearchedMapper._());
      SkinBrowserEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'SkinBrowserSearched';

  static String _$text(SkinBrowserSearched v) => v.text;
  static const Field<SkinBrowserSearched, String> _f$text = Field(
    'text',
    _$text,
  );

  @override
  final MappableFields<SkinBrowserSearched> fields = const {#text: _f$text};

  static SkinBrowserSearched _instantiate(DecodingData data) {
    return SkinBrowserSearched(data.dec(_f$text));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin SkinBrowserSearchedMappable {
  SkinBrowserSearchedCopyWith<
    SkinBrowserSearched,
    SkinBrowserSearched,
    SkinBrowserSearched
  >
  get copyWith =>
      _SkinBrowserSearchedCopyWithImpl<
        SkinBrowserSearched,
        SkinBrowserSearched
      >(this as SkinBrowserSearched, $identity, $identity);
  @override
  String toString() {
    return SkinBrowserSearchedMapper.ensureInitialized().stringifyValue(
      this as SkinBrowserSearched,
    );
  }

  @override
  bool operator ==(Object other) {
    return SkinBrowserSearchedMapper.ensureInitialized().equalsValue(
      this as SkinBrowserSearched,
      other,
    );
  }

  @override
  int get hashCode {
    return SkinBrowserSearchedMapper.ensureInitialized().hashValue(
      this as SkinBrowserSearched,
    );
  }
}

extension SkinBrowserSearchedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, SkinBrowserSearched, $Out> {
  SkinBrowserSearchedCopyWith<$R, SkinBrowserSearched, $Out>
  get $asSkinBrowserSearched => $base.as(
    (v, t, t2) => _SkinBrowserSearchedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class SkinBrowserSearchedCopyWith<
  $R,
  $In extends SkinBrowserSearched,
  $Out
>
    implements SkinBrowserEventCopyWith<$R, $In, $Out> {
  @override
  $R call({String? text});
  SkinBrowserSearchedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _SkinBrowserSearchedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, SkinBrowserSearched, $Out>
    implements SkinBrowserSearchedCopyWith<$R, SkinBrowserSearched, $Out> {
  _SkinBrowserSearchedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<SkinBrowserSearched> $mapper =
      SkinBrowserSearchedMapper.ensureInitialized();
  @override
  $R call({String? text}) =>
      $apply(FieldCopyWithData({if (text != null) #text: text}));
  @override
  SkinBrowserSearched $make(CopyWithData data) =>
      SkinBrowserSearched(data.get(#text, or: $value.text));

  @override
  SkinBrowserSearchedCopyWith<$R2, SkinBrowserSearched, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _SkinBrowserSearchedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class SkinBrowserSortedMapper extends ClassMapperBase<SkinBrowserSorted> {
  SkinBrowserSortedMapper._();

  static SkinBrowserSortedMapper? _instance;
  static SkinBrowserSortedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = SkinBrowserSortedMapper._());
      SkinBrowserEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'SkinBrowserSorted';

  static SkinSort _$sort(SkinBrowserSorted v) => v.sort;
  static const Field<SkinBrowserSorted, SkinSort> _f$sort = Field(
    'sort',
    _$sort,
  );

  @override
  final MappableFields<SkinBrowserSorted> fields = const {#sort: _f$sort};

  static SkinBrowserSorted _instantiate(DecodingData data) {
    return SkinBrowserSorted(data.dec(_f$sort));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin SkinBrowserSortedMappable {
  SkinBrowserSortedCopyWith<
    SkinBrowserSorted,
    SkinBrowserSorted,
    SkinBrowserSorted
  >
  get copyWith =>
      _SkinBrowserSortedCopyWithImpl<SkinBrowserSorted, SkinBrowserSorted>(
        this as SkinBrowserSorted,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return SkinBrowserSortedMapper.ensureInitialized().stringifyValue(
      this as SkinBrowserSorted,
    );
  }

  @override
  bool operator ==(Object other) {
    return SkinBrowserSortedMapper.ensureInitialized().equalsValue(
      this as SkinBrowserSorted,
      other,
    );
  }

  @override
  int get hashCode {
    return SkinBrowserSortedMapper.ensureInitialized().hashValue(
      this as SkinBrowserSorted,
    );
  }
}

extension SkinBrowserSortedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, SkinBrowserSorted, $Out> {
  SkinBrowserSortedCopyWith<$R, SkinBrowserSorted, $Out>
  get $asSkinBrowserSorted => $base.as(
    (v, t, t2) => _SkinBrowserSortedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class SkinBrowserSortedCopyWith<
  $R,
  $In extends SkinBrowserSorted,
  $Out
>
    implements SkinBrowserEventCopyWith<$R, $In, $Out> {
  @override
  $R call({SkinSort? sort});
  SkinBrowserSortedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _SkinBrowserSortedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, SkinBrowserSorted, $Out>
    implements SkinBrowserSortedCopyWith<$R, SkinBrowserSorted, $Out> {
  _SkinBrowserSortedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<SkinBrowserSorted> $mapper =
      SkinBrowserSortedMapper.ensureInitialized();
  @override
  $R call({SkinSort? sort}) =>
      $apply(FieldCopyWithData({if (sort != null) #sort: sort}));
  @override
  SkinBrowserSorted $make(CopyWithData data) =>
      SkinBrowserSorted(data.get(#sort, or: $value.sort));

  @override
  SkinBrowserSortedCopyWith<$R2, SkinBrowserSorted, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _SkinBrowserSortedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class SkinBrowserDownloadedMapper
    extends ClassMapperBase<SkinBrowserDownloaded> {
  SkinBrowserDownloadedMapper._();

  static SkinBrowserDownloadedMapper? _instance;
  static SkinBrowserDownloadedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = SkinBrowserDownloadedMapper._());
      SkinBrowserEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'SkinBrowserDownloaded';

  static ArchiveSkin _$skin(SkinBrowserDownloaded v) => v.skin;
  static const Field<SkinBrowserDownloaded, ArchiveSkin> _f$skin = Field(
    'skin',
    _$skin,
  );

  @override
  final MappableFields<SkinBrowserDownloaded> fields = const {#skin: _f$skin};

  static SkinBrowserDownloaded _instantiate(DecodingData data) {
    return SkinBrowserDownloaded(data.dec(_f$skin));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin SkinBrowserDownloadedMappable {
  SkinBrowserDownloadedCopyWith<
    SkinBrowserDownloaded,
    SkinBrowserDownloaded,
    SkinBrowserDownloaded
  >
  get copyWith =>
      _SkinBrowserDownloadedCopyWithImpl<
        SkinBrowserDownloaded,
        SkinBrowserDownloaded
      >(this as SkinBrowserDownloaded, $identity, $identity);
  @override
  String toString() {
    return SkinBrowserDownloadedMapper.ensureInitialized().stringifyValue(
      this as SkinBrowserDownloaded,
    );
  }

  @override
  bool operator ==(Object other) {
    return SkinBrowserDownloadedMapper.ensureInitialized().equalsValue(
      this as SkinBrowserDownloaded,
      other,
    );
  }

  @override
  int get hashCode {
    return SkinBrowserDownloadedMapper.ensureInitialized().hashValue(
      this as SkinBrowserDownloaded,
    );
  }
}

extension SkinBrowserDownloadedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, SkinBrowserDownloaded, $Out> {
  SkinBrowserDownloadedCopyWith<$R, SkinBrowserDownloaded, $Out>
  get $asSkinBrowserDownloaded => $base.as(
    (v, t, t2) => _SkinBrowserDownloadedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class SkinBrowserDownloadedCopyWith<
  $R,
  $In extends SkinBrowserDownloaded,
  $Out
>
    implements SkinBrowserEventCopyWith<$R, $In, $Out> {
  @override
  $R call({ArchiveSkin? skin});
  SkinBrowserDownloadedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _SkinBrowserDownloadedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, SkinBrowserDownloaded, $Out>
    implements SkinBrowserDownloadedCopyWith<$R, SkinBrowserDownloaded, $Out> {
  _SkinBrowserDownloadedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<SkinBrowserDownloaded> $mapper =
      SkinBrowserDownloadedMapper.ensureInitialized();
  @override
  $R call({ArchiveSkin? skin}) =>
      $apply(FieldCopyWithData({if (skin != null) #skin: skin}));
  @override
  SkinBrowserDownloaded $make(CopyWithData data) =>
      SkinBrowserDownloaded(data.get(#skin, or: $value.skin));

  @override
  SkinBrowserDownloadedCopyWith<$R2, SkinBrowserDownloaded, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _SkinBrowserDownloadedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class SkinBrowserStateMapper extends ClassMapperBase<SkinBrowserState> {
  SkinBrowserStateMapper._();

  static SkinBrowserStateMapper? _instance;
  static SkinBrowserStateMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = SkinBrowserStateMapper._());
    }
    return _instance!;
  }

  @override
  final String id = 'SkinBrowserState';

  static List<ArchiveSkin> _$skins(SkinBrowserState v) => v.skins;
  static const Field<SkinBrowserState, List<ArchiveSkin>> _f$skins = Field(
    'skins',
    _$skins,
    opt: true,
    def: const [],
  );
  static Set<String> _$installed(SkinBrowserState v) => v.installed;
  static const Field<SkinBrowserState, Set<String>> _f$installed = Field(
    'installed',
    _$installed,
    opt: true,
    def: const {},
  );
  static Set<String> _$installing(SkinBrowserState v) => v.installing;
  static const Field<SkinBrowserState, Set<String>> _f$installing = Field(
    'installing',
    _$installing,
    opt: true,
    def: const {},
  );
  static Map<String, AppError> _$failed(SkinBrowserState v) => v.failed;
  static const Field<SkinBrowserState, Map<String, AppError>> _f$failed = Field(
    'failed',
    _$failed,
    opt: true,
    def: const {},
  );
  static int _$total(SkinBrowserState v) => v.total;
  static const Field<SkinBrowserState, int> _f$total = Field(
    'total',
    _$total,
    opt: true,
    def: 0,
  );
  static int _$next(SkinBrowserState v) => v.next;
  static const Field<SkinBrowserState, int> _f$next = Field(
    'next',
    _$next,
    opt: true,
    def: 0,
  );
  static bool _$loading(SkinBrowserState v) => v.loading;
  static const Field<SkinBrowserState, bool> _f$loading = Field(
    'loading',
    _$loading,
    opt: true,
    def: false,
  );
  static AppError? _$error(SkinBrowserState v) => v.error;
  static const Field<SkinBrowserState, AppError> _f$error = Field(
    'error',
    _$error,
    opt: true,
  );
  static String _$query(SkinBrowserState v) => v.query;
  static const Field<SkinBrowserState, String> _f$query = Field(
    'query',
    _$query,
    opt: true,
    def: "",
  );
  static SkinSort _$sort(SkinBrowserState v) => v.sort;
  static const Field<SkinBrowserState, SkinSort> _f$sort = Field(
    'sort',
    _$sort,
    opt: true,
    def: SkinSort.popular,
  );

  @override
  final MappableFields<SkinBrowserState> fields = const {
    #skins: _f$skins,
    #installed: _f$installed,
    #installing: _f$installing,
    #failed: _f$failed,
    #total: _f$total,
    #next: _f$next,
    #loading: _f$loading,
    #error: _f$error,
    #query: _f$query,
    #sort: _f$sort,
  };

  static SkinBrowserState _instantiate(DecodingData data) {
    return SkinBrowserState(
      skins: data.dec(_f$skins),
      installed: data.dec(_f$installed),
      installing: data.dec(_f$installing),
      failed: data.dec(_f$failed),
      total: data.dec(_f$total),
      next: data.dec(_f$next),
      loading: data.dec(_f$loading),
      error: data.dec(_f$error),
      query: data.dec(_f$query),
      sort: data.dec(_f$sort),
    );
  }

  @override
  final Function instantiate = _instantiate;
}

mixin SkinBrowserStateMappable {
  SkinBrowserStateCopyWith<SkinBrowserState, SkinBrowserState, SkinBrowserState>
  get copyWith =>
      _SkinBrowserStateCopyWithImpl<SkinBrowserState, SkinBrowserState>(
        this as SkinBrowserState,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return SkinBrowserStateMapper.ensureInitialized().stringifyValue(
      this as SkinBrowserState,
    );
  }

  @override
  bool operator ==(Object other) {
    return SkinBrowserStateMapper.ensureInitialized().equalsValue(
      this as SkinBrowserState,
      other,
    );
  }

  @override
  int get hashCode {
    return SkinBrowserStateMapper.ensureInitialized().hashValue(
      this as SkinBrowserState,
    );
  }
}

extension SkinBrowserStateValueCopy<$R, $Out>
    on ObjectCopyWith<$R, SkinBrowserState, $Out> {
  SkinBrowserStateCopyWith<$R, SkinBrowserState, $Out>
  get $asSkinBrowserState =>
      $base.as((v, t, t2) => _SkinBrowserStateCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class SkinBrowserStateCopyWith<$R, $In extends SkinBrowserState, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  ListCopyWith<$R, ArchiveSkin, ObjectCopyWith<$R, ArchiveSkin, ArchiveSkin>>
  get skins;
  MapCopyWith<$R, String, AppError, ObjectCopyWith<$R, AppError, AppError>>
  get failed;
  $R call({
    List<ArchiveSkin>? skins,
    Set<String>? installed,
    Set<String>? installing,
    Map<String, AppError>? failed,
    int? total,
    int? next,
    bool? loading,
    AppError? error,
    String? query,
    SkinSort? sort,
  });
  SkinBrowserStateCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _SkinBrowserStateCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, SkinBrowserState, $Out>
    implements SkinBrowserStateCopyWith<$R, SkinBrowserState, $Out> {
  _SkinBrowserStateCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<SkinBrowserState> $mapper =
      SkinBrowserStateMapper.ensureInitialized();
  @override
  ListCopyWith<$R, ArchiveSkin, ObjectCopyWith<$R, ArchiveSkin, ArchiveSkin>>
  get skins => ListCopyWith(
    $value.skins,
    (v, t) => ObjectCopyWith(v, $identity, t),
    (v) => call(skins: v),
  );
  @override
  MapCopyWith<$R, String, AppError, ObjectCopyWith<$R, AppError, AppError>>
  get failed => MapCopyWith(
    $value.failed,
    (v, t) => ObjectCopyWith(v, $identity, t),
    (v) => call(failed: v),
  );
  @override
  $R call({
    List<ArchiveSkin>? skins,
    Set<String>? installed,
    Set<String>? installing,
    Map<String, AppError>? failed,
    int? total,
    int? next,
    bool? loading,
    Object? error = $none,
    String? query,
    SkinSort? sort,
  }) => $apply(
    FieldCopyWithData({
      if (skins != null) #skins: skins,
      if (installed != null) #installed: installed,
      if (installing != null) #installing: installing,
      if (failed != null) #failed: failed,
      if (total != null) #total: total,
      if (next != null) #next: next,
      if (loading != null) #loading: loading,
      if (error != $none) #error: error,
      if (query != null) #query: query,
      if (sort != null) #sort: sort,
    }),
  );
  @override
  SkinBrowserState $make(CopyWithData data) => SkinBrowserState(
    skins: data.get(#skins, or: $value.skins),
    installed: data.get(#installed, or: $value.installed),
    installing: data.get(#installing, or: $value.installing),
    failed: data.get(#failed, or: $value.failed),
    total: data.get(#total, or: $value.total),
    next: data.get(#next, or: $value.next),
    loading: data.get(#loading, or: $value.loading),
    error: data.get(#error, or: $value.error),
    query: data.get(#query, or: $value.query),
    sort: data.get(#sort, or: $value.sort),
  );

  @override
  SkinBrowserStateCopyWith<$R2, SkinBrowserState, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _SkinBrowserStateCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

