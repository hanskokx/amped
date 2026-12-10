// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
// ignore_for_file: type=lint
// ignore_for_file: invalid_use_of_protected_member
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter

part of 'remote_source_form_bloc.dart';

class RemoteSourceFormEventMapper
    extends ClassMapperBase<RemoteSourceFormEvent> {
  RemoteSourceFormEventMapper._();

  static RemoteSourceFormEventMapper? _instance;
  static RemoteSourceFormEventMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = RemoteSourceFormEventMapper._());
      RemoteSourceFormSavedMapper.ensureInitialized();
      RemoteSourceFormPlexSignInRequestedMapper.ensureInitialized();
      RemoteSourceFormPlexUserSwitchedMapper.ensureInitialized();
      RemoteSourceFormPodcastsSearchedMapper.ensureInitialized();
      RemoteSourceFormPodcastResultsClearedMapper.ensureInitialized();
      RemoteSourceFormRemovedMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'RemoteSourceFormEvent';

  @override
  final MappableFields<RemoteSourceFormEvent> fields = const {};

  static RemoteSourceFormEvent _instantiate(DecodingData data) {
    throw MapperException.missingConstructor('RemoteSourceFormEvent');
  }

  @override
  final Function instantiate = _instantiate;
}

mixin RemoteSourceFormEventMappable {
  RemoteSourceFormEventCopyWith<
    RemoteSourceFormEvent,
    RemoteSourceFormEvent,
    RemoteSourceFormEvent
  >
  get copyWith;
}

abstract class RemoteSourceFormEventCopyWith<
  $R,
  $In extends RemoteSourceFormEvent,
  $Out
