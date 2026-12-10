// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
// ignore_for_file: type=lint
// ignore_for_file: invalid_use_of_protected_member
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter

part of 'updates_bloc.dart';

class UpdateModeMapper extends EnumMapper<UpdateMode> {
  UpdateModeMapper._();

  static UpdateModeMapper? _instance;
  static UpdateModeMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = UpdateModeMapper._());
    }
    return _instance!;
  }

  static UpdateMode fromValue(dynamic value) {
    ensureInitialized();
    return MapperContainer.globals.fromValue(value);
  }

  @override
  UpdateMode decode(dynamic value) {
    switch (value) {
      case r'automatic':
        return UpdateMode.automatic;
      case r'notify':
        return UpdateMode.notify;
      case r'off':
        return UpdateMode.off;
      default:
        throw MapperException.unknownEnumValue(value);
    }
  }

  @override
  dynamic encode(UpdateMode self) {
    switch (self) {
      case UpdateMode.automatic:
        return r'automatic';
      case UpdateMode.notify:
        return r'notify';
      case UpdateMode.off:
        return r'off';
    }
  }
}

extension UpdateModeMapperExtension on UpdateMode {
  String toValue() {
    UpdateModeMapper.ensureInitialized();
    return MapperContainer.globals.toValue<UpdateMode>(this) as String;
  }
}

class UpdateDownloadMapper extends EnumMapper<UpdateDownload> {
  UpdateDownloadMapper._();

  static UpdateDownloadMapper? _instance;
  static UpdateDownloadMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = UpdateDownloadMapper._());
    }
    return _instance!;
  }

  static UpdateDownload fromValue(dynamic value) {
    ensureInitialized();
    return MapperContainer.globals.fromValue(value);
  }

  @override
  UpdateDownload decode(dynamic value) {
    switch (value) {
      case r'none':
        return UpdateDownload.none;
      case r'running':
        return UpdateDownload.running;
      case r'done':
        return UpdateDownload.done;
      case r'failed':
        return UpdateDownload.failed;
      default:
        throw MapperException.unknownEnumValue(value);
    }
  }

  @override
  dynamic encode(UpdateDownload self) {
    switch (self) {
      case UpdateDownload.none:
        return r'none';
      case UpdateDownload.running:
        return r'running';
      case UpdateDownload.done:
        return r'done';
      case UpdateDownload.failed:
        return r'failed';
    }
  }
}

extension UpdateDownloadMapperExtension on UpdateDownload {
  String toValue() {
    UpdateDownloadMapper.ensureInitialized();
    return MapperContainer.globals.toValue<UpdateDownload>(this) as String;
  }
}

class UpdatesEventMapper extends ClassMapperBase<UpdatesEvent> {
  UpdatesEventMapper._();

  static UpdatesEventMapper? _instance;
  static UpdatesEventMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = UpdatesEventMapper._());
      UpdatesStartedMapper.ensureInitialized();
      UpdatesModeChangedMapper.ensureInitialized();
      UpdatesReleaseFoundMapper.ensureInitialized();
      UpdatesFetchRequestedMapper.ensureInitialized();
      UpdatesOpenRequestedMapper.ensureInitialized();
      UpdatesInstallRequestedMapper.ensureInitialized();
      UpdatesWebsiteRequestedMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'UpdatesEvent';

  @override
  final MappableFields<UpdatesEvent> fields = const {};

  static UpdatesEvent _instantiate(DecodingData data) {
    throw MapperException.missingConstructor('UpdatesEvent');
  }

  @override
  final Function instantiate = _instantiate;
}

mixin UpdatesEventMappable {
  UpdatesEventCopyWith<UpdatesEvent, UpdatesEvent, UpdatesEvent> get copyWith;
}

abstract class UpdatesEventCopyWith<$R, $In extends UpdatesEvent, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call();
  UpdatesEventCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(Then<$Out2, $R2> t);
}

class UpdatesStartedMapper extends ClassMapperBase<UpdatesStarted> {
  UpdatesStartedMapper._();

