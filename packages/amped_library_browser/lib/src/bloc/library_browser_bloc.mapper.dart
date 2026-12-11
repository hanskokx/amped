// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
// ignore_for_file: type=lint
// ignore_for_file: invalid_use_of_protected_member
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter

part of 'library_browser_bloc.dart';

class LibraryBrowserEventMapper extends ClassMapperBase<LibraryBrowserEvent> {
  LibraryBrowserEventMapper._();

  static LibraryBrowserEventMapper? _instance;
  static LibraryBrowserEventMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = LibraryBrowserEventMapper._());
      LibraryBrowserStartedMapper.ensureInitialized();
      LibraryBrowserSettingsChangedMapper.ensureInitialized();
      LibraryBrowserPreferencesChangedMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'LibraryBrowserEvent';

  @override
  final MappableFields<LibraryBrowserEvent> fields = const {};

  static LibraryBrowserEvent _instantiate(DecodingData data) {
    throw MapperException.missingConstructor('LibraryBrowserEvent');
  }

  @override
  final Function instantiate = _instantiate;
}

mixin LibraryBrowserEventMappable {
  LibraryBrowserEventCopyWith<
    LibraryBrowserEvent,
    LibraryBrowserEvent,
    LibraryBrowserEvent
  >
  get copyWith;
}

abstract class LibraryBrowserEventCopyWith<
  $R,
  $In extends LibraryBrowserEvent,
  $Out