>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call();
  RemoteSourceFormEventCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class RemoteSourceFormSavedMapper
    extends ClassMapperBase<RemoteSourceFormSaved> {
  RemoteSourceFormSavedMapper._();

  static RemoteSourceFormSavedMapper? _instance;
  static RemoteSourceFormSavedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = RemoteSourceFormSavedMapper._());
      RemoteSourceFormEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'RemoteSourceFormSaved';

  static SourceSave _$request(RemoteSourceFormSaved v) => v.request;
  static const Field<RemoteSourceFormSaved, SourceSave> _f$request = Field(
    'request',
    _$request,
  );

  @override
  final MappableFields<RemoteSourceFormSaved> fields = const {
    #request: _f$request,
  };

  static RemoteSourceFormSaved _instantiate(DecodingData data) {
    return RemoteSourceFormSaved(data.dec(_f$request));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin RemoteSourceFormSavedMappable {
  RemoteSourceFormSavedCopyWith<
    RemoteSourceFormSaved,
    RemoteSourceFormSaved,
    RemoteSourceFormSaved
  >
  get copyWith =>
      _RemoteSourceFormSavedCopyWithImpl<
        RemoteSourceFormSaved,
        RemoteSourceFormSaved
      >(this as RemoteSourceFormSaved, $identity, $identity);
  @override
  String toString() {
    return RemoteSourceFormSavedMapper.ensureInitialized().stringifyValue(
      this as RemoteSourceFormSaved,
    );
  }

  @override
  bool operator ==(Object other) {
    return RemoteSourceFormSavedMapper.ensureInitialized().equalsValue(
      this as RemoteSourceFormSaved,
      other,
    );
  }

  @override
  int get hashCode {
    return RemoteSourceFormSavedMapper.ensureInitialized().hashValue(
      this as RemoteSourceFormSaved,
    );
  }
}

extension RemoteSourceFormSavedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, RemoteSourceFormSaved, $Out> {
  RemoteSourceFormSavedCopyWith<$R, RemoteSourceFormSaved, $Out>
  get $asRemoteSourceFormSaved => $base.as(
    (v, t, t2) => _RemoteSourceFormSavedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class RemoteSourceFormSavedCopyWith<
  $R,
  $In extends RemoteSourceFormSaved,
  $Out
>
    implements RemoteSourceFormEventCopyWith<$R, $In, $Out> {
  @override
  $R call({SourceSave? request});
  RemoteSourceFormSavedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _RemoteSourceFormSavedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, RemoteSourceFormSaved, $Out>
    implements RemoteSourceFormSavedCopyWith<$R, RemoteSourceFormSaved, $Out> {
  _RemoteSourceFormSavedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<RemoteSourceFormSaved> $mapper =
      RemoteSourceFormSavedMapper.ensureInitialized();
  @override
  $R call({SourceSave? request}) =>
      $apply(FieldCopyWithData({if (request != null) #request: request}));
  @override
  RemoteSourceFormSaved $make(CopyWithData data) =>
      RemoteSourceFormSaved(data.get(#request, or: $value.request));

  @override
  RemoteSourceFormSavedCopyWith<$R2, RemoteSourceFormSaved, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _RemoteSourceFormSavedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class RemoteSourceFormPlexSignInRequestedMapper
    extends ClassMapperBase<RemoteSourceFormPlexSignInRequested> {
  RemoteSourceFormPlexSignInRequestedMapper._();

  static RemoteSourceFormPlexSignInRequestedMapper? _instance;
  static RemoteSourceFormPlexSignInRequestedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = RemoteSourceFormPlexSignInRequestedMapper._(),
      );
      RemoteSourceFormEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'RemoteSourceFormPlexSignInRequested';

  @override
  final MappableFields<RemoteSourceFormPlexSignInRequested> fields = const {};

  static RemoteSourceFormPlexSignInRequested _instantiate(DecodingData data) {
    return RemoteSourceFormPlexSignInRequested();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin RemoteSourceFormPlexSignInRequestedMappable {
  RemoteSourceFormPlexSignInRequestedCopyWith<
    RemoteSourceFormPlexSignInRequested,
    RemoteSourceFormPlexSignInRequested,
    RemoteSourceFormPlexSignInRequested
  >
  get copyWith =>
      _RemoteSourceFormPlexSignInRequestedCopyWithImpl<
        RemoteSourceFormPlexSignInRequested,
        RemoteSourceFormPlexSignInRequested
      >(this as RemoteSourceFormPlexSignInRequested, $identity, $identity);
  @override
  String toString() {
    return RemoteSourceFormPlexSignInRequestedMapper.ensureInitialized()
        .stringifyValue(this as RemoteSourceFormPlexSignInRequested);
  }

  @override
  bool operator ==(Object other) {
    return RemoteSourceFormPlexSignInRequestedMapper.ensureInitialized()
        .equalsValue(this as RemoteSourceFormPlexSignInRequested, other);
  }

  @override
  int get hashCode {
    return RemoteSourceFormPlexSignInRequestedMapper.ensureInitialized()
        .hashValue(this as RemoteSourceFormPlexSignInRequested);
  }
}

extension RemoteSourceFormPlexSignInRequestedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, RemoteSourceFormPlexSignInRequested, $Out> {
  RemoteSourceFormPlexSignInRequestedCopyWith<
    $R,
    RemoteSourceFormPlexSignInRequested,
    $Out
  >
  get $asRemoteSourceFormPlexSignInRequested => $base.as(
    (v, t, t2) =>
        _RemoteSourceFormPlexSignInRequestedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class RemoteSourceFormPlexSignInRequestedCopyWith<
  $R,
  $In extends RemoteSourceFormPlexSignInRequested,
  $Out
>
    implements RemoteSourceFormEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  RemoteSourceFormPlexSignInRequestedCopyWith<$R2, $In, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t);
}

class _RemoteSourceFormPlexSignInRequestedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, RemoteSourceFormPlexSignInRequested, $Out>
    implements
        RemoteSourceFormPlexSignInRequestedCopyWith<
          $R,
          RemoteSourceFormPlexSignInRequested,
          $Out
        > {
  _RemoteSourceFormPlexSignInRequestedCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<RemoteSourceFormPlexSignInRequested> $mapper =
      RemoteSourceFormPlexSignInRequestedMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  RemoteSourceFormPlexSignInRequested $make(CopyWithData data) =>
      RemoteSourceFormPlexSignInRequested();

  @override
  RemoteSourceFormPlexSignInRequestedCopyWith<
    $R2,
    RemoteSourceFormPlexSignInRequested,
    $Out2
  >
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _RemoteSourceFormPlexSignInRequestedCopyWithImpl<$R2, $Out2>(
        $value,
        $cast,
        t,
      );
}

class RemoteSourceFormPlexUserSwitchedMapper
    extends ClassMapperBase<RemoteSourceFormPlexUserSwitched> {
  RemoteSourceFormPlexUserSwitchedMapper._();

  static RemoteSourceFormPlexUserSwitchedMapper? _instance;
  static RemoteSourceFormPlexUserSwitchedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = RemoteSourceFormPlexUserSwitchedMapper._(),
      );
      RemoteSourceFormEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'RemoteSourceFormPlexUserSwitched';

  static String _$token(RemoteSourceFormPlexUserSwitched v) => v.token;
  static const Field<RemoteSourceFormPlexUserSwitched, String> _f$token = Field(
    'token',
    _$token,
  );
  static PlexUser _$user(RemoteSourceFormPlexUserSwitched v) => v.user;
  static const Field<RemoteSourceFormPlexUserSwitched, PlexUser> _f$user =
      Field('user', _$user);
  static String? _$pin(RemoteSourceFormPlexUserSwitched v) => v.pin;
  static const Field<RemoteSourceFormPlexUserSwitched, String> _f$pin = Field(
    'pin',
    _$pin,
  );

  @override
  final MappableFields<RemoteSourceFormPlexUserSwitched> fields = const {
    #token: _f$token,
    #user: _f$user,
    #pin: _f$pin,
  };

  static RemoteSourceFormPlexUserSwitched _instantiate(DecodingData data) {
    return RemoteSourceFormPlexUserSwitched(
      data.dec(_f$token),
      data.dec(_f$user),
      data.dec(_f$pin),
    );
  }

  @override
  final Function instantiate = _instantiate;
}

mixin RemoteSourceFormPlexUserSwitchedMappable {
  RemoteSourceFormPlexUserSwitchedCopyWith<
    RemoteSourceFormPlexUserSwitched,
    RemoteSourceFormPlexUserSwitched,
    RemoteSourceFormPlexUserSwitched
  >
  get copyWith =>
      _RemoteSourceFormPlexUserSwitchedCopyWithImpl<
        RemoteSourceFormPlexUserSwitched,
        RemoteSourceFormPlexUserSwitched
      >(this as RemoteSourceFormPlexUserSwitched, $identity, $identity);
  @override
  String toString() {
    return RemoteSourceFormPlexUserSwitchedMapper.ensureInitialized()
        .stringifyValue(this as RemoteSourceFormPlexUserSwitched);
  }

  @override
  bool operator ==(Object other) {
    return RemoteSourceFormPlexUserSwitchedMapper.ensureInitialized()
        .equalsValue(this as RemoteSourceFormPlexUserSwitched, other);
  }

  @override
  int get hashCode {
    return RemoteSourceFormPlexUserSwitchedMapper.ensureInitialized().hashValue(
      this as RemoteSourceFormPlexUserSwitched,
    );
  }
}

extension RemoteSourceFormPlexUserSwitchedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, RemoteSourceFormPlexUserSwitched, $Out> {
  RemoteSourceFormPlexUserSwitchedCopyWith<
    $R,
    RemoteSourceFormPlexUserSwitched,
    $Out
  >
  get $asRemoteSourceFormPlexUserSwitched => $base.as(
    (v, t, t2) =>
        _RemoteSourceFormPlexUserSwitchedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class RemoteSourceFormPlexUserSwitchedCopyWith<
  $R,
  $In extends RemoteSourceFormPlexUserSwitched,
  $Out
>
    implements RemoteSourceFormEventCopyWith<$R, $In, $Out> {
  @override
  $R call({String? token, PlexUser? user, String? pin});
  RemoteSourceFormPlexUserSwitchedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _RemoteSourceFormPlexUserSwitchedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, RemoteSourceFormPlexUserSwitched, $Out>
    implements
        RemoteSourceFormPlexUserSwitchedCopyWith<
          $R,
          RemoteSourceFormPlexUserSwitched,
          $Out
        > {
  _RemoteSourceFormPlexUserSwitchedCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<RemoteSourceFormPlexUserSwitched> $mapper =
      RemoteSourceFormPlexUserSwitchedMapper.ensureInitialized();
  @override
  $R call({String? token, PlexUser? user, Object? pin = $none}) => $apply(
    FieldCopyWithData({
      if (token != null) #token: token,
      if (user != null) #user: user,
      if (pin != $none) #pin: pin,
    }),
  );
  @override
  RemoteSourceFormPlexUserSwitched $make(CopyWithData data) =>
      RemoteSourceFormPlexUserSwitched(
        data.get(#token, or: $value.token),
        data.get(#user, or: $value.user),
        data.get(#pin, or: $value.pin),
      );

  @override
  RemoteSourceFormPlexUserSwitchedCopyWith<
    $R2,
    RemoteSourceFormPlexUserSwitched,
    $Out2
  >
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _RemoteSourceFormPlexUserSwitchedCopyWithImpl<$R2, $Out2>(
        $value,
        $cast,
        t,
      );
}

class RemoteSourceFormPodcastsSearchedMapper
    extends ClassMapperBase<RemoteSourceFormPodcastsSearched> {
  RemoteSourceFormPodcastsSearchedMapper._();

  static RemoteSourceFormPodcastsSearchedMapper? _instance;
  static RemoteSourceFormPodcastsSearchedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = RemoteSourceFormPodcastsSearchedMapper._(),
      );
      RemoteSourceFormEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'RemoteSourceFormPodcastsSearched';

  static String _$term(RemoteSourceFormPodcastsSearched v) => v.term;
  static const Field<RemoteSourceFormPodcastsSearched, String> _f$term = Field(
    'term',
    _$term,
  );

  @override
  final MappableFields<RemoteSourceFormPodcastsSearched> fields = const {
    #term: _f$term,
  };

  static RemoteSourceFormPodcastsSearched _instantiate(DecodingData data) {
    return RemoteSourceFormPodcastsSearched(data.dec(_f$term));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin RemoteSourceFormPodcastsSearchedMappable {
  RemoteSourceFormPodcastsSearchedCopyWith<
    RemoteSourceFormPodcastsSearched,
    RemoteSourceFormPodcastsSearched,
    RemoteSourceFormPodcastsSearched
  >
  get copyWith =>
      _RemoteSourceFormPodcastsSearchedCopyWithImpl<
        RemoteSourceFormPodcastsSearched,
        RemoteSourceFormPodcastsSearched
      >(this as RemoteSourceFormPodcastsSearched, $identity, $identity);
  @override
  String toString() {
    return RemoteSourceFormPodcastsSearchedMapper.ensureInitialized()
        .stringifyValue(this as RemoteSourceFormPodcastsSearched);
  }

  @override
  bool operator ==(Object other) {
    return RemoteSourceFormPodcastsSearchedMapper.ensureInitialized()
        .equalsValue(this as RemoteSourceFormPodcastsSearched, other);
  }

  @override
  int get hashCode {
    return RemoteSourceFormPodcastsSearchedMapper.ensureInitialized().hashValue(
      this as RemoteSourceFormPodcastsSearched,
    );
  }
}

extension RemoteSourceFormPodcastsSearchedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, RemoteSourceFormPodcastsSearched, $Out> {
  RemoteSourceFormPodcastsSearchedCopyWith<
    $R,
    RemoteSourceFormPodcastsSearched,
    $Out
  >
  get $asRemoteSourceFormPodcastsSearched => $base.as(
    (v, t, t2) =>
        _RemoteSourceFormPodcastsSearchedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class RemoteSourceFormPodcastsSearchedCopyWith<
  $R,
  $In extends RemoteSourceFormPodcastsSearched,
  $Out
>
    implements RemoteSourceFormEventCopyWith<$R, $In, $Out> {
  @override
  $R call({String? term});
  RemoteSourceFormPodcastsSearchedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _RemoteSourceFormPodcastsSearchedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, RemoteSourceFormPodcastsSearched, $Out>
    implements
        RemoteSourceFormPodcastsSearchedCopyWith<
          $R,
          RemoteSourceFormPodcastsSearched,
          $Out
        > {
  _RemoteSourceFormPodcastsSearchedCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<RemoteSourceFormPodcastsSearched> $mapper =
      RemoteSourceFormPodcastsSearchedMapper.ensureInitialized();
  @override
  $R call({String? term}) =>
      $apply(FieldCopyWithData({if (term != null) #term: term}));
  @override
  RemoteSourceFormPodcastsSearched $make(CopyWithData data) =>
      RemoteSourceFormPodcastsSearched(data.get(#term, or: $value.term));

  @override
  RemoteSourceFormPodcastsSearchedCopyWith<
    $R2,
    RemoteSourceFormPodcastsSearched,
    $Out2
  >
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _RemoteSourceFormPodcastsSearchedCopyWithImpl<$R2, $Out2>(
        $value,
        $cast,
        t,
      );
}

class RemoteSourceFormPodcastResultsClearedMapper
    extends ClassMapperBase<RemoteSourceFormPodcastResultsCleared> {
  RemoteSourceFormPodcastResultsClearedMapper._();

  static RemoteSourceFormPodcastResultsClearedMapper? _instance;
  static RemoteSourceFormPodcastResultsClearedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = RemoteSourceFormPodcastResultsClearedMapper._(),
      );
      RemoteSourceFormEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'RemoteSourceFormPodcastResultsCleared';

  @override
  final MappableFields<RemoteSourceFormPodcastResultsCleared> fields = const {};

  static RemoteSourceFormPodcastResultsCleared _instantiate(DecodingData data) {
    return RemoteSourceFormPodcastResultsCleared();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin RemoteSourceFormPodcastResultsClearedMappable {
  RemoteSourceFormPodcastResultsClearedCopyWith<
    RemoteSourceFormPodcastResultsCleared,
    RemoteSourceFormPodcastResultsCleared,
    RemoteSourceFormPodcastResultsCleared
  >
  get copyWith =>
      _RemoteSourceFormPodcastResultsClearedCopyWithImpl<
        RemoteSourceFormPodcastResultsCleared,
        RemoteSourceFormPodcastResultsCleared
      >(this as RemoteSourceFormPodcastResultsCleared, $identity, $identity);
  @override
  String toString() {
    return RemoteSourceFormPodcastResultsClearedMapper.ensureInitialized()
        .stringifyValue(this as RemoteSourceFormPodcastResultsCleared);
  }

  @override
  bool operator ==(Object other) {
    return RemoteSourceFormPodcastResultsClearedMapper.ensureInitialized()
        .equalsValue(this as RemoteSourceFormPodcastResultsCleared, other);
  }

  @override
  int get hashCode {
    return RemoteSourceFormPodcastResultsClearedMapper.ensureInitialized()
        .hashValue(this as RemoteSourceFormPodcastResultsCleared);
  }
}

extension RemoteSourceFormPodcastResultsClearedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, RemoteSourceFormPodcastResultsCleared, $Out> {
  RemoteSourceFormPodcastResultsClearedCopyWith<
    $R,
    RemoteSourceFormPodcastResultsCleared,
    $Out
  >
  get $asRemoteSourceFormPodcastResultsCleared => $base.as(
    (v, t, t2) =>
        _RemoteSourceFormPodcastResultsClearedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class RemoteSourceFormPodcastResultsClearedCopyWith<
  $R,
  $In extends RemoteSourceFormPodcastResultsCleared,
  $Out
>
    implements RemoteSourceFormEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  RemoteSourceFormPodcastResultsClearedCopyWith<$R2, $In, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t);
}

class _RemoteSourceFormPodcastResultsClearedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, RemoteSourceFormPodcastResultsCleared, $Out>
    implements
        RemoteSourceFormPodcastResultsClearedCopyWith<
          $R,
          RemoteSourceFormPodcastResultsCleared,
          $Out
        > {
  _RemoteSourceFormPodcastResultsClearedCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<RemoteSourceFormPodcastResultsCleared> $mapper =
      RemoteSourceFormPodcastResultsClearedMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  RemoteSourceFormPodcastResultsCleared $make(CopyWithData data) =>
      RemoteSourceFormPodcastResultsCleared();

  @override
  RemoteSourceFormPodcastResultsClearedCopyWith<
    $R2,
    RemoteSourceFormPodcastResultsCleared,
    $Out2
  >
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _RemoteSourceFormPodcastResultsClearedCopyWithImpl<$R2, $Out2>(
        $value,
        $cast,
        t,
      );
}

class RemoteSourceFormRemovedMapper
    extends ClassMapperBase<RemoteSourceFormRemoved> {
  RemoteSourceFormRemovedMapper._();

  static RemoteSourceFormRemovedMapper? _instance;
  static RemoteSourceFormRemovedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = RemoteSourceFormRemovedMapper._(),
      );
      RemoteSourceFormEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'RemoteSourceFormRemoved';

  static String _$id(RemoteSourceFormRemoved v) => v.id;
  static const Field<RemoteSourceFormRemoved, String> _f$id = Field('id', _$id);

  @override
  final MappableFields<RemoteSourceFormRemoved> fields = const {#id: _f$id};

  static RemoteSourceFormRemoved _instantiate(DecodingData data) {
    return RemoteSourceFormRemoved(data.dec(_f$id));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin RemoteSourceFormRemovedMappable {
  RemoteSourceFormRemovedCopyWith<
    RemoteSourceFormRemoved,
    RemoteSourceFormRemoved,
    RemoteSourceFormRemoved
  >
  get copyWith =>
      _RemoteSourceFormRemovedCopyWithImpl<
        RemoteSourceFormRemoved,
        RemoteSourceFormRemoved
      >(this as RemoteSourceFormRemoved, $identity, $identity);
  @override
  String toString() {
    return RemoteSourceFormRemovedMapper.ensureInitialized().stringifyValue(
      this as RemoteSourceFormRemoved,
    );
  }

  @override
  bool operator ==(Object other) {
    return RemoteSourceFormRemovedMapper.ensureInitialized().equalsValue(
      this as RemoteSourceFormRemoved,
      other,
    );
  }

  @override
  int get hashCode {
    return RemoteSourceFormRemovedMapper.ensureInitialized().hashValue(
      this as RemoteSourceFormRemoved,
    );
  }
}

extension RemoteSourceFormRemovedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, RemoteSourceFormRemoved, $Out> {
  RemoteSourceFormRemovedCopyWith<$R, RemoteSourceFormRemoved, $Out>
  get $asRemoteSourceFormRemoved => $base.as(
    (v, t, t2) => _RemoteSourceFormRemovedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class RemoteSourceFormRemovedCopyWith<
  $R,
  $In extends RemoteSourceFormRemoved,
  $Out
>
    implements RemoteSourceFormEventCopyWith<$R, $In, $Out> {
  @override
  $R call({String? id});
  RemoteSourceFormRemovedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _RemoteSourceFormRemovedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, RemoteSourceFormRemoved, $Out>
    implements
        RemoteSourceFormRemovedCopyWith<$R, RemoteSourceFormRemoved, $Out> {
  _RemoteSourceFormRemovedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<RemoteSourceFormRemoved> $mapper =
      RemoteSourceFormRemovedMapper.ensureInitialized();
  @override
  $R call({String? id}) => $apply(FieldCopyWithData({if (id != null) #id: id}));
  @override
  RemoteSourceFormRemoved $make(CopyWithData data) =>
      RemoteSourceFormRemoved(data.get(#id, or: $value.id));

  @override
  RemoteSourceFormRemovedCopyWith<$R2, RemoteSourceFormRemoved, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _RemoteSourceFormRemovedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class RemoteSourceFormStateMapper
    extends ClassMapperBase<RemoteSourceFormState> {
  RemoteSourceFormStateMapper._();

  static RemoteSourceFormStateMapper? _instance;
  static RemoteSourceFormStateMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = RemoteSourceFormStateMapper._());
      _t$_R0Mapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'RemoteSourceFormState';

  static bool _$saving(RemoteSourceFormState v) => v.saving;
  static const Field<RemoteSourceFormState, bool> _f$saving = Field(
    'saving',
    _$saving,
    opt: true,
    def: false,
  );
  static bool _$saved(RemoteSourceFormState v) => v.saved;
  static const Field<RemoteSourceFormState, bool> _f$saved = Field(
    'saved',
    _$saved,
    opt: true,
    def: false,
  );
  static bool _$signingIn(RemoteSourceFormState v) => v.signingIn;
  static const Field<RemoteSourceFormState, bool> _f$signingIn = Field(
    'signingIn',
    _$signingIn,
    opt: true,
    def: false,
  );
  static bool _$searching(RemoteSourceFormState v) => v.searching;
  static const Field<RemoteSourceFormState, bool> _f$searching = Field(
    'searching',
    _$searching,
    opt: true,
    def: false,
  );
  static String? _$error(RemoteSourceFormState v) => v.error;
  static const Field<RemoteSourceFormState, String> _f$error = Field(
    'error',
    _$error,
    opt: true,
  );
  static List<PodcastSearchResult>? _$results(RemoteSourceFormState v) =>
      v.results;
  static const Field<RemoteSourceFormState, List<PodcastSearchResult>>
  _f$results = Field('results', _$results, opt: true);
  static PlexSignInResult? _$plexSignIn(RemoteSourceFormState v) =>
      v.plexSignIn;
  static const Field<RemoteSourceFormState, PlexSignInResult> _f$plexSignIn =
      Field('plexSignIn', _$plexSignIn, opt: true);
  static String? _$plexToken(RemoteSourceFormState v) => v.plexToken;
  static const Field<RemoteSourceFormState, String> _f$plexToken = Field(
    'plexToken',
    _$plexToken,
    opt: true,
  );
  static int _$plexSignIns(RemoteSourceFormState v) => v.plexSignIns;
  static const Field<RemoteSourceFormState, int> _f$plexSignIns = Field(
    'plexSignIns',
    _$plexSignIns,
    opt: true,
    def: 0,
  );
  static int _$switches(RemoteSourceFormState v) => v.switches;
  static const Field<RemoteSourceFormState, int> _f$switches = Field(
    'switches',
    _$switches,
    opt: true,
    def: 0,
  );

  @override
  final MappableFields<RemoteSourceFormState> fields = const {
    #saving: _f$saving,
    #saved: _f$saved,
    #signingIn: _f$signingIn,
    #searching: _f$searching,
    #error: _f$error,
    #results: _f$results,
    #plexSignIn: _f$plexSignIn,
    #plexToken: _f$plexToken,
    #plexSignIns: _f$plexSignIns,
    #switches: _f$switches,
  };

  static RemoteSourceFormState _instantiate(DecodingData data) {
    return RemoteSourceFormState(
      saving: data.dec(_f$saving),
      saved: data.dec(_f$saved),
      signingIn: data.dec(_f$signingIn),
      searching: data.dec(_f$searching),
      error: data.dec(_f$error),
      results: data.dec(_f$results),
      plexSignIn: data.dec(_f$plexSignIn),
      plexToken: data.dec(_f$plexToken),
      plexSignIns: data.dec(_f$plexSignIns),
      switches: data.dec(_f$switches),
    );
  }

  @override
  final Function instantiate = _instantiate;
}

mixin RemoteSourceFormStateMappable {
  RemoteSourceFormStateCopyWith<
    RemoteSourceFormState,
    RemoteSourceFormState,
    RemoteSourceFormState
  >
  get copyWith =>
      _RemoteSourceFormStateCopyWithImpl<
        RemoteSourceFormState,
        RemoteSourceFormState
      >(this as RemoteSourceFormState, $identity, $identity);
  @override
  String toString() {
    return RemoteSourceFormStateMapper.ensureInitialized().stringifyValue(
      this as RemoteSourceFormState,
    );
  }

  @override
  bool operator ==(Object other) {
    return RemoteSourceFormStateMapper.ensureInitialized().equalsValue(
      this as RemoteSourceFormState,
      other,
    );
  }

  @override
  int get hashCode {
    return RemoteSourceFormStateMapper.ensureInitialized().hashValue(
      this as RemoteSourceFormState,
    );
  }
}

extension RemoteSourceFormStateValueCopy<$R, $Out>
    on ObjectCopyWith<$R, RemoteSourceFormState, $Out> {
  RemoteSourceFormStateCopyWith<$R, RemoteSourceFormState, $Out>
  get $asRemoteSourceFormState => $base.as(
    (v, t, t2) => _RemoteSourceFormStateCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class RemoteSourceFormStateCopyWith<
  $R,
  $In extends RemoteSourceFormState,
  $Out
>
    implements ClassCopyWith<$R, $In, $Out> {
  ListCopyWith<
    $R,
    PodcastSearchResult,
    ObjectCopyWith<$R, PodcastSearchResult, PodcastSearchResult>
  >?
  get results;
  $R call({
    bool? saving,
    bool? saved,
    bool? signingIn,
    bool? searching,
    String? error,
    List<PodcastSearchResult>? results,
    PlexSignInResult? plexSignIn,
    String? plexToken,
    int? plexSignIns,
    int? switches,
  });
  RemoteSourceFormStateCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _RemoteSourceFormStateCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, RemoteSourceFormState, $Out>
    implements RemoteSourceFormStateCopyWith<$R, RemoteSourceFormState, $Out> {
  _RemoteSourceFormStateCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<RemoteSourceFormState> $mapper =
      RemoteSourceFormStateMapper.ensureInitialized();
  @override
  ListCopyWith<
    $R,
    PodcastSearchResult,
    ObjectCopyWith<$R, PodcastSearchResult, PodcastSearchResult>
  >?
  get results => $value.results != null
      ? ListCopyWith(
          $value.results!,
          (v, t) => ObjectCopyWith(v, $identity, t),
          (v) => call(results: v),
        )
      : null;
  @override
  $R call({
    bool? saving,
    bool? saved,
    bool? signingIn,
    bool? searching,
    Object? error = $none,
    Object? results = $none,
    Object? plexSignIn = $none,
    Object? plexToken = $none,
    int? plexSignIns,
    int? switches,
  }) => $apply(
    FieldCopyWithData({
      if (saving != null) #saving: saving,
      if (saved != null) #saved: saved,
      if (signingIn != null) #signingIn: signingIn,
      if (searching != null) #searching: searching,
      if (error != $none) #error: error,
      if (results != $none) #results: results,
      if (plexSignIn != $none) #plexSignIn: plexSignIn,
      if (plexToken != $none) #plexToken: plexToken,
      if (plexSignIns != null) #plexSignIns: plexSignIns,
      if (switches != null) #switches: switches,
    }),
  );
  @override
  RemoteSourceFormState $make(CopyWithData data) => RemoteSourceFormState(
    saving: data.get(#saving, or: $value.saving),
    saved: data.get(#saved, or: $value.saved),
    signingIn: data.get(#signingIn, or: $value.signingIn),
    searching: data.get(#searching, or: $value.searching),
    error: data.get(#error, or: $value.error),
    results: data.get(#results, or: $value.results),
    plexSignIn: data.get(#plexSignIn, or: $value.plexSignIn),
    plexToken: data.get(#plexToken, or: $value.plexToken),
    plexSignIns: data.get(#plexSignIns, or: $value.plexSignIns),
    switches: data.get(#switches, or: $value.switches),
  );

  @override
  RemoteSourceFormStateCopyWith<$R2, RemoteSourceFormState, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _RemoteSourceFormStateCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

typedef _t$_R0<A, B, C> = ({A server, B token, C users});

class _t$_R0Mapper extends RecordMapperBase<_t$_R0> {
  static _t$_R0Mapper? _instance;
  _t$_R0Mapper._();

  static _t$_R0Mapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = _t$_R0Mapper._());
      MapperBase.addType(<A, B, C>(f) => f<({A server, B token, C users})>());
    }
    return _instance!;
  }

  static dynamic _$server(_t$_R0 v) => v.server;
  static dynamic _arg$server<A, B, C>(f) => f<A>();
  static const Field<_t$_R0, dynamic> _f$server = Field(
    'server',
    _$server,
    arg: _arg$server,
  );
  static dynamic _$token(_t$_R0 v) => v.token;
  static dynamic _arg$token<A, B, C>(f) => f<B>();
  static const Field<_t$_R0, dynamic> _f$token = Field(
    'token',
    _$token,
    arg: _arg$token,
  );
  static dynamic _$users(_t$_R0 v) => v.users;
  static dynamic _arg$users<A, B, C>(f) => f<C>();
  static const Field<_t$_R0, dynamic> _f$users = Field(
    'users',
    _$users,
    arg: _arg$users,
  );

  @override
  final MappableFields<_t$_R0> fields = const {
    #server: _f$server,
    #token: _f$token,
    #users: _f$users,
  };

  @override
  Function get typeFactory =>
      <A, B, C>(f) => f<_t$_R0<A, B, C>>();

  static _t$_R0<A, B, C> _instantiate<A, B, C>(DecodingData<_t$_R0> data) {
    return (
      server: data.dec(_f$server),
      token: data.dec(_f$token),
      users: data.dec(_f$users),
    );
  }

  @override
  final Function instantiate = _instantiate;

  static _t$_R0<A, B, C> fromMap<A, B, C>(Map<String, dynamic> map) {
    return ensureInitialized().decodeMap<_t$_R0<A, B, C>>(map);
  }

  static _t$_R0<A, B, C> fromJson<A, B, C>(String json) {
    return ensureInitialized().decodeJson<_t$_R0<A, B, C>>(json);
  }
}

