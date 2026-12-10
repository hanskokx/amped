// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
// ignore_for_file: type=lint
// ignore_for_file: invalid_use_of_protected_member
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter

part of 'notifications_bloc.dart';

class NotificationsEventMapper extends ClassMapperBase<NotificationsEvent> {
  NotificationsEventMapper._();

  static NotificationsEventMapper? _instance;
  static NotificationsEventMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = NotificationsEventMapper._());
      NotificationsStartedMapper.ensureInitialized();
      NotificationsEnabledChangedMapper.ensureInitialized();
      NotificationsNativeChangedMapper.ensureInitialized();
      NotificationsPositionChangedMapper.ensureInitialized();
      NotificationsEpisodeClickChangedMapper.ensureInitialized();
      NotificationsPlaybackChangedMapper.ensureInitialized();
      NotificationsHiddenMapper.ensureInitialized();
      NotificationsSkinModePickedMapper.ensureInitialized();
      NotificationsSkinModeChosenMapper.ensureInitialized();
      NotificationsSkinOptionChosenMapper.ensureInitialized();
      NotificationsAnnouncedMapper.ensureInitialized();
      NotificationsClickedMapper.ensureInitialized();
      NotificationsPopupExpiredMapper.ensureInitialized();
      NotificationsPopupGoneMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'NotificationsEvent';

  @override
  final MappableFields<NotificationsEvent> fields = const {};

  static NotificationsEvent _instantiate(DecodingData data) {
    throw MapperException.missingConstructor('NotificationsEvent');
  }

  @override
  final Function instantiate = _instantiate;
}

mixin NotificationsEventMappable {
  NotificationsEventCopyWith<
    NotificationsEvent,
    NotificationsEvent,
    NotificationsEvent
  >
  get copyWith;
}

abstract class NotificationsEventCopyWith<
  $R,
  $In extends NotificationsEvent,
  $Out
