// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
// ignore_for_file: type=lint
// ignore_for_file: invalid_use_of_protected_member
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter

part of 'playlist_search.dart';

class PlaylistMatchMapper extends ClassMapperBase<PlaylistMatch> {
  PlaylistMatchMapper._();

  static PlaylistMatchMapper? _instance;
  static PlaylistMatchMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = PlaylistMatchMapper._());
    }
    return _instance!;
  }

  @override
  final String id = 'PlaylistMatch';

  static int _$index(PlaylistMatch v) => v.index;
  static const Field<PlaylistMatch, int> _f$index = Field('index', _$index);
  static int _$score(PlaylistMatch v) => v.score;
  static const Field<PlaylistMatch, int> _f$score = Field('score', _$score);

  @override
  final MappableFields<PlaylistMatch> fields = const {
    #index: _f$index,
    #score: _f$score,
  };

  static PlaylistMatch _instantiate(DecodingData data) {
    return PlaylistMatch(data.dec(_f$index), data.dec(_f$score));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin PlaylistMatchMappable {
  PlaylistMatchCopyWith<PlaylistMatch, PlaylistMatch, PlaylistMatch>
  get copyWith => _PlaylistMatchCopyWithImpl<PlaylistMatch, PlaylistMatch>(
    this as PlaylistMatch,
    $identity,
    $identity,
  );
  @override
  String toString() {
    return PlaylistMatchMapper.ensureInitialized().stringifyValue(
      this as PlaylistMatch,
    );
  }

  @override
  bool operator ==(Object other) {
    return PlaylistMatchMapper.ensureInitialized().equalsValue(
      this as PlaylistMatch,
      other,
    );
  }

  @override
  int get hashCode {
    return PlaylistMatchMapper.ensureInitialized().hashValue(
      this as PlaylistMatch,
    );
  }
}

extension PlaylistMatchValueCopy<$R, $Out>
    on ObjectCopyWith<$R, PlaylistMatch, $Out> {
  PlaylistMatchCopyWith<$R, PlaylistMatch, $Out> get $asPlaylistMatch =>
      $base.as((v, t, t2) => _PlaylistMatchCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class PlaylistMatchCopyWith<$R, $In extends PlaylistMatch, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call({int? index, int? score});
  PlaylistMatchCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(Then<$Out2, $R2> t);
}

class _PlaylistMatchCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, PlaylistMatch, $Out>
    implements PlaylistMatchCopyWith<$R, PlaylistMatch, $Out> {
  _PlaylistMatchCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<PlaylistMatch> $mapper =
      PlaylistMatchMapper.ensureInitialized();
  @override
  $R call({int? index, int? score}) => $apply(
    FieldCopyWithData({
      if (index != null) #index: index,
      if (score != null) #score: score,
    }),
  );
  @override
  PlaylistMatch $make(CopyWithData data) => PlaylistMatch(
    data.get(#index, or: $value.index),
    data.get(#score, or: $value.score),
  );

  @override
  PlaylistMatchCopyWith<$R2, PlaylistMatch, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _PlaylistMatchCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

