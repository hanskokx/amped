// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
// ignore_for_file: type=lint
// ignore_for_file: invalid_use_of_protected_member
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter

part of 'system_tray_bloc.dart';

class SystemTrayEventMapper extends ClassMapperBase<SystemTrayEvent> {
  SystemTrayEventMapper._();

  static SystemTrayEventMapper? _instance;
  static SystemTrayEventMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = SystemTrayEventMapper._());
      SystemTrayModeChangedMapper.ensureInitialized();
      SystemTrayMiniPlayerChangedMapper.ensureInitialized();
      SystemTrayMissingChangedMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'SystemTrayEvent';

  @override
  final MappableFields<SystemTrayEvent> fields = const {};

  static SystemTrayEvent _instantiate(DecodingData data) {
    throw MapperException.missingConstructor('SystemTrayEvent');
  }

  @override
  final Function instantiate = _instantiate;
}

mixin SystemTrayEventMappable {
  SystemTrayEventCopyWith<SystemTrayEvent, SystemTrayEvent, SystemTrayEvent>
  get copyWith;
}

abstract class SystemTrayEventCopyWith<$R, $In extends SystemTrayEvent, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call();
  SystemTrayEventCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class SystemTrayModeChangedMapper
    extends ClassMapperBase<SystemTrayModeChanged> {
  SystemTrayModeChangedMapper._();

  static SystemTrayModeChangedMapper? _instance;
  static SystemTrayModeChangedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = SystemTrayModeChangedMapper._());
      SystemTrayEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'SystemTrayModeChanged';

  static TrayMode _$mode(SystemTrayModeChanged v) => v.mode;
  static const Field<SystemTrayModeChanged, TrayMode> _f$mode = Field(
    'mode',
    _$mode,
  );

  @override
  final MappableFields<SystemTrayModeChanged> fields = const {#mode: _f$mode};

  static SystemTrayModeChanged _instantiate(DecodingData data) {
    return SystemTrayModeChanged(data.dec(_f$mode));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin SystemTrayModeChangedMappable {
  SystemTrayModeChangedCopyWith<
    SystemTrayModeChanged,
    SystemTrayModeChanged,
    SystemTrayModeChanged
  >
  get copyWith =>
      _SystemTrayModeChangedCopyWithImpl<
        SystemTrayModeChanged,
        SystemTrayModeChanged
      >(this as SystemTrayModeChanged, $identity, $identity);
  @override
  String toString() {
    return SystemTrayModeChangedMapper.ensureInitialized().stringifyValue(
      this as SystemTrayModeChanged,
    );
  }

  @override
  bool operator ==(Object other) {
    return SystemTrayModeChangedMapper.ensureInitialized().equalsValue(
      this as SystemTrayModeChanged,
      other,
    );
  }

  @override
  int get hashCode {
    return SystemTrayModeChangedMapper.ensureInitialized().hashValue(
      this as SystemTrayModeChanged,
    );
  }
}

extension SystemTrayModeChangedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, SystemTrayModeChanged, $Out> {
  SystemTrayModeChangedCopyWith<$R, SystemTrayModeChanged, $Out>
  get $asSystemTrayModeChanged => $base.as(
    (v, t, t2) => _SystemTrayModeChangedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class SystemTrayModeChangedCopyWith<
  $R,
  $In extends SystemTrayModeChanged,
  $Out
>
    implements SystemTrayEventCopyWith<$R, $In, $Out> {
  @override
  $R call({TrayMode? mode});
  SystemTrayModeChangedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _SystemTrayModeChangedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, SystemTrayModeChanged, $Out>
    implements SystemTrayModeChangedCopyWith<$R, SystemTrayModeChanged, $Out> {
  _SystemTrayModeChangedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<SystemTrayModeChanged> $mapper =
      SystemTrayModeChangedMapper.ensureInitialized();
  @override
  $R call({TrayMode? mode}) =>
      $apply(FieldCopyWithData({if (mode != null) #mode: mode}));
  @override
  SystemTrayModeChanged $make(CopyWithData data) =>
      SystemTrayModeChanged(data.get(#mode, or: $value.mode));

  @override
  SystemTrayModeChangedCopyWith<$R2, SystemTrayModeChanged, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _SystemTrayModeChangedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class SystemTrayMiniPlayerChangedMapper
    extends ClassMapperBase<SystemTrayMiniPlayerChanged> {
  SystemTrayMiniPlayerChangedMapper._();

  static SystemTrayMiniPlayerChangedMapper? _instance;
  static SystemTrayMiniPlayerChangedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = SystemTrayMiniPlayerChangedMapper._(),
      );
      SystemTrayEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'SystemTrayMiniPlayerChanged';

  static TrayMiniPlayerPrefs _$miniPlayer(SystemTrayMiniPlayerChanged v) =>
      v.miniPlayer;
  static const Field<SystemTrayMiniPlayerChanged, TrayMiniPlayerPrefs>
  _f$miniPlayer = Field('miniPlayer', _$miniPlayer);

  @override
  final MappableFields<SystemTrayMiniPlayerChanged> fields = const {
    #miniPlayer: _f$miniPlayer,
  };

  static SystemTrayMiniPlayerChanged _instantiate(DecodingData data) {
    return SystemTrayMiniPlayerChanged(data.dec(_f$miniPlayer));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin SystemTrayMiniPlayerChangedMappable {
  SystemTrayMiniPlayerChangedCopyWith<
    SystemTrayMiniPlayerChanged,
    SystemTrayMiniPlayerChanged,
    SystemTrayMiniPlayerChanged
  >
  get copyWith =>
      _SystemTrayMiniPlayerChangedCopyWithImpl<
        SystemTrayMiniPlayerChanged,
        SystemTrayMiniPlayerChanged
      >(this as SystemTrayMiniPlayerChanged, $identity, $identity);
  @override
  String toString() {
    return SystemTrayMiniPlayerChangedMapper.ensureInitialized().stringifyValue(
      this as SystemTrayMiniPlayerChanged,
    );
  }

  @override
  bool operator ==(Object other) {
    return SystemTrayMiniPlayerChangedMapper.ensureInitialized().equalsValue(
      this as SystemTrayMiniPlayerChanged,
      other,
    );
  }

  @override
  int get hashCode {
    return SystemTrayMiniPlayerChangedMapper.ensureInitialized().hashValue(
      this as SystemTrayMiniPlayerChanged,
    );
  }
}

extension SystemTrayMiniPlayerChangedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, SystemTrayMiniPlayerChanged, $Out> {
  SystemTrayMiniPlayerChangedCopyWith<$R, SystemTrayMiniPlayerChanged, $Out>
  get $asSystemTrayMiniPlayerChanged => $base.as(
    (v, t, t2) => _SystemTrayMiniPlayerChangedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class SystemTrayMiniPlayerChangedCopyWith<
  $R,
  $In extends SystemTrayMiniPlayerChanged,
  $Out
>
    implements SystemTrayEventCopyWith<$R, $In, $Out> {
  @override
  $R call({TrayMiniPlayerPrefs? miniPlayer});
  SystemTrayMiniPlayerChangedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _SystemTrayMiniPlayerChangedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, SystemTrayMiniPlayerChanged, $Out>
    implements
        SystemTrayMiniPlayerChangedCopyWith<
          $R,
          SystemTrayMiniPlayerChanged,
          $Out
        > {
  _SystemTrayMiniPlayerChangedCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<SystemTrayMiniPlayerChanged> $mapper =
      SystemTrayMiniPlayerChangedMapper.ensureInitialized();
  @override
  $R call({TrayMiniPlayerPrefs? miniPlayer}) => $apply(
    FieldCopyWithData({if (miniPlayer != null) #miniPlayer: miniPlayer}),
  );
  @override
  SystemTrayMiniPlayerChanged $make(CopyWithData data) =>
      SystemTrayMiniPlayerChanged(data.get(#miniPlayer, or: $value.miniPlayer));

  @override
  SystemTrayMiniPlayerChangedCopyWith<$R2, SystemTrayMiniPlayerChanged, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _SystemTrayMiniPlayerChangedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class SystemTrayMissingChangedMapper
    extends ClassMapperBase<SystemTrayMissingChanged> {
  SystemTrayMissingChangedMapper._();

  static SystemTrayMissingChangedMapper? _instance;
  static SystemTrayMissingChangedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = SystemTrayMissingChangedMapper._(),
      );
      SystemTrayEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'SystemTrayMissingChanged';

  static bool _$missing(SystemTrayMissingChanged v) => v.missing;
  static const Field<SystemTrayMissingChanged, bool> _f$missing = Field(
    'missing',
    _$missing,
  );

  @override
  final MappableFields<SystemTrayMissingChanged> fields = const {
    #missing: _f$missing,
  };

  static SystemTrayMissingChanged _instantiate(DecodingData data) {
    return SystemTrayMissingChanged(missing: data.dec(_f$missing));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin SystemTrayMissingChangedMappable {
  SystemTrayMissingChangedCopyWith<
    SystemTrayMissingChanged,
    SystemTrayMissingChanged,
    SystemTrayMissingChanged
  >
  get copyWith =>
      _SystemTrayMissingChangedCopyWithImpl<
        SystemTrayMissingChanged,
        SystemTrayMissingChanged
      >(this as SystemTrayMissingChanged, $identity, $identity);
  @override
  String toString() {
    return SystemTrayMissingChangedMapper.ensureInitialized().stringifyValue(
      this as SystemTrayMissingChanged,
    );
  }

  @override
  bool operator ==(Object other) {
    return SystemTrayMissingChangedMapper.ensureInitialized().equalsValue(
      this as SystemTrayMissingChanged,
      other,
    );
  }

  @override
  int get hashCode {
    return SystemTrayMissingChangedMapper.ensureInitialized().hashValue(
      this as SystemTrayMissingChanged,
    );
  }
}

extension SystemTrayMissingChangedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, SystemTrayMissingChanged, $Out> {
  SystemTrayMissingChangedCopyWith<$R, SystemTrayMissingChanged, $Out>
  get $asSystemTrayMissingChanged => $base.as(
    (v, t, t2) => _SystemTrayMissingChangedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class SystemTrayMissingChangedCopyWith<
  $R,
  $In extends SystemTrayMissingChanged,
  $Out
>
    implements SystemTrayEventCopyWith<$R, $In, $Out> {
  @override
  $R call({bool? missing});
  SystemTrayMissingChangedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _SystemTrayMissingChangedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, SystemTrayMissingChanged, $Out>
    implements
        SystemTrayMissingChangedCopyWith<$R, SystemTrayMissingChanged, $Out> {
  _SystemTrayMissingChangedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<SystemTrayMissingChanged> $mapper =
      SystemTrayMissingChangedMapper.ensureInitialized();
  @override
  $R call({bool? missing}) =>
      $apply(FieldCopyWithData({if (missing != null) #missing: missing}));
  @override
  SystemTrayMissingChanged $make(CopyWithData data) =>
      SystemTrayMissingChanged(missing: data.get(#missing, or: $value.missing));

  @override
  SystemTrayMissingChangedCopyWith<$R2, SystemTrayMissingChanged, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _SystemTrayMissingChangedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class SystemTrayStateMapper extends ClassMapperBase<SystemTrayState> {
  SystemTrayStateMapper._();

  static SystemTrayStateMapper? _instance;
  static SystemTrayStateMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = SystemTrayStateMapper._());
    }
    return _instance!;
  }

  @override
  final String id = 'SystemTrayState';

  static TrayMode _$mode(SystemTrayState v) => v.mode;
  static const Field<SystemTrayState, TrayMode> _f$mode = Field(
    'mode',
    _$mode,
    opt: true,
    def: TrayMode.keepDock,
  );
  static TrayMiniPlayerPrefs _$miniPlayer(SystemTrayState v) => v.miniPlayer;
  static const Field<SystemTrayState, TrayMiniPlayerPrefs> _f$miniPlayer =
      Field(
        'miniPlayer',
        _$miniPlayer,
        opt: true,
        def: const TrayMiniPlayerPrefs(),
      );
  static bool _$missing(SystemTrayState v) => v.missing;
  static const Field<SystemTrayState, bool> _f$missing = Field(
    'missing',
    _$missing,
    opt: true,
    def: false,
  );

  @override
  final MappableFields<SystemTrayState> fields = const {
    #mode: _f$mode,
    #miniPlayer: _f$miniPlayer,
    #missing: _f$missing,
  };

  static SystemTrayState _instantiate(DecodingData data) {
    return SystemTrayState(
      mode: data.dec(_f$mode),
      miniPlayer: data.dec(_f$miniPlayer),
      missing: data.dec(_f$missing),
    );
  }

  @override
  final Function instantiate = _instantiate;
}

mixin SystemTrayStateMappable {
  SystemTrayStateCopyWith<SystemTrayState, SystemTrayState, SystemTrayState>
  get copyWith =>
      _SystemTrayStateCopyWithImpl<SystemTrayState, SystemTrayState>(
        this as SystemTrayState,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return SystemTrayStateMapper.ensureInitialized().stringifyValue(
      this as SystemTrayState,
    );
  }

  @override
  bool operator ==(Object other) {
    return SystemTrayStateMapper.ensureInitialized().equalsValue(
      this as SystemTrayState,
      other,
    );
  }

  @override
  int get hashCode {
    return SystemTrayStateMapper.ensureInitialized().hashValue(
      this as SystemTrayState,
    );
  }
}

extension SystemTrayStateValueCopy<$R, $Out>
    on ObjectCopyWith<$R, SystemTrayState, $Out> {
  SystemTrayStateCopyWith<$R, SystemTrayState, $Out> get $asSystemTrayState =>
      $base.as((v, t, t2) => _SystemTrayStateCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class SystemTrayStateCopyWith<$R, $In extends SystemTrayState, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call({TrayMode? mode, TrayMiniPlayerPrefs? miniPlayer, bool? missing});
  SystemTrayStateCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _SystemTrayStateCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, SystemTrayState, $Out>
    implements SystemTrayStateCopyWith<$R, SystemTrayState, $Out> {
  _SystemTrayStateCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<SystemTrayState> $mapper =
      SystemTrayStateMapper.ensureInitialized();
  @override
  $R call({TrayMode? mode, TrayMiniPlayerPrefs? miniPlayer, bool? missing}) =>
      $apply(
        FieldCopyWithData({
          if (mode != null) #mode: mode,
          if (miniPlayer != null) #miniPlayer: miniPlayer,
          if (missing != null) #missing: missing,
        }),
      );
  @override
  SystemTrayState $make(CopyWithData data) => SystemTrayState(
    mode: data.get(#mode, or: $value.mode),
    miniPlayer: data.get(#miniPlayer, or: $value.miniPlayer),
    missing: data.get(#missing, or: $value.missing),
  );

  @override
  SystemTrayStateCopyWith<$R2, SystemTrayState, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _SystemTrayStateCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