>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call();
  LibraryBrowserEventCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class LibraryBrowserStartedMapper
    extends ClassMapperBase<LibraryBrowserStarted> {
  LibraryBrowserStartedMapper._();

  static LibraryBrowserStartedMapper? _instance;
  static LibraryBrowserStartedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = LibraryBrowserStartedMapper._());
      LibraryBrowserEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'LibraryBrowserStarted';

  @override
  final MappableFields<LibraryBrowserStarted> fields = const {};

  static LibraryBrowserStarted _instantiate(DecodingData data) {
    return LibraryBrowserStarted();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin LibraryBrowserStartedMappable {
  LibraryBrowserStartedCopyWith<
    LibraryBrowserStarted,
    LibraryBrowserStarted,
    LibraryBrowserStarted
  >
  get copyWith =>
      _LibraryBrowserStartedCopyWithImpl<
        LibraryBrowserStarted,
        LibraryBrowserStarted
      >(this as LibraryBrowserStarted, $identity, $identity);
  @override
  String toString() {
    return LibraryBrowserStartedMapper.ensureInitialized().stringifyValue(
      this as LibraryBrowserStarted,
    );
  }

  @override
  bool operator ==(Object other) {
    return LibraryBrowserStartedMapper.ensureInitialized().equalsValue(
      this as LibraryBrowserStarted,
      other,
    );
  }

  @override
  int get hashCode {
    return LibraryBrowserStartedMapper.ensureInitialized().hashValue(
      this as LibraryBrowserStarted,
    );
  }
}

extension LibraryBrowserStartedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, LibraryBrowserStarted, $Out> {
  LibraryBrowserStartedCopyWith<$R, LibraryBrowserStarted, $Out>
  get $asLibraryBrowserStarted => $base.as(
    (v, t, t2) => _LibraryBrowserStartedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class LibraryBrowserStartedCopyWith<
  $R,
  $In extends LibraryBrowserStarted,
  $Out
>
    implements LibraryBrowserEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  LibraryBrowserStartedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _LibraryBrowserStartedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, LibraryBrowserStarted, $Out>
    implements LibraryBrowserStartedCopyWith<$R, LibraryBrowserStarted, $Out> {
  _LibraryBrowserStartedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<LibraryBrowserStarted> $mapper =
      LibraryBrowserStartedMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  LibraryBrowserStarted $make(CopyWithData data) => LibraryBrowserStarted();

  @override
  LibraryBrowserStartedCopyWith<$R2, LibraryBrowserStarted, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _LibraryBrowserStartedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class LibraryBrowserSettingsChangedMapper
    extends ClassMapperBase<LibraryBrowserSettingsChanged> {
  LibraryBrowserSettingsChangedMapper._();

  static LibraryBrowserSettingsChangedMapper? _instance;
  static LibraryBrowserSettingsChangedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = LibraryBrowserSettingsChangedMapper._(),
      );
      LibraryBrowserEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'LibraryBrowserSettingsChanged';

  static LibraryViewSettings _$settings(LibraryBrowserSettingsChanged v) =>
      v.settings;
  static const Field<LibraryBrowserSettingsChanged, LibraryViewSettings>
  _f$settings = Field('settings', _$settings);

  @override
  final MappableFields<LibraryBrowserSettingsChanged> fields = const {
    #settings: _f$settings,
  };

  static LibraryBrowserSettingsChanged _instantiate(DecodingData data) {
    return LibraryBrowserSettingsChanged(data.dec(_f$settings));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin LibraryBrowserSettingsChangedMappable {
  LibraryBrowserSettingsChangedCopyWith<
    LibraryBrowserSettingsChanged,
    LibraryBrowserSettingsChanged,
    LibraryBrowserSettingsChanged
  >
  get copyWith =>
      _LibraryBrowserSettingsChangedCopyWithImpl<
        LibraryBrowserSettingsChanged,
        LibraryBrowserSettingsChanged
      >(this as LibraryBrowserSettingsChanged, $identity, $identity);
  @override
  String toString() {
    return LibraryBrowserSettingsChangedMapper.ensureInitialized()
        .stringifyValue(this as LibraryBrowserSettingsChanged);
  }

  @override
  bool operator ==(Object other) {
    return LibraryBrowserSettingsChangedMapper.ensureInitialized().equalsValue(
      this as LibraryBrowserSettingsChanged,
      other,
    );
  }

  @override
  int get hashCode {
    return LibraryBrowserSettingsChangedMapper.ensureInitialized().hashValue(
      this as LibraryBrowserSettingsChanged,
    );
  }
}

extension LibraryBrowserSettingsChangedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, LibraryBrowserSettingsChanged, $Out> {
  LibraryBrowserSettingsChangedCopyWith<$R, LibraryBrowserSettingsChanged, $Out>
  get $asLibraryBrowserSettingsChanged => $base.as(
    (v, t, t2) =>
        _LibraryBrowserSettingsChangedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class LibraryBrowserSettingsChangedCopyWith<
  $R,
  $In extends LibraryBrowserSettingsChanged,
  $Out
>
    implements LibraryBrowserEventCopyWith<$R, $In, $Out> {
  @override
  $R call({LibraryViewSettings? settings});
  LibraryBrowserSettingsChangedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _LibraryBrowserSettingsChangedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, LibraryBrowserSettingsChanged, $Out>
    implements
        LibraryBrowserSettingsChangedCopyWith<
          $R,
          LibraryBrowserSettingsChanged,
          $Out
        > {
  _LibraryBrowserSettingsChangedCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<LibraryBrowserSettingsChanged> $mapper =
      LibraryBrowserSettingsChangedMapper.ensureInitialized();
  @override
  $R call({LibraryViewSettings? settings}) =>
      $apply(FieldCopyWithData({if (settings != null) #settings: settings}));
  @override
  LibraryBrowserSettingsChanged $make(CopyWithData data) =>
      LibraryBrowserSettingsChanged(data.get(#settings, or: $value.settings));

  @override
  LibraryBrowserSettingsChangedCopyWith<
    $R2,
    LibraryBrowserSettingsChanged,
    $Out2
  >
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _LibraryBrowserSettingsChangedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class LibraryBrowserPreferencesChangedMapper
    extends ClassMapperBase<LibraryBrowserPreferencesChanged> {
  LibraryBrowserPreferencesChangedMapper._();

  static LibraryBrowserPreferencesChangedMapper? _instance;
  static LibraryBrowserPreferencesChangedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = LibraryBrowserPreferencesChangedMapper._(),
      );
      LibraryBrowserEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'LibraryBrowserPreferencesChanged';

  static LibraryViewSettings _$settings(LibraryBrowserPreferencesChanged v) =>
      v.settings;
  static const Field<LibraryBrowserPreferencesChanged, LibraryViewSettings>
  _f$settings = Field('settings', _$settings);

  @override
  final MappableFields<LibraryBrowserPreferencesChanged> fields = const {
    #settings: _f$settings,
  };

  static LibraryBrowserPreferencesChanged _instantiate(DecodingData data) {
    return LibraryBrowserPreferencesChanged(data.dec(_f$settings));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin LibraryBrowserPreferencesChangedMappable {
  LibraryBrowserPreferencesChangedCopyWith<
    LibraryBrowserPreferencesChanged,
    LibraryBrowserPreferencesChanged,
    LibraryBrowserPreferencesChanged
  >
  get copyWith =>
      _LibraryBrowserPreferencesChangedCopyWithImpl<
        LibraryBrowserPreferencesChanged,
        LibraryBrowserPreferencesChanged
      >(this as LibraryBrowserPreferencesChanged, $identity, $identity);
  @override
  String toString() {
    return LibraryBrowserPreferencesChangedMapper.ensureInitialized()
        .stringifyValue(this as LibraryBrowserPreferencesChanged);
  }

  @override
  bool operator ==(Object other) {
    return LibraryBrowserPreferencesChangedMapper.ensureInitialized()
        .equalsValue(this as LibraryBrowserPreferencesChanged, other);
  }

  @override
  int get hashCode {
    return LibraryBrowserPreferencesChangedMapper.ensureInitialized().hashValue(
      this as LibraryBrowserPreferencesChanged,
    );
  }
}

extension LibraryBrowserPreferencesChangedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, LibraryBrowserPreferencesChanged, $Out> {
  LibraryBrowserPreferencesChangedCopyWith<
    $R,
    LibraryBrowserPreferencesChanged,
    $Out
  >
  get $asLibraryBrowserPreferencesChanged => $base.as(
    (v, t, t2) =>
        _LibraryBrowserPreferencesChangedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class LibraryBrowserPreferencesChangedCopyWith<
  $R,
  $In extends LibraryBrowserPreferencesChanged,
  $Out
>
    implements LibraryBrowserEventCopyWith<$R, $In, $Out> {
  @override
  $R call({LibraryViewSettings? settings});
  LibraryBrowserPreferencesChangedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _LibraryBrowserPreferencesChangedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, LibraryBrowserPreferencesChanged, $Out>
    implements
        LibraryBrowserPreferencesChangedCopyWith<
          $R,
          LibraryBrowserPreferencesChanged,
          $Out
        > {
  _LibraryBrowserPreferencesChangedCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<LibraryBrowserPreferencesChanged> $mapper =
      LibraryBrowserPreferencesChangedMapper.ensureInitialized();
  @override
  $R call({LibraryViewSettings? settings}) =>
      $apply(FieldCopyWithData({if (settings != null) #settings: settings}));
  @override
  LibraryBrowserPreferencesChanged $make(CopyWithData data) =>
      LibraryBrowserPreferencesChanged(
        data.get(#settings, or: $value.settings),
      );

  @override
  LibraryBrowserPreferencesChangedCopyWith<
    $R2,
    LibraryBrowserPreferencesChanged,
    $Out2
  >
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _LibraryBrowserPreferencesChangedCopyWithImpl<$R2, $Out2>(
        $value,
        $cast,
        t,
      );
}

class LibraryBrowserStateMapper extends ClassMapperBase<LibraryBrowserState> {
  LibraryBrowserStateMapper._();

  static LibraryBrowserStateMapper? _instance;
  static LibraryBrowserStateMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = LibraryBrowserStateMapper._());
    }
    return _instance!;
  }

  @override
  final String id = 'LibraryBrowserState';

  static LibraryViewSettings _$settings(LibraryBrowserState v) => v.settings;
  static const Field<LibraryBrowserState, LibraryViewSettings> _f$settings =
      Field(
        'settings',
        _$settings,
        opt: true,
        def: const LibraryViewSettings(),
      );
  static bool _$saved(LibraryBrowserState v) => v.saved;
  static const Field<LibraryBrowserState, bool> _f$saved = Field(
    'saved',
    _$saved,
    opt: true,
    def: false,
  );
  static bool _$read(LibraryBrowserState v) => v.read;
  static const Field<LibraryBrowserState, bool> _f$read = Field(
    'read',
    _$read,
    opt: true,
    def: false,
  );
  static int _$preferencesRevision(LibraryBrowserState v) =>
      v.preferencesRevision;
  static const Field<LibraryBrowserState, int> _f$preferencesRevision = Field(
    'preferencesRevision',
    _$preferencesRevision,
    opt: true,
    def: 0,
  );

  @override
  final MappableFields<LibraryBrowserState> fields = const {
    #settings: _f$settings,
    #saved: _f$saved,
    #read: _f$read,
    #preferencesRevision: _f$preferencesRevision,
  };

  static LibraryBrowserState _instantiate(DecodingData data) {
    return LibraryBrowserState(
      settings: data.dec(_f$settings),
      saved: data.dec(_f$saved),
      read: data.dec(_f$read),
      preferencesRevision: data.dec(_f$preferencesRevision),
    );
  }

  @override
  final Function instantiate = _instantiate;
}

mixin LibraryBrowserStateMappable {
  LibraryBrowserStateCopyWith<
    LibraryBrowserState,
    LibraryBrowserState,
    LibraryBrowserState
  >
  get copyWith =>
      _LibraryBrowserStateCopyWithImpl<
        LibraryBrowserState,
        LibraryBrowserState
      >(this as LibraryBrowserState, $identity, $identity);
  @override
  String toString() {
    return LibraryBrowserStateMapper.ensureInitialized().stringifyValue(
      this as LibraryBrowserState,
    );
  }

  @override
  bool operator ==(Object other) {
    return LibraryBrowserStateMapper.ensureInitialized().equalsValue(
      this as LibraryBrowserState,
      other,
    );
  }

  @override
  int get hashCode {
    return LibraryBrowserStateMapper.ensureInitialized().hashValue(
      this as LibraryBrowserState,
    );
  }
}

extension LibraryBrowserStateValueCopy<$R, $Out>
    on ObjectCopyWith<$R, LibraryBrowserState, $Out> {
  LibraryBrowserStateCopyWith<$R, LibraryBrowserState, $Out>
  get $asLibraryBrowserState => $base.as(
    (v, t, t2) => _LibraryBrowserStateCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class LibraryBrowserStateCopyWith<
  $R,
  $In extends LibraryBrowserState,
  $Out
>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call({
    LibraryViewSettings? settings,
    bool? saved,
    bool? read,
    int? preferencesRevision,
  });
  LibraryBrowserStateCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _LibraryBrowserStateCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, LibraryBrowserState, $Out>
    implements LibraryBrowserStateCopyWith<$R, LibraryBrowserState, $Out> {
  _LibraryBrowserStateCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<LibraryBrowserState> $mapper =
      LibraryBrowserStateMapper.ensureInitialized();
  @override
  $R call({
    LibraryViewSettings? settings,
    bool? saved,
    bool? read,
    int? preferencesRevision,
  }) => $apply(
    FieldCopyWithData({
      if (settings != null) #settings: settings,
      if (saved != null) #saved: saved,
      if (read != null) #read: read,
      if (preferencesRevision != null)
        #preferencesRevision: preferencesRevision,
    }),
  );
  @override
  LibraryBrowserState $make(CopyWithData data) => LibraryBrowserState(
    settings: data.get(#settings, or: $value.settings),
    saved: data.get(#saved, or: $value.saved),
    read: data.get(#read, or: $value.read),
    preferencesRevision: data.get(
      #preferencesRevision,
      or: $value.preferencesRevision,
    ),
  );

  @override
  LibraryBrowserStateCopyWith<$R2, LibraryBrowserState, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _LibraryBrowserStateCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