  static UpdatesStartedMapper? _instance;
  static UpdatesStartedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = UpdatesStartedMapper._());
      UpdatesEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'UpdatesStarted';

  @override
  final MappableFields<UpdatesStarted> fields = const {};

  static UpdatesStarted _instantiate(DecodingData data) {
    return UpdatesStarted();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin UpdatesStartedMappable {
  UpdatesStartedCopyWith<UpdatesStarted, UpdatesStarted, UpdatesStarted>
  get copyWith => _UpdatesStartedCopyWithImpl<UpdatesStarted, UpdatesStarted>(
    this as UpdatesStarted,
    $identity,
    $identity,
  );
  @override
  String toString() {
    return UpdatesStartedMapper.ensureInitialized().stringifyValue(
      this as UpdatesStarted,
    );
  }

  @override
  bool operator ==(Object other) {
    return UpdatesStartedMapper.ensureInitialized().equalsValue(
      this as UpdatesStarted,
      other,
    );
  }

  @override
  int get hashCode {
    return UpdatesStartedMapper.ensureInitialized().hashValue(
      this as UpdatesStarted,
    );
  }
}

extension UpdatesStartedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, UpdatesStarted, $Out> {
  UpdatesStartedCopyWith<$R, UpdatesStarted, $Out> get $asUpdatesStarted =>
      $base.as((v, t, t2) => _UpdatesStartedCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class UpdatesStartedCopyWith<$R, $In extends UpdatesStarted, $Out>
    implements UpdatesEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  UpdatesStartedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _UpdatesStartedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, UpdatesStarted, $Out>
    implements UpdatesStartedCopyWith<$R, UpdatesStarted, $Out> {
  _UpdatesStartedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<UpdatesStarted> $mapper =
      UpdatesStartedMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  UpdatesStarted $make(CopyWithData data) => UpdatesStarted();

  @override
  UpdatesStartedCopyWith<$R2, UpdatesStarted, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _UpdatesStartedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class UpdatesModeChangedMapper extends ClassMapperBase<UpdatesModeChanged> {
  UpdatesModeChangedMapper._();

  static UpdatesModeChangedMapper? _instance;
  static UpdatesModeChangedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = UpdatesModeChangedMapper._());
      UpdatesEventMapper.ensureInitialized();
      UpdateModeMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'UpdatesModeChanged';

  static UpdateMode _$mode(UpdatesModeChanged v) => v.mode;
  static const Field<UpdatesModeChanged, UpdateMode> _f$mode = Field(
    'mode',
    _$mode,
  );

  @override
  final MappableFields<UpdatesModeChanged> fields = const {#mode: _f$mode};

  static UpdatesModeChanged _instantiate(DecodingData data) {
    return UpdatesModeChanged(data.dec(_f$mode));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin UpdatesModeChangedMappable {
  UpdatesModeChangedCopyWith<
    UpdatesModeChanged,
    UpdatesModeChanged,
    UpdatesModeChanged
  >
  get copyWith =>
      _UpdatesModeChangedCopyWithImpl<UpdatesModeChanged, UpdatesModeChanged>(
        this as UpdatesModeChanged,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return UpdatesModeChangedMapper.ensureInitialized().stringifyValue(
      this as UpdatesModeChanged,
    );
  }

  @override
  bool operator ==(Object other) {
    return UpdatesModeChangedMapper.ensureInitialized().equalsValue(
      this as UpdatesModeChanged,
      other,
    );
  }

  @override
  int get hashCode {
    return UpdatesModeChangedMapper.ensureInitialized().hashValue(
      this as UpdatesModeChanged,
    );
  }
}

extension UpdatesModeChangedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, UpdatesModeChanged, $Out> {
  UpdatesModeChangedCopyWith<$R, UpdatesModeChanged, $Out>
  get $asUpdatesModeChanged => $base.as(
    (v, t, t2) => _UpdatesModeChangedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class UpdatesModeChangedCopyWith<
  $R,
  $In extends UpdatesModeChanged,
  $Out
>
    implements UpdatesEventCopyWith<$R, $In, $Out> {
  @override
  $R call({UpdateMode? mode});
  UpdatesModeChangedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _UpdatesModeChangedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, UpdatesModeChanged, $Out>
    implements UpdatesModeChangedCopyWith<$R, UpdatesModeChanged, $Out> {
  _UpdatesModeChangedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<UpdatesModeChanged> $mapper =
      UpdatesModeChangedMapper.ensureInitialized();
  @override
  $R call({UpdateMode? mode}) =>
      $apply(FieldCopyWithData({if (mode != null) #mode: mode}));
  @override
  UpdatesModeChanged $make(CopyWithData data) =>
      UpdatesModeChanged(data.get(#mode, or: $value.mode));

  @override
  UpdatesModeChangedCopyWith<$R2, UpdatesModeChanged, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _UpdatesModeChangedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class UpdatesReleaseFoundMapper extends ClassMapperBase<UpdatesReleaseFound> {
  UpdatesReleaseFoundMapper._();

  static UpdatesReleaseFoundMapper? _instance;
  static UpdatesReleaseFoundMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = UpdatesReleaseFoundMapper._());
      UpdatesEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'UpdatesReleaseFound';

  static UpdateInfo _$release(UpdatesReleaseFound v) => v.release;
  static const Field<UpdatesReleaseFound, UpdateInfo> _f$release = Field(
    'release',
    _$release,
  );

  @override
  final MappableFields<UpdatesReleaseFound> fields = const {
    #release: _f$release,
  };

  static UpdatesReleaseFound _instantiate(DecodingData data) {
    return UpdatesReleaseFound(data.dec(_f$release));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin UpdatesReleaseFoundMappable {
  UpdatesReleaseFoundCopyWith<
    UpdatesReleaseFound,
    UpdatesReleaseFound,
    UpdatesReleaseFound
  >
  get copyWith =>
      _UpdatesReleaseFoundCopyWithImpl<
        UpdatesReleaseFound,
        UpdatesReleaseFound
      >(this as UpdatesReleaseFound, $identity, $identity);
  @override
  String toString() {
    return UpdatesReleaseFoundMapper.ensureInitialized().stringifyValue(
      this as UpdatesReleaseFound,
    );
  }

  @override
  bool operator ==(Object other) {
    return UpdatesReleaseFoundMapper.ensureInitialized().equalsValue(
      this as UpdatesReleaseFound,
      other,
    );
  }

  @override
  int get hashCode {
    return UpdatesReleaseFoundMapper.ensureInitialized().hashValue(
      this as UpdatesReleaseFound,
    );
  }
}

extension UpdatesReleaseFoundValueCopy<$R, $Out>
    on ObjectCopyWith<$R, UpdatesReleaseFound, $Out> {
  UpdatesReleaseFoundCopyWith<$R, UpdatesReleaseFound, $Out>
  get $asUpdatesReleaseFound => $base.as(
    (v, t, t2) => _UpdatesReleaseFoundCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class UpdatesReleaseFoundCopyWith<
  $R,
  $In extends UpdatesReleaseFound,
  $Out
>
    implements UpdatesEventCopyWith<$R, $In, $Out> {
  @override
  $R call({UpdateInfo? release});
  UpdatesReleaseFoundCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _UpdatesReleaseFoundCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, UpdatesReleaseFound, $Out>
    implements UpdatesReleaseFoundCopyWith<$R, UpdatesReleaseFound, $Out> {
  _UpdatesReleaseFoundCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<UpdatesReleaseFound> $mapper =
      UpdatesReleaseFoundMapper.ensureInitialized();
  @override
  $R call({UpdateInfo? release}) =>
      $apply(FieldCopyWithData({if (release != null) #release: release}));
  @override
  UpdatesReleaseFound $make(CopyWithData data) =>
      UpdatesReleaseFound(data.get(#release, or: $value.release));

  @override
  UpdatesReleaseFoundCopyWith<$R2, UpdatesReleaseFound, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _UpdatesReleaseFoundCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class UpdatesFetchRequestedMapper
    extends ClassMapperBase<UpdatesFetchRequested> {
  UpdatesFetchRequestedMapper._();

  static UpdatesFetchRequestedMapper? _instance;
  static UpdatesFetchRequestedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = UpdatesFetchRequestedMapper._());
      UpdatesEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'UpdatesFetchRequested';

  @override
  final MappableFields<UpdatesFetchRequested> fields = const {};

  static UpdatesFetchRequested _instantiate(DecodingData data) {
    return UpdatesFetchRequested();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin UpdatesFetchRequestedMappable {
  UpdatesFetchRequestedCopyWith<
    UpdatesFetchRequested,
    UpdatesFetchRequested,
    UpdatesFetchRequested
  >
  get copyWith =>
      _UpdatesFetchRequestedCopyWithImpl<
        UpdatesFetchRequested,
        UpdatesFetchRequested
      >(this as UpdatesFetchRequested, $identity, $identity);
  @override
  String toString() {
    return UpdatesFetchRequestedMapper.ensureInitialized().stringifyValue(
      this as UpdatesFetchRequested,
    );
  }

  @override
  bool operator ==(Object other) {
    return UpdatesFetchRequestedMapper.ensureInitialized().equalsValue(
      this as UpdatesFetchRequested,
      other,
    );
  }

  @override
  int get hashCode {
    return UpdatesFetchRequestedMapper.ensureInitialized().hashValue(
      this as UpdatesFetchRequested,
    );
  }
}

extension UpdatesFetchRequestedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, UpdatesFetchRequested, $Out> {
  UpdatesFetchRequestedCopyWith<$R, UpdatesFetchRequested, $Out>
  get $asUpdatesFetchRequested => $base.as(
    (v, t, t2) => _UpdatesFetchRequestedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class UpdatesFetchRequestedCopyWith<
  $R,
  $In extends UpdatesFetchRequested,
  $Out
>
    implements UpdatesEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  UpdatesFetchRequestedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _UpdatesFetchRequestedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, UpdatesFetchRequested, $Out>
    implements UpdatesFetchRequestedCopyWith<$R, UpdatesFetchRequested, $Out> {
  _UpdatesFetchRequestedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<UpdatesFetchRequested> $mapper =
      UpdatesFetchRequestedMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  UpdatesFetchRequested $make(CopyWithData data) => UpdatesFetchRequested();

  @override
  UpdatesFetchRequestedCopyWith<$R2, UpdatesFetchRequested, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _UpdatesFetchRequestedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class UpdatesOpenRequestedMapper extends ClassMapperBase<UpdatesOpenRequested> {
  UpdatesOpenRequestedMapper._();

  static UpdatesOpenRequestedMapper? _instance;
  static UpdatesOpenRequestedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = UpdatesOpenRequestedMapper._());
      UpdatesEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'UpdatesOpenRequested';

  @override
  final MappableFields<UpdatesOpenRequested> fields = const {};

  static UpdatesOpenRequested _instantiate(DecodingData data) {
    return UpdatesOpenRequested();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin UpdatesOpenRequestedMappable {
  UpdatesOpenRequestedCopyWith<
    UpdatesOpenRequested,
    UpdatesOpenRequested,
    UpdatesOpenRequested
  >
  get copyWith =>
      _UpdatesOpenRequestedCopyWithImpl<
        UpdatesOpenRequested,
        UpdatesOpenRequested
      >(this as UpdatesOpenRequested, $identity, $identity);
  @override
  String toString() {
    return UpdatesOpenRequestedMapper.ensureInitialized().stringifyValue(
      this as UpdatesOpenRequested,
    );
  }

  @override
  bool operator ==(Object other) {
    return UpdatesOpenRequestedMapper.ensureInitialized().equalsValue(
      this as UpdatesOpenRequested,
      other,
    );
  }

  @override
  int get hashCode {
    return UpdatesOpenRequestedMapper.ensureInitialized().hashValue(
      this as UpdatesOpenRequested,
    );
  }
}

extension UpdatesOpenRequestedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, UpdatesOpenRequested, $Out> {
  UpdatesOpenRequestedCopyWith<$R, UpdatesOpenRequested, $Out>
  get $asUpdatesOpenRequested => $base.as(
    (v, t, t2) => _UpdatesOpenRequestedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class UpdatesOpenRequestedCopyWith<
  $R,
  $In extends UpdatesOpenRequested,
  $Out
>
    implements UpdatesEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  UpdatesOpenRequestedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _UpdatesOpenRequestedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, UpdatesOpenRequested, $Out>
    implements UpdatesOpenRequestedCopyWith<$R, UpdatesOpenRequested, $Out> {
  _UpdatesOpenRequestedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<UpdatesOpenRequested> $mapper =
      UpdatesOpenRequestedMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  UpdatesOpenRequested $make(CopyWithData data) => UpdatesOpenRequested();

  @override
  UpdatesOpenRequestedCopyWith<$R2, UpdatesOpenRequested, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _UpdatesOpenRequestedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class UpdatesInstallRequestedMapper
    extends ClassMapperBase<UpdatesInstallRequested> {
  UpdatesInstallRequestedMapper._();

  static UpdatesInstallRequestedMapper? _instance;
  static UpdatesInstallRequestedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = UpdatesInstallRequestedMapper._(),
      );
      UpdatesEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'UpdatesInstallRequested';

  @override
  final MappableFields<UpdatesInstallRequested> fields = const {};

  static UpdatesInstallRequested _instantiate(DecodingData data) {
    return UpdatesInstallRequested();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin UpdatesInstallRequestedMappable {
  UpdatesInstallRequestedCopyWith<
    UpdatesInstallRequested,
    UpdatesInstallRequested,
    UpdatesInstallRequested
  >
  get copyWith =>
      _UpdatesInstallRequestedCopyWithImpl<
        UpdatesInstallRequested,
        UpdatesInstallRequested
      >(this as UpdatesInstallRequested, $identity, $identity);
  @override
  String toString() {
    return UpdatesInstallRequestedMapper.ensureInitialized().stringifyValue(
      this as UpdatesInstallRequested,
    );
  }

  @override
  bool operator ==(Object other) {
    return UpdatesInstallRequestedMapper.ensureInitialized().equalsValue(
      this as UpdatesInstallRequested,
      other,
    );
  }

  @override
  int get hashCode {
    return UpdatesInstallRequestedMapper.ensureInitialized().hashValue(
      this as UpdatesInstallRequested,
    );
  }
}

extension UpdatesInstallRequestedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, UpdatesInstallRequested, $Out> {
  UpdatesInstallRequestedCopyWith<$R, UpdatesInstallRequested, $Out>
  get $asUpdatesInstallRequested => $base.as(
    (v, t, t2) => _UpdatesInstallRequestedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class UpdatesInstallRequestedCopyWith<
  $R,
  $In extends UpdatesInstallRequested,
  $Out
>
    implements UpdatesEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  UpdatesInstallRequestedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _UpdatesInstallRequestedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, UpdatesInstallRequested, $Out>
    implements
        UpdatesInstallRequestedCopyWith<$R, UpdatesInstallRequested, $Out> {
  _UpdatesInstallRequestedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<UpdatesInstallRequested> $mapper =
      UpdatesInstallRequestedMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  UpdatesInstallRequested $make(CopyWithData data) => UpdatesInstallRequested();

  @override
  UpdatesInstallRequestedCopyWith<$R2, UpdatesInstallRequested, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _UpdatesInstallRequestedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class UpdatesWebsiteRequestedMapper
    extends ClassMapperBase<UpdatesWebsiteRequested> {
  UpdatesWebsiteRequestedMapper._();

  static UpdatesWebsiteRequestedMapper? _instance;
  static UpdatesWebsiteRequestedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = UpdatesWebsiteRequestedMapper._(),
      );
      UpdatesEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'UpdatesWebsiteRequested';

  @override
  final MappableFields<UpdatesWebsiteRequested> fields = const {};

  static UpdatesWebsiteRequested _instantiate(DecodingData data) {
    return UpdatesWebsiteRequested();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin UpdatesWebsiteRequestedMappable {
  UpdatesWebsiteRequestedCopyWith<
    UpdatesWebsiteRequested,
    UpdatesWebsiteRequested,
    UpdatesWebsiteRequested
  >
  get copyWith =>
      _UpdatesWebsiteRequestedCopyWithImpl<
        UpdatesWebsiteRequested,
        UpdatesWebsiteRequested
      >(this as UpdatesWebsiteRequested, $identity, $identity);
  @override
  String toString() {
    return UpdatesWebsiteRequestedMapper.ensureInitialized().stringifyValue(
      this as UpdatesWebsiteRequested,
    );
  }

  @override
  bool operator ==(Object other) {
    return UpdatesWebsiteRequestedMapper.ensureInitialized().equalsValue(
      this as UpdatesWebsiteRequested,
      other,
    );
  }

  @override
  int get hashCode {
    return UpdatesWebsiteRequestedMapper.ensureInitialized().hashValue(
      this as UpdatesWebsiteRequested,
    );
  }
}

extension UpdatesWebsiteRequestedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, UpdatesWebsiteRequested, $Out> {
  UpdatesWebsiteRequestedCopyWith<$R, UpdatesWebsiteRequested, $Out>
  get $asUpdatesWebsiteRequested => $base.as(
    (v, t, t2) => _UpdatesWebsiteRequestedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class UpdatesWebsiteRequestedCopyWith<
  $R,
  $In extends UpdatesWebsiteRequested,
  $Out
>
    implements UpdatesEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  UpdatesWebsiteRequestedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _UpdatesWebsiteRequestedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, UpdatesWebsiteRequested, $Out>
    implements
        UpdatesWebsiteRequestedCopyWith<$R, UpdatesWebsiteRequested, $Out> {
  _UpdatesWebsiteRequestedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<UpdatesWebsiteRequested> $mapper =
      UpdatesWebsiteRequestedMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  UpdatesWebsiteRequested $make(CopyWithData data) => UpdatesWebsiteRequested();

  @override
  UpdatesWebsiteRequestedCopyWith<$R2, UpdatesWebsiteRequested, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _UpdatesWebsiteRequestedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class UpdatesStateMapper extends ClassMapperBase<UpdatesState> {
  UpdatesStateMapper._();

  static UpdatesStateMapper? _instance;
  static UpdatesStateMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = UpdatesStateMapper._());
      UpdateModeMapper.ensureInitialized();
      UpdateDownloadMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'UpdatesState';

  static UpdateMode _$mode(UpdatesState v) => v.mode;
  static const Field<UpdatesState, UpdateMode> _f$mode = Field(
    'mode',
    _$mode,
    opt: true,
    def: UpdateMode.notify,
  );
  static InstallTarget? _$target(UpdatesState v) => v.target;
  static const Field<UpdatesState, InstallTarget> _f$target = Field(
    'target',
    _$target,
    opt: true,
  );
  static UpdateInfo? _$release(UpdatesState v) => v.release;
  static const Field<UpdatesState, UpdateInfo> _f$release = Field(
    'release',
    _$release,
    opt: true,
  );
  static UpdateDownload _$download(UpdatesState v) => v.download;
  static const Field<UpdatesState, UpdateDownload> _f$download = Field(
    'download',
    _$download,
    opt: true,
    def: UpdateDownload.none,
  );
  static double _$progress(UpdatesState v) => v.progress;
  static const Field<UpdatesState, double> _f$progress = Field(
    'progress',
    _$progress,
    opt: true,
    def: 0,
  );
  static File? _$file(UpdatesState v) => v.file;
  static const Field<UpdatesState, File> _f$file = Field(
    'file',
    _$file,
    opt: true,
  );

  @override
  final MappableFields<UpdatesState> fields = const {
    #mode: _f$mode,
    #target: _f$target,
    #release: _f$release,
    #download: _f$download,
    #progress: _f$progress,
    #file: _f$file,
  };

  static UpdatesState _instantiate(DecodingData data) {
    return UpdatesState(
      mode: data.dec(_f$mode),
      target: data.dec(_f$target),
      release: data.dec(_f$release),
      download: data.dec(_f$download),
      progress: data.dec(_f$progress),
      file: data.dec(_f$file),
    );
  }

  @override
  final Function instantiate = _instantiate;
}

mixin UpdatesStateMappable {
  UpdatesStateCopyWith<UpdatesState, UpdatesState, UpdatesState> get copyWith =>
      _UpdatesStateCopyWithImpl<UpdatesState, UpdatesState>(
        this as UpdatesState,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return UpdatesStateMapper.ensureInitialized().stringifyValue(
      this as UpdatesState,
    );
  }

  @override
  bool operator ==(Object other) {
    return UpdatesStateMapper.ensureInitialized().equalsValue(
      this as UpdatesState,
      other,
    );
  }

  @override
  int get hashCode {
    return UpdatesStateMapper.ensureInitialized().hashValue(
      this as UpdatesState,
    );
  }
}

extension UpdatesStateValueCopy<$R, $Out>
    on ObjectCopyWith<$R, UpdatesState, $Out> {
  UpdatesStateCopyWith<$R, UpdatesState, $Out> get $asUpdatesState =>
      $base.as((v, t, t2) => _UpdatesStateCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class UpdatesStateCopyWith<$R, $In extends UpdatesState, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call({
    UpdateMode? mode,
    InstallTarget? target,
    UpdateInfo? release,
    UpdateDownload? download,
    double? progress,
    File? file,
  });
  UpdatesStateCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(Then<$Out2, $R2> t);
}

class _UpdatesStateCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, UpdatesState, $Out>
    implements UpdatesStateCopyWith<$R, UpdatesState, $Out> {
  _UpdatesStateCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<UpdatesState> $mapper =
      UpdatesStateMapper.ensureInitialized();
  @override
  $R call({
    UpdateMode? mode,
    Object? target = $none,
    Object? release = $none,
    UpdateDownload? download,
    double? progress,
    Object? file = $none,
  }) => $apply(
    FieldCopyWithData({
      if (mode != null) #mode: mode,
      if (target != $none) #target: target,
      if (release != $none) #release: release,
      if (download != null) #download: download,
      if (progress != null) #progress: progress,
      if (file != $none) #file: file,
    }),
  );
  @override
  UpdatesState $make(CopyWithData data) => UpdatesState(
    mode: data.get(#mode, or: $value.mode),
    target: data.get(#target, or: $value.target),
    release: data.get(#release, or: $value.release),
    download: data.get(#download, or: $value.download),
    progress: data.get(#progress, or: $value.progress),
    file: data.get(#file, or: $value.file),
  );

  @override
  UpdatesStateCopyWith<$R2, UpdatesState, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _UpdatesStateCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