>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call();
  NotificationsEventCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class NotificationsStartedMapper extends ClassMapperBase<NotificationsStarted> {
  NotificationsStartedMapper._();

  static NotificationsStartedMapper? _instance;
  static NotificationsStartedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = NotificationsStartedMapper._());
      NotificationsEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'NotificationsStarted';

  @override
  final MappableFields<NotificationsStarted> fields = const {};

  static NotificationsStarted _instantiate(DecodingData data) {
    return NotificationsStarted();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin NotificationsStartedMappable {
  NotificationsStartedCopyWith<
    NotificationsStarted,
    NotificationsStarted,
    NotificationsStarted
  >
  get copyWith =>
      _NotificationsStartedCopyWithImpl<
        NotificationsStarted,
        NotificationsStarted
      >(this as NotificationsStarted, $identity, $identity);
  @override
  String toString() {
    return NotificationsStartedMapper.ensureInitialized().stringifyValue(
      this as NotificationsStarted,
    );
  }

  @override
  bool operator ==(Object other) {
    return NotificationsStartedMapper.ensureInitialized().equalsValue(
      this as NotificationsStarted,
      other,
    );
  }

  @override
  int get hashCode {
    return NotificationsStartedMapper.ensureInitialized().hashValue(
      this as NotificationsStarted,
    );
  }
}

extension NotificationsStartedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, NotificationsStarted, $Out> {
  NotificationsStartedCopyWith<$R, NotificationsStarted, $Out>
  get $asNotificationsStarted => $base.as(
    (v, t, t2) => _NotificationsStartedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class NotificationsStartedCopyWith<
  $R,
  $In extends NotificationsStarted,
  $Out
>
    implements NotificationsEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  NotificationsStartedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _NotificationsStartedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, NotificationsStarted, $Out>
    implements NotificationsStartedCopyWith<$R, NotificationsStarted, $Out> {
  _NotificationsStartedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<NotificationsStarted> $mapper =
      NotificationsStartedMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  NotificationsStarted $make(CopyWithData data) => NotificationsStarted();

  @override
  NotificationsStartedCopyWith<$R2, NotificationsStarted, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _NotificationsStartedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class NotificationsEnabledChangedMapper
    extends ClassMapperBase<NotificationsEnabledChanged> {
  NotificationsEnabledChangedMapper._();

  static NotificationsEnabledChangedMapper? _instance;
  static NotificationsEnabledChangedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = NotificationsEnabledChangedMapper._(),
      );
      NotificationsEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'NotificationsEnabledChanged';

  static bool? _$enabled(NotificationsEnabledChanged v) => v.enabled;
  static const Field<NotificationsEnabledChanged, bool> _f$enabled = Field(
    'enabled',
    _$enabled,
    opt: true,
  );

  @override
  final MappableFields<NotificationsEnabledChanged> fields = const {
    #enabled: _f$enabled,
  };

  static NotificationsEnabledChanged _instantiate(DecodingData data) {
    return NotificationsEnabledChanged(data.dec(_f$enabled));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin NotificationsEnabledChangedMappable {
  NotificationsEnabledChangedCopyWith<
    NotificationsEnabledChanged,
    NotificationsEnabledChanged,
    NotificationsEnabledChanged
  >
  get copyWith =>
      _NotificationsEnabledChangedCopyWithImpl<
        NotificationsEnabledChanged,
        NotificationsEnabledChanged
      >(this as NotificationsEnabledChanged, $identity, $identity);
  @override
  String toString() {
    return NotificationsEnabledChangedMapper.ensureInitialized().stringifyValue(
      this as NotificationsEnabledChanged,
    );
  }

  @override
  bool operator ==(Object other) {
    return NotificationsEnabledChangedMapper.ensureInitialized().equalsValue(
      this as NotificationsEnabledChanged,
      other,
    );
  }

  @override
  int get hashCode {
    return NotificationsEnabledChangedMapper.ensureInitialized().hashValue(
      this as NotificationsEnabledChanged,
    );
  }
}

extension NotificationsEnabledChangedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, NotificationsEnabledChanged, $Out> {
  NotificationsEnabledChangedCopyWith<$R, NotificationsEnabledChanged, $Out>
  get $asNotificationsEnabledChanged => $base.as(
    (v, t, t2) => _NotificationsEnabledChangedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class NotificationsEnabledChangedCopyWith<
  $R,
  $In extends NotificationsEnabledChanged,
  $Out
>
    implements NotificationsEventCopyWith<$R, $In, $Out> {
  @override
  $R call({bool? enabled});
  NotificationsEnabledChangedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _NotificationsEnabledChangedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, NotificationsEnabledChanged, $Out>
    implements
        NotificationsEnabledChangedCopyWith<
          $R,
          NotificationsEnabledChanged,
          $Out
        > {
  _NotificationsEnabledChangedCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<NotificationsEnabledChanged> $mapper =
      NotificationsEnabledChangedMapper.ensureInitialized();
  @override
  $R call({Object? enabled = $none}) =>
      $apply(FieldCopyWithData({if (enabled != $none) #enabled: enabled}));
  @override
  NotificationsEnabledChanged $make(CopyWithData data) =>
      NotificationsEnabledChanged(data.get(#enabled, or: $value.enabled));

  @override
  NotificationsEnabledChangedCopyWith<$R2, NotificationsEnabledChanged, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _NotificationsEnabledChangedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class NotificationsNativeChangedMapper
    extends ClassMapperBase<NotificationsNativeChanged> {
  NotificationsNativeChangedMapper._();

  static NotificationsNativeChangedMapper? _instance;
  static NotificationsNativeChangedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = NotificationsNativeChangedMapper._(),
      );
      NotificationsEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'NotificationsNativeChanged';

  static bool? _$enabled(NotificationsNativeChanged v) => v.enabled;
  static const Field<NotificationsNativeChanged, bool> _f$enabled = Field(
    'enabled',
    _$enabled,
    opt: true,
  );

  @override
  final MappableFields<NotificationsNativeChanged> fields = const {
    #enabled: _f$enabled,
  };

  static NotificationsNativeChanged _instantiate(DecodingData data) {
    return NotificationsNativeChanged(data.dec(_f$enabled));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin NotificationsNativeChangedMappable {
  NotificationsNativeChangedCopyWith<
    NotificationsNativeChanged,
    NotificationsNativeChanged,
    NotificationsNativeChanged
  >
  get copyWith =>
      _NotificationsNativeChangedCopyWithImpl<
        NotificationsNativeChanged,
        NotificationsNativeChanged
      >(this as NotificationsNativeChanged, $identity, $identity);
  @override
  String toString() {
    return NotificationsNativeChangedMapper.ensureInitialized().stringifyValue(
      this as NotificationsNativeChanged,
    );
  }

  @override
  bool operator ==(Object other) {
    return NotificationsNativeChangedMapper.ensureInitialized().equalsValue(
      this as NotificationsNativeChanged,
      other,
    );
  }

  @override
  int get hashCode {
    return NotificationsNativeChangedMapper.ensureInitialized().hashValue(
      this as NotificationsNativeChanged,
    );
  }
}

extension NotificationsNativeChangedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, NotificationsNativeChanged, $Out> {
  NotificationsNativeChangedCopyWith<$R, NotificationsNativeChanged, $Out>
  get $asNotificationsNativeChanged => $base.as(
    (v, t, t2) => _NotificationsNativeChangedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class NotificationsNativeChangedCopyWith<
  $R,
  $In extends NotificationsNativeChanged,
  $Out
>
    implements NotificationsEventCopyWith<$R, $In, $Out> {
  @override
  $R call({bool? enabled});
  NotificationsNativeChangedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _NotificationsNativeChangedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, NotificationsNativeChanged, $Out>
    implements
        NotificationsNativeChangedCopyWith<
          $R,
          NotificationsNativeChanged,
          $Out
        > {
  _NotificationsNativeChangedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<NotificationsNativeChanged> $mapper =
      NotificationsNativeChangedMapper.ensureInitialized();
  @override
  $R call({Object? enabled = $none}) =>
      $apply(FieldCopyWithData({if (enabled != $none) #enabled: enabled}));
  @override
  NotificationsNativeChanged $make(CopyWithData data) =>
      NotificationsNativeChanged(data.get(#enabled, or: $value.enabled));

  @override
  NotificationsNativeChangedCopyWith<$R2, NotificationsNativeChanged, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _NotificationsNativeChangedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class NotificationsPositionChangedMapper
    extends ClassMapperBase<NotificationsPositionChanged> {
  NotificationsPositionChangedMapper._();

  static NotificationsPositionChangedMapper? _instance;
  static NotificationsPositionChangedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = NotificationsPositionChangedMapper._(),
      );
      NotificationsEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'NotificationsPositionChanged';

  static NotificationPosition _$position(NotificationsPositionChanged v) =>
      v.position;
  static const Field<NotificationsPositionChanged, NotificationPosition>
  _f$position = Field('position', _$position);

  @override
  final MappableFields<NotificationsPositionChanged> fields = const {
    #position: _f$position,
  };

  static NotificationsPositionChanged _instantiate(DecodingData data) {
    return NotificationsPositionChanged(data.dec(_f$position));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin NotificationsPositionChangedMappable {
  NotificationsPositionChangedCopyWith<
    NotificationsPositionChanged,
    NotificationsPositionChanged,
    NotificationsPositionChanged
  >
  get copyWith =>
      _NotificationsPositionChangedCopyWithImpl<
        NotificationsPositionChanged,
        NotificationsPositionChanged
      >(this as NotificationsPositionChanged, $identity, $identity);
  @override
  String toString() {
    return NotificationsPositionChangedMapper.ensureInitialized()
        .stringifyValue(this as NotificationsPositionChanged);
  }

  @override
  bool operator ==(Object other) {
    return NotificationsPositionChangedMapper.ensureInitialized().equalsValue(
      this as NotificationsPositionChanged,
      other,
    );
  }

  @override
  int get hashCode {
    return NotificationsPositionChangedMapper.ensureInitialized().hashValue(
      this as NotificationsPositionChanged,
    );
  }
}

extension NotificationsPositionChangedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, NotificationsPositionChanged, $Out> {
  NotificationsPositionChangedCopyWith<$R, NotificationsPositionChanged, $Out>
  get $asNotificationsPositionChanged => $base.as(
    (v, t, t2) => _NotificationsPositionChangedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class NotificationsPositionChangedCopyWith<
  $R,
  $In extends NotificationsPositionChanged,
  $Out
>
    implements NotificationsEventCopyWith<$R, $In, $Out> {
  @override
  $R call({NotificationPosition? position});
  NotificationsPositionChangedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _NotificationsPositionChangedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, NotificationsPositionChanged, $Out>
    implements
        NotificationsPositionChangedCopyWith<
          $R,
          NotificationsPositionChanged,
          $Out
        > {
  _NotificationsPositionChangedCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<NotificationsPositionChanged> $mapper =
      NotificationsPositionChangedMapper.ensureInitialized();
  @override
  $R call({NotificationPosition? position}) =>
      $apply(FieldCopyWithData({if (position != null) #position: position}));
  @override
  NotificationsPositionChanged $make(CopyWithData data) =>
      NotificationsPositionChanged(data.get(#position, or: $value.position));

  @override
  NotificationsPositionChangedCopyWith<$R2, NotificationsPositionChanged, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _NotificationsPositionChangedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class NotificationsEpisodeClickChangedMapper
    extends ClassMapperBase<NotificationsEpisodeClickChanged> {
  NotificationsEpisodeClickChangedMapper._();

  static NotificationsEpisodeClickChangedMapper? _instance;
  static NotificationsEpisodeClickChangedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = NotificationsEpisodeClickChangedMapper._(),
      );
      NotificationsEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'NotificationsEpisodeClickChanged';

  static EpisodeClickAction _$action(NotificationsEpisodeClickChanged v) =>
      v.action;
  static const Field<NotificationsEpisodeClickChanged, EpisodeClickAction>
  _f$action = Field('action', _$action);

  @override
  final MappableFields<NotificationsEpisodeClickChanged> fields = const {
    #action: _f$action,
  };

  static NotificationsEpisodeClickChanged _instantiate(DecodingData data) {
    return NotificationsEpisodeClickChanged(data.dec(_f$action));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin NotificationsEpisodeClickChangedMappable {
  NotificationsEpisodeClickChangedCopyWith<
    NotificationsEpisodeClickChanged,
    NotificationsEpisodeClickChanged,
    NotificationsEpisodeClickChanged
  >
  get copyWith =>
      _NotificationsEpisodeClickChangedCopyWithImpl<
        NotificationsEpisodeClickChanged,
        NotificationsEpisodeClickChanged
      >(this as NotificationsEpisodeClickChanged, $identity, $identity);
  @override
  String toString() {
    return NotificationsEpisodeClickChangedMapper.ensureInitialized()
        .stringifyValue(this as NotificationsEpisodeClickChanged);
  }

  @override
  bool operator ==(Object other) {
    return NotificationsEpisodeClickChangedMapper.ensureInitialized()
        .equalsValue(this as NotificationsEpisodeClickChanged, other);
  }

  @override
  int get hashCode {
    return NotificationsEpisodeClickChangedMapper.ensureInitialized().hashValue(
      this as NotificationsEpisodeClickChanged,
    );
  }
}

extension NotificationsEpisodeClickChangedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, NotificationsEpisodeClickChanged, $Out> {
  NotificationsEpisodeClickChangedCopyWith<
    $R,
    NotificationsEpisodeClickChanged,
    $Out
  >
  get $asNotificationsEpisodeClickChanged => $base.as(
    (v, t, t2) =>
        _NotificationsEpisodeClickChangedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class NotificationsEpisodeClickChangedCopyWith<
  $R,
  $In extends NotificationsEpisodeClickChanged,
  $Out
>
    implements NotificationsEventCopyWith<$R, $In, $Out> {
  @override
  $R call({EpisodeClickAction? action});
  NotificationsEpisodeClickChangedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _NotificationsEpisodeClickChangedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, NotificationsEpisodeClickChanged, $Out>
    implements
        NotificationsEpisodeClickChangedCopyWith<
          $R,
          NotificationsEpisodeClickChanged,
          $Out
        > {
  _NotificationsEpisodeClickChangedCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<NotificationsEpisodeClickChanged> $mapper =
      NotificationsEpisodeClickChangedMapper.ensureInitialized();
  @override
  $R call({EpisodeClickAction? action}) =>
      $apply(FieldCopyWithData({if (action != null) #action: action}));
  @override
  NotificationsEpisodeClickChanged $make(CopyWithData data) =>
      NotificationsEpisodeClickChanged(data.get(#action, or: $value.action));

  @override
  NotificationsEpisodeClickChangedCopyWith<
    $R2,
    NotificationsEpisodeClickChanged,
    $Out2
  >
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _NotificationsEpisodeClickChangedCopyWithImpl<$R2, $Out2>(
        $value,
        $cast,
        t,
      );
}

class NotificationsPlaybackChangedMapper
    extends ClassMapperBase<NotificationsPlaybackChanged> {
  NotificationsPlaybackChangedMapper._();

  static NotificationsPlaybackChangedMapper? _instance;
  static NotificationsPlaybackChangedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = NotificationsPlaybackChangedMapper._(),
      );
      NotificationsEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'NotificationsPlaybackChanged';

  static Object? _$item(NotificationsPlaybackChanged v) => v.item;
  static const Field<NotificationsPlaybackChanged, Object> _f$item = Field(
    'item',
    _$item,
  );
  static bool _$playing(NotificationsPlaybackChanged v) => v.playing;
  static const Field<NotificationsPlaybackChanged, bool> _f$playing = Field(
    'playing',
    _$playing,
  );

  @override
  final MappableFields<NotificationsPlaybackChanged> fields = const {
    #item: _f$item,
    #playing: _f$playing,
  };

  static NotificationsPlaybackChanged _instantiate(DecodingData data) {
    return NotificationsPlaybackChanged(
      item: data.dec(_f$item),
      playing: data.dec(_f$playing),
    );
  }

  @override
  final Function instantiate = _instantiate;
}

mixin NotificationsPlaybackChangedMappable {
  NotificationsPlaybackChangedCopyWith<
    NotificationsPlaybackChanged,
    NotificationsPlaybackChanged,
    NotificationsPlaybackChanged
  >
  get copyWith =>
      _NotificationsPlaybackChangedCopyWithImpl<
        NotificationsPlaybackChanged,
        NotificationsPlaybackChanged
      >(this as NotificationsPlaybackChanged, $identity, $identity);
  @override
  String toString() {
    return NotificationsPlaybackChangedMapper.ensureInitialized()
        .stringifyValue(this as NotificationsPlaybackChanged);
  }

  @override
  bool operator ==(Object other) {
    return NotificationsPlaybackChangedMapper.ensureInitialized().equalsValue(
      this as NotificationsPlaybackChanged,
      other,
    );
  }

  @override
  int get hashCode {
    return NotificationsPlaybackChangedMapper.ensureInitialized().hashValue(
      this as NotificationsPlaybackChanged,
    );
  }
}

extension NotificationsPlaybackChangedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, NotificationsPlaybackChanged, $Out> {
  NotificationsPlaybackChangedCopyWith<$R, NotificationsPlaybackChanged, $Out>
  get $asNotificationsPlaybackChanged => $base.as(
    (v, t, t2) => _NotificationsPlaybackChangedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class NotificationsPlaybackChangedCopyWith<
  $R,
  $In extends NotificationsPlaybackChanged,
  $Out
>
    implements NotificationsEventCopyWith<$R, $In, $Out> {
  @override
  $R call({Object? item, bool? playing});
  NotificationsPlaybackChangedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _NotificationsPlaybackChangedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, NotificationsPlaybackChanged, $Out>
    implements
        NotificationsPlaybackChangedCopyWith<
          $R,
          NotificationsPlaybackChanged,
          $Out
        > {
  _NotificationsPlaybackChangedCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<NotificationsPlaybackChanged> $mapper =
      NotificationsPlaybackChangedMapper.ensureInitialized();
  @override
  $R call({Object? item = $none, bool? playing}) => $apply(
    FieldCopyWithData({
      if (item != $none) #item: item,
      if (playing != null) #playing: playing,
    }),
  );
  @override
  NotificationsPlaybackChanged $make(CopyWithData data) =>
      NotificationsPlaybackChanged(
        item: data.get(#item, or: $value.item),
        playing: data.get(#playing, or: $value.playing),
      );

  @override
  NotificationsPlaybackChangedCopyWith<$R2, NotificationsPlaybackChanged, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _NotificationsPlaybackChangedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class NotificationsHiddenMapper extends ClassMapperBase<NotificationsHidden> {
  NotificationsHiddenMapper._();

  static NotificationsHiddenMapper? _instance;
  static NotificationsHiddenMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = NotificationsHiddenMapper._());
      NotificationsEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'NotificationsHidden';

  @override
  final MappableFields<NotificationsHidden> fields = const {};

  static NotificationsHidden _instantiate(DecodingData data) {
    return NotificationsHidden();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin NotificationsHiddenMappable {
  NotificationsHiddenCopyWith<
    NotificationsHidden,
    NotificationsHidden,
    NotificationsHidden
  >
  get copyWith =>
      _NotificationsHiddenCopyWithImpl<
        NotificationsHidden,
        NotificationsHidden
      >(this as NotificationsHidden, $identity, $identity);
  @override
  String toString() {
    return NotificationsHiddenMapper.ensureInitialized().stringifyValue(
      this as NotificationsHidden,
    );
  }

  @override
  bool operator ==(Object other) {
    return NotificationsHiddenMapper.ensureInitialized().equalsValue(
      this as NotificationsHidden,
      other,
    );
  }

  @override
  int get hashCode {
    return NotificationsHiddenMapper.ensureInitialized().hashValue(
      this as NotificationsHidden,
    );
  }
}

extension NotificationsHiddenValueCopy<$R, $Out>
    on ObjectCopyWith<$R, NotificationsHidden, $Out> {
  NotificationsHiddenCopyWith<$R, NotificationsHidden, $Out>
  get $asNotificationsHidden => $base.as(
    (v, t, t2) => _NotificationsHiddenCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class NotificationsHiddenCopyWith<
  $R,
  $In extends NotificationsHidden,
  $Out
>
    implements NotificationsEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  NotificationsHiddenCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _NotificationsHiddenCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, NotificationsHidden, $Out>
    implements NotificationsHiddenCopyWith<$R, NotificationsHidden, $Out> {
  _NotificationsHiddenCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<NotificationsHidden> $mapper =
      NotificationsHiddenMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  NotificationsHidden $make(CopyWithData data) => NotificationsHidden();

  @override
  NotificationsHiddenCopyWith<$R2, NotificationsHidden, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _NotificationsHiddenCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class NotificationsSkinModePickedMapper
    extends ClassMapperBase<NotificationsSkinModePicked> {
  NotificationsSkinModePickedMapper._();

  static NotificationsSkinModePickedMapper? _instance;
  static NotificationsSkinModePickedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = NotificationsSkinModePickedMapper._(),
      );
      NotificationsEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'NotificationsSkinModePicked';

  @override
  final MappableFields<NotificationsSkinModePicked> fields = const {};

  static NotificationsSkinModePicked _instantiate(DecodingData data) {
    return NotificationsSkinModePicked();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin NotificationsSkinModePickedMappable {
  NotificationsSkinModePickedCopyWith<
    NotificationsSkinModePicked,
    NotificationsSkinModePicked,
    NotificationsSkinModePicked
  >
  get copyWith =>
      _NotificationsSkinModePickedCopyWithImpl<
        NotificationsSkinModePicked,
        NotificationsSkinModePicked
      >(this as NotificationsSkinModePicked, $identity, $identity);
  @override
  String toString() {
    return NotificationsSkinModePickedMapper.ensureInitialized().stringifyValue(
      this as NotificationsSkinModePicked,
    );
  }

  @override
  bool operator ==(Object other) {
    return NotificationsSkinModePickedMapper.ensureInitialized().equalsValue(
      this as NotificationsSkinModePicked,
      other,
    );
  }

  @override
  int get hashCode {
    return NotificationsSkinModePickedMapper.ensureInitialized().hashValue(
      this as NotificationsSkinModePicked,
    );
  }
}

extension NotificationsSkinModePickedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, NotificationsSkinModePicked, $Out> {
  NotificationsSkinModePickedCopyWith<$R, NotificationsSkinModePicked, $Out>
  get $asNotificationsSkinModePicked => $base.as(
    (v, t, t2) => _NotificationsSkinModePickedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class NotificationsSkinModePickedCopyWith<
  $R,
  $In extends NotificationsSkinModePicked,
  $Out
>
    implements NotificationsEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  NotificationsSkinModePickedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _NotificationsSkinModePickedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, NotificationsSkinModePicked, $Out>
    implements
        NotificationsSkinModePickedCopyWith<
          $R,
          NotificationsSkinModePicked,
          $Out
        > {
  _NotificationsSkinModePickedCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<NotificationsSkinModePicked> $mapper =
      NotificationsSkinModePickedMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  NotificationsSkinModePicked $make(CopyWithData data) =>
      NotificationsSkinModePicked();

  @override
  NotificationsSkinModePickedCopyWith<$R2, NotificationsSkinModePicked, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _NotificationsSkinModePickedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class NotificationsSkinModeChosenMapper
    extends ClassMapperBase<NotificationsSkinModeChosen> {
  NotificationsSkinModeChosenMapper._();

  static NotificationsSkinModeChosenMapper? _instance;
  static NotificationsSkinModeChosenMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = NotificationsSkinModeChosenMapper._(),
      );
      NotificationsEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'NotificationsSkinModeChosen';

  static SkinNotifierMode _$mode(NotificationsSkinModeChosen v) => v.mode;
  static const Field<NotificationsSkinModeChosen, SkinNotifierMode> _f$mode =
      Field('mode', _$mode);

  @override
  final MappableFields<NotificationsSkinModeChosen> fields = const {
    #mode: _f$mode,
  };

  static NotificationsSkinModeChosen _instantiate(DecodingData data) {
    return NotificationsSkinModeChosen(data.dec(_f$mode));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin NotificationsSkinModeChosenMappable {
  NotificationsSkinModeChosenCopyWith<
    NotificationsSkinModeChosen,
    NotificationsSkinModeChosen,
    NotificationsSkinModeChosen
  >
  get copyWith =>
      _NotificationsSkinModeChosenCopyWithImpl<
        NotificationsSkinModeChosen,
        NotificationsSkinModeChosen
      >(this as NotificationsSkinModeChosen, $identity, $identity);
  @override
  String toString() {
    return NotificationsSkinModeChosenMapper.ensureInitialized().stringifyValue(
      this as NotificationsSkinModeChosen,
    );
  }

  @override
  bool operator ==(Object other) {
    return NotificationsSkinModeChosenMapper.ensureInitialized().equalsValue(
      this as NotificationsSkinModeChosen,
      other,
    );
  }

  @override
  int get hashCode {
    return NotificationsSkinModeChosenMapper.ensureInitialized().hashValue(
      this as NotificationsSkinModeChosen,
    );
  }
}

extension NotificationsSkinModeChosenValueCopy<$R, $Out>
    on ObjectCopyWith<$R, NotificationsSkinModeChosen, $Out> {
  NotificationsSkinModeChosenCopyWith<$R, NotificationsSkinModeChosen, $Out>
  get $asNotificationsSkinModeChosen => $base.as(
    (v, t, t2) => _NotificationsSkinModeChosenCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class NotificationsSkinModeChosenCopyWith<
  $R,
  $In extends NotificationsSkinModeChosen,
  $Out
>
    implements NotificationsEventCopyWith<$R, $In, $Out> {
  @override
  $R call({SkinNotifierMode? mode});
  NotificationsSkinModeChosenCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _NotificationsSkinModeChosenCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, NotificationsSkinModeChosen, $Out>
    implements
        NotificationsSkinModeChosenCopyWith<
          $R,
          NotificationsSkinModeChosen,
          $Out
        > {
  _NotificationsSkinModeChosenCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<NotificationsSkinModeChosen> $mapper =
      NotificationsSkinModeChosenMapper.ensureInitialized();
  @override
  $R call({SkinNotifierMode? mode}) =>
      $apply(FieldCopyWithData({if (mode != null) #mode: mode}));
  @override
  NotificationsSkinModeChosen $make(CopyWithData data) =>
      NotificationsSkinModeChosen(data.get(#mode, or: $value.mode));

  @override
  NotificationsSkinModeChosenCopyWith<$R2, NotificationsSkinModeChosen, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _NotificationsSkinModeChosenCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class NotificationsSkinOptionChosenMapper
    extends ClassMapperBase<NotificationsSkinOptionChosen> {
  NotificationsSkinOptionChosenMapper._();

  static NotificationsSkinOptionChosenMapper? _instance;
  static NotificationsSkinOptionChosenMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = NotificationsSkinOptionChosenMapper._(),
      );
      NotificationsEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'NotificationsSkinOptionChosen';

  static String _$name(NotificationsSkinOptionChosen v) => v.name;
  static const Field<NotificationsSkinOptionChosen, String> _f$name = Field(
    'name',
    _$name,
  );
  static String _$value(NotificationsSkinOptionChosen v) => v.value;
  static const Field<NotificationsSkinOptionChosen, String> _f$value = Field(
    'value',
    _$value,
  );

  @override
  final MappableFields<NotificationsSkinOptionChosen> fields = const {
    #name: _f$name,
    #value: _f$value,
  };

  static NotificationsSkinOptionChosen _instantiate(DecodingData data) {
    return NotificationsSkinOptionChosen(data.dec(_f$name), data.dec(_f$value));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin NotificationsSkinOptionChosenMappable {
  NotificationsSkinOptionChosenCopyWith<
    NotificationsSkinOptionChosen,
    NotificationsSkinOptionChosen,
    NotificationsSkinOptionChosen
  >
  get copyWith =>
      _NotificationsSkinOptionChosenCopyWithImpl<
        NotificationsSkinOptionChosen,
        NotificationsSkinOptionChosen
      >(this as NotificationsSkinOptionChosen, $identity, $identity);
  @override
  String toString() {
    return NotificationsSkinOptionChosenMapper.ensureInitialized()
        .stringifyValue(this as NotificationsSkinOptionChosen);
  }

  @override
  bool operator ==(Object other) {
    return NotificationsSkinOptionChosenMapper.ensureInitialized().equalsValue(
      this as NotificationsSkinOptionChosen,
      other,
    );
  }

  @override
  int get hashCode {
    return NotificationsSkinOptionChosenMapper.ensureInitialized().hashValue(
      this as NotificationsSkinOptionChosen,
    );
  }
}

extension NotificationsSkinOptionChosenValueCopy<$R, $Out>
    on ObjectCopyWith<$R, NotificationsSkinOptionChosen, $Out> {
  NotificationsSkinOptionChosenCopyWith<$R, NotificationsSkinOptionChosen, $Out>
  get $asNotificationsSkinOptionChosen => $base.as(
    (v, t, t2) =>
        _NotificationsSkinOptionChosenCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class NotificationsSkinOptionChosenCopyWith<
  $R,
  $In extends NotificationsSkinOptionChosen,
  $Out
>
    implements NotificationsEventCopyWith<$R, $In, $Out> {
  @override
  $R call({String? name, String? value});
  NotificationsSkinOptionChosenCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _NotificationsSkinOptionChosenCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, NotificationsSkinOptionChosen, $Out>
    implements
        NotificationsSkinOptionChosenCopyWith<
          $R,
          NotificationsSkinOptionChosen,
          $Out
        > {
  _NotificationsSkinOptionChosenCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<NotificationsSkinOptionChosen> $mapper =
      NotificationsSkinOptionChosenMapper.ensureInitialized();
  @override
  $R call({String? name, String? value}) => $apply(
    FieldCopyWithData({
      if (name != null) #name: name,
      if (value != null) #value: value,
    }),
  );
  @override
  NotificationsSkinOptionChosen $make(CopyWithData data) =>
      NotificationsSkinOptionChosen(
        data.get(#name, or: $value.name),
        data.get(#value, or: $value.value),
      );

  @override
  NotificationsSkinOptionChosenCopyWith<
    $R2,
    NotificationsSkinOptionChosen,
    $Out2
  >
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _NotificationsSkinOptionChosenCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class NotificationsAnnouncedMapper
    extends ClassMapperBase<NotificationsAnnounced> {
  NotificationsAnnouncedMapper._();

  static NotificationsAnnouncedMapper? _instance;
  static NotificationsAnnouncedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = NotificationsAnnouncedMapper._());
      NotificationsEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'NotificationsAnnounced';

  static String _$title(NotificationsAnnounced v) => v.title;
  static const Field<NotificationsAnnounced, String> _f$title = Field(
    'title',
    _$title,
  );
  static String _$body(NotificationsAnnounced v) => v.body;
  static const Field<NotificationsAnnounced, String> _f$body = Field(
    'body',
    _$body,
  );
  static Uint8List? _$artwork(NotificationsAnnounced v) => v.artwork;
  static const Field<NotificationsAnnounced, Uint8List> _f$artwork = Field(
    'artwork',
    _$artwork,
    opt: true,
  );
  static List<String> _$episodes(NotificationsAnnounced v) => v.episodes;
  static const Field<NotificationsAnnounced, List<String>> _f$episodes = Field(
    'episodes',
    _$episodes,
    opt: true,
    def: const [],
  );

  @override
  final MappableFields<NotificationsAnnounced> fields = const {
    #title: _f$title,
    #body: _f$body,
    #artwork: _f$artwork,
    #episodes: _f$episodes,
  };

  static NotificationsAnnounced _instantiate(DecodingData data) {
    return NotificationsAnnounced(
      title: data.dec(_f$title),
      body: data.dec(_f$body),
      artwork: data.dec(_f$artwork),
      episodes: data.dec(_f$episodes),
    );
  }

  @override
  final Function instantiate = _instantiate;
}

mixin NotificationsAnnouncedMappable {
  NotificationsAnnouncedCopyWith<
    NotificationsAnnounced,
    NotificationsAnnounced,
    NotificationsAnnounced
  >
  get copyWith =>
      _NotificationsAnnouncedCopyWithImpl<
        NotificationsAnnounced,
        NotificationsAnnounced
      >(this as NotificationsAnnounced, $identity, $identity);
  @override
  String toString() {
    return NotificationsAnnouncedMapper.ensureInitialized().stringifyValue(
      this as NotificationsAnnounced,
    );
  }

  @override
  bool operator ==(Object other) {
    return NotificationsAnnouncedMapper.ensureInitialized().equalsValue(
      this as NotificationsAnnounced,
      other,
    );
  }

  @override
  int get hashCode {
    return NotificationsAnnouncedMapper.ensureInitialized().hashValue(
      this as NotificationsAnnounced,
    );
  }
}

extension NotificationsAnnouncedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, NotificationsAnnounced, $Out> {
  NotificationsAnnouncedCopyWith<$R, NotificationsAnnounced, $Out>
  get $asNotificationsAnnounced => $base.as(
    (v, t, t2) => _NotificationsAnnouncedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class NotificationsAnnouncedCopyWith<
  $R,
  $In extends NotificationsAnnounced,
  $Out
>
    implements NotificationsEventCopyWith<$R, $In, $Out> {
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>> get episodes;
  @override
  $R call({
    String? title,
    String? body,
    Uint8List? artwork,
    List<String>? episodes,
  });
  NotificationsAnnouncedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _NotificationsAnnouncedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, NotificationsAnnounced, $Out>
    implements
        NotificationsAnnouncedCopyWith<$R, NotificationsAnnounced, $Out> {
  _NotificationsAnnouncedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<NotificationsAnnounced> $mapper =
      NotificationsAnnouncedMapper.ensureInitialized();
  @override
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>> get episodes =>
      ListCopyWith(
        $value.episodes,
        (v, t) => ObjectCopyWith(v, $identity, t),
        (v) => call(episodes: v),
      );
  @override
  $R call({
    String? title,
    String? body,
    Object? artwork = $none,
    List<String>? episodes,
  }) => $apply(
    FieldCopyWithData({
      if (title != null) #title: title,
      if (body != null) #body: body,
      if (artwork != $none) #artwork: artwork,
      if (episodes != null) #episodes: episodes,
    }),
  );
  @override
  NotificationsAnnounced $make(CopyWithData data) => NotificationsAnnounced(
    title: data.get(#title, or: $value.title),
    body: data.get(#body, or: $value.body),
    artwork: data.get(#artwork, or: $value.artwork),
    episodes: data.get(#episodes, or: $value.episodes),
  );

  @override
  NotificationsAnnouncedCopyWith<$R2, NotificationsAnnounced, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _NotificationsAnnouncedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class NotificationsClickedMapper extends ClassMapperBase<NotificationsClicked> {
  NotificationsClickedMapper._();

  static NotificationsClickedMapper? _instance;
  static NotificationsClickedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = NotificationsClickedMapper._());
      NotificationsEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'NotificationsClicked';

  static List<String> _$locations(NotificationsClicked v) => v.locations;
  static const Field<NotificationsClicked, List<String>> _f$locations = Field(
    'locations',
    _$locations,
  );

  @override
  final MappableFields<NotificationsClicked> fields = const {
    #locations: _f$locations,
  };

  static NotificationsClicked _instantiate(DecodingData data) {
    return NotificationsClicked(data.dec(_f$locations));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin NotificationsClickedMappable {
  NotificationsClickedCopyWith<
    NotificationsClicked,
    NotificationsClicked,
    NotificationsClicked
  >
  get copyWith =>
      _NotificationsClickedCopyWithImpl<
        NotificationsClicked,
        NotificationsClicked
      >(this as NotificationsClicked, $identity, $identity);
  @override
  String toString() {
    return NotificationsClickedMapper.ensureInitialized().stringifyValue(
      this as NotificationsClicked,
    );
  }

  @override
  bool operator ==(Object other) {
    return NotificationsClickedMapper.ensureInitialized().equalsValue(
      this as NotificationsClicked,
      other,
    );
  }

  @override
  int get hashCode {
    return NotificationsClickedMapper.ensureInitialized().hashValue(
      this as NotificationsClicked,
    );
  }
}

extension NotificationsClickedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, NotificationsClicked, $Out> {
  NotificationsClickedCopyWith<$R, NotificationsClicked, $Out>
  get $asNotificationsClicked => $base.as(
    (v, t, t2) => _NotificationsClickedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class NotificationsClickedCopyWith<
  $R,
  $In extends NotificationsClicked,
  $Out
>
    implements NotificationsEventCopyWith<$R, $In, $Out> {
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>> get locations;
  @override
  $R call({List<String>? locations});
  NotificationsClickedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _NotificationsClickedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, NotificationsClicked, $Out>
    implements NotificationsClickedCopyWith<$R, NotificationsClicked, $Out> {
  _NotificationsClickedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<NotificationsClicked> $mapper =
      NotificationsClickedMapper.ensureInitialized();
  @override
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>> get locations =>
      ListCopyWith(
        $value.locations,
        (v, t) => ObjectCopyWith(v, $identity, t),
        (v) => call(locations: v),
      );
  @override
  $R call({List<String>? locations}) =>
      $apply(FieldCopyWithData({if (locations != null) #locations: locations}));
  @override
  NotificationsClicked $make(CopyWithData data) =>
      NotificationsClicked(data.get(#locations, or: $value.locations));

  @override
  NotificationsClickedCopyWith<$R2, NotificationsClicked, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _NotificationsClickedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class NotificationsPopupExpiredMapper
    extends ClassMapperBase<NotificationsPopupExpired> {
  NotificationsPopupExpiredMapper._();

  static NotificationsPopupExpiredMapper? _instance;
  static NotificationsPopupExpiredMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = NotificationsPopupExpiredMapper._(),
      );
      NotificationsEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'NotificationsPopupExpired';

  @override
  final MappableFields<NotificationsPopupExpired> fields = const {};

  static NotificationsPopupExpired _instantiate(DecodingData data) {
    return NotificationsPopupExpired();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin NotificationsPopupExpiredMappable {
  NotificationsPopupExpiredCopyWith<
    NotificationsPopupExpired,
    NotificationsPopupExpired,
    NotificationsPopupExpired
  >
  get copyWith =>
      _NotificationsPopupExpiredCopyWithImpl<
        NotificationsPopupExpired,
        NotificationsPopupExpired
      >(this as NotificationsPopupExpired, $identity, $identity);
  @override
  String toString() {
    return NotificationsPopupExpiredMapper.ensureInitialized().stringifyValue(
      this as NotificationsPopupExpired,
    );
  }

  @override
  bool operator ==(Object other) {
    return NotificationsPopupExpiredMapper.ensureInitialized().equalsValue(
      this as NotificationsPopupExpired,
      other,
    );
  }

  @override
  int get hashCode {
    return NotificationsPopupExpiredMapper.ensureInitialized().hashValue(
      this as NotificationsPopupExpired,
    );
  }
}

extension NotificationsPopupExpiredValueCopy<$R, $Out>
    on ObjectCopyWith<$R, NotificationsPopupExpired, $Out> {
  NotificationsPopupExpiredCopyWith<$R, NotificationsPopupExpired, $Out>
  get $asNotificationsPopupExpired => $base.as(
    (v, t, t2) => _NotificationsPopupExpiredCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class NotificationsPopupExpiredCopyWith<
  $R,
  $In extends NotificationsPopupExpired,
  $Out
>
    implements NotificationsEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  NotificationsPopupExpiredCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _NotificationsPopupExpiredCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, NotificationsPopupExpired, $Out>
    implements
        NotificationsPopupExpiredCopyWith<$R, NotificationsPopupExpired, $Out> {
  _NotificationsPopupExpiredCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<NotificationsPopupExpired> $mapper =
      NotificationsPopupExpiredMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  NotificationsPopupExpired $make(CopyWithData data) =>
      NotificationsPopupExpired();

  @override
  NotificationsPopupExpiredCopyWith<$R2, NotificationsPopupExpired, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _NotificationsPopupExpiredCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class NotificationsPopupGoneMapper
    extends ClassMapperBase<NotificationsPopupGone> {
  NotificationsPopupGoneMapper._();

  static NotificationsPopupGoneMapper? _instance;
  static NotificationsPopupGoneMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = NotificationsPopupGoneMapper._());
      NotificationsEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'NotificationsPopupGone';

  @override
  final MappableFields<NotificationsPopupGone> fields = const {};

  static NotificationsPopupGone _instantiate(DecodingData data) {
    return NotificationsPopupGone();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin NotificationsPopupGoneMappable {
  NotificationsPopupGoneCopyWith<
    NotificationsPopupGone,
    NotificationsPopupGone,
    NotificationsPopupGone
  >
  get copyWith =>
      _NotificationsPopupGoneCopyWithImpl<
        NotificationsPopupGone,
        NotificationsPopupGone
      >(this as NotificationsPopupGone, $identity, $identity);
  @override
  String toString() {
    return NotificationsPopupGoneMapper.ensureInitialized().stringifyValue(
      this as NotificationsPopupGone,
    );
  }

  @override
  bool operator ==(Object other) {
    return NotificationsPopupGoneMapper.ensureInitialized().equalsValue(
      this as NotificationsPopupGone,
      other,
    );
  }

  @override
  int get hashCode {
    return NotificationsPopupGoneMapper.ensureInitialized().hashValue(
      this as NotificationsPopupGone,
    );
  }
}

extension NotificationsPopupGoneValueCopy<$R, $Out>
    on ObjectCopyWith<$R, NotificationsPopupGone, $Out> {
  NotificationsPopupGoneCopyWith<$R, NotificationsPopupGone, $Out>
  get $asNotificationsPopupGone => $base.as(
    (v, t, t2) => _NotificationsPopupGoneCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class NotificationsPopupGoneCopyWith<
  $R,
  $In extends NotificationsPopupGone,
  $Out
>
    implements NotificationsEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  NotificationsPopupGoneCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _NotificationsPopupGoneCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, NotificationsPopupGone, $Out>
    implements
        NotificationsPopupGoneCopyWith<$R, NotificationsPopupGone, $Out> {
  _NotificationsPopupGoneCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<NotificationsPopupGone> $mapper =
      NotificationsPopupGoneMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  NotificationsPopupGone $make(CopyWithData data) => NotificationsPopupGone();

  @override
  NotificationsPopupGoneCopyWith<$R2, NotificationsPopupGone, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _NotificationsPopupGoneCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class NotificationsStateMapper extends ClassMapperBase<NotificationsState> {
  NotificationsStateMapper._();

  static NotificationsStateMapper? _instance;
  static NotificationsStateMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = NotificationsStateMapper._());
    }
    return _instance!;
  }

  @override
  final String id = 'NotificationsState';

  static bool _$enabledSetting(NotificationsState v) => v.enabledSetting;
  static const Field<NotificationsState, bool> _f$enabledSetting = Field(
    'enabledSetting',
    _$enabledSetting,
    opt: true,
    def: true,
  );
  static bool _$native(NotificationsState v) => v.native;
  static const Field<NotificationsState, bool> _f$native = Field(
    'native',
    _$native,
    opt: true,
    def: false,
  );
  static NotificationPosition _$position(NotificationsState v) => v.position;
  static const Field<NotificationsState, NotificationPosition> _f$position =
      Field(
        'position',
        _$position,
        opt: true,
        def: NotificationPosition.bottomRight,
      );
  static EpisodeClickAction _$episodeClick(NotificationsState v) =>
      v.episodeClick;
  static const Field<NotificationsState, EpisodeClickAction> _f$episodeClick =
      Field(
        'episodeClick',
        _$episodeClick,
        opt: true,
        def: EpisodeClickAction.nothing,
      );
  static bool _$shown(NotificationsState v) => v.shown;
  static const Field<NotificationsState, bool> _f$shown = Field(
    'shown',
    _$shown,
    opt: true,
    def: false,
  );
  static bool _$revealed(NotificationsState v) => v.revealed;
  static const Field<NotificationsState, bool> _f$revealed = Field(
    'revealed',
    _$revealed,
    opt: true,
    def: false,
  );
  static SkinNotifierMode _$modeBeforeOff(NotificationsState v) =>
      v.modeBeforeOff;
  static const Field<NotificationsState, SkinNotifierMode> _f$modeBeforeOff =
      Field(
        'modeBeforeOff',
        _$modeBeforeOff,
        opt: true,
        def: SkinNotifierMode.always,
      );
  static int _$revision(NotificationsState v) => v.revision;
  static const Field<NotificationsState, int> _f$revision = Field(
    'revision',
    _$revision,
    opt: true,
    def: 0,
  );

  @override
  final MappableFields<NotificationsState> fields = const {
    #enabledSetting: _f$enabledSetting,
    #native: _f$native,
    #position: _f$position,
    #episodeClick: _f$episodeClick,
    #shown: _f$shown,
    #revealed: _f$revealed,
    #modeBeforeOff: _f$modeBeforeOff,
    #revision: _f$revision,
  };

  static NotificationsState _instantiate(DecodingData data) {
    return NotificationsState(
      enabledSetting: data.dec(_f$enabledSetting),
      native: data.dec(_f$native),
      position: data.dec(_f$position),
      episodeClick: data.dec(_f$episodeClick),
      shown: data.dec(_f$shown),
      revealed: data.dec(_f$revealed),
      modeBeforeOff: data.dec(_f$modeBeforeOff),
      revision: data.dec(_f$revision),
    );
  }

  @override
  final Function instantiate = _instantiate;
}

mixin NotificationsStateMappable {
  NotificationsStateCopyWith<
    NotificationsState,
    NotificationsState,
    NotificationsState
  >
  get copyWith =>
      _NotificationsStateCopyWithImpl<NotificationsState, NotificationsState>(
        this as NotificationsState,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return NotificationsStateMapper.ensureInitialized().stringifyValue(
      this as NotificationsState,
    );
  }

  @override
  bool operator ==(Object other) {
    return NotificationsStateMapper.ensureInitialized().equalsValue(
      this as NotificationsState,
      other,
    );
  }

  @override
  int get hashCode {
    return NotificationsStateMapper.ensureInitialized().hashValue(
      this as NotificationsState,
    );
  }
}

extension NotificationsStateValueCopy<$R, $Out>
    on ObjectCopyWith<$R, NotificationsState, $Out> {
  NotificationsStateCopyWith<$R, NotificationsState, $Out>
  get $asNotificationsState => $base.as(
    (v, t, t2) => _NotificationsStateCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class NotificationsStateCopyWith<
  $R,
  $In extends NotificationsState,
  $Out
>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call({
    bool? enabledSetting,
    bool? native,
    NotificationPosition? position,
    EpisodeClickAction? episodeClick,
    bool? shown,
    bool? revealed,
    SkinNotifierMode? modeBeforeOff,
    int? revision,
  });
  NotificationsStateCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _NotificationsStateCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, NotificationsState, $Out>
    implements NotificationsStateCopyWith<$R, NotificationsState, $Out> {
  _NotificationsStateCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<NotificationsState> $mapper =
      NotificationsStateMapper.ensureInitialized();
  @override
  $R call({
    bool? enabledSetting,
    bool? native,
    NotificationPosition? position,
    EpisodeClickAction? episodeClick,
    bool? shown,
    bool? revealed,
    SkinNotifierMode? modeBeforeOff,
    int? revision,
  }) => $apply(
    FieldCopyWithData({
      if (enabledSetting != null) #enabledSetting: enabledSetting,
      if (native != null) #native: native,
      if (position != null) #position: position,
      if (episodeClick != null) #episodeClick: episodeClick,
      if (shown != null) #shown: shown,
      if (revealed != null) #revealed: revealed,
      if (modeBeforeOff != null) #modeBeforeOff: modeBeforeOff,
      if (revision != null) #revision: revision,
    }),
  );
  @override
  NotificationsState $make(CopyWithData data) => NotificationsState(
    enabledSetting: data.get(#enabledSetting, or: $value.enabledSetting),
    native: data.get(#native, or: $value.native),
    position: data.get(#position, or: $value.position),
    episodeClick: data.get(#episodeClick, or: $value.episodeClick),
    shown: data.get(#shown, or: $value.shown),
    revealed: data.get(#revealed, or: $value.revealed),
    modeBeforeOff: data.get(#modeBeforeOff, or: $value.modeBeforeOff),
    revision: data.get(#revision, or: $value.revision),
  );

  @override
  NotificationsStateCopyWith<$R2, NotificationsState, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _NotificationsStateCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

