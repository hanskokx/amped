// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
// ignore_for_file: type=lint
// ignore_for_file: invalid_use_of_protected_member
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter

part of 'file_info_bloc.dart';

class FileInfoEventMapper extends ClassMapperBase<FileInfoEvent> {
  FileInfoEventMapper._();

  static FileInfoEventMapper? _instance;
  static FileInfoEventMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = FileInfoEventMapper._());
      FileInfoStartedMapper.ensureInitialized();
      FileInfoPictureLoadRequestedMapper.ensureInitialized();
      FileInfoPictureDownloadRequestedMapper.ensureInitialized();
      FileInfoPictureSelectedMapper.ensureInitialized();
      FileInfoPictureTypeChangedMapper.ensureInitialized();
      FileInfoPictureDeletedMapper.ensureInitialized();
      FileInfoPictureExportedMapper.ensureInitialized();
      FileInfoLookupAppliedMapper.ensureInitialized();
      FileInfoSaveRequestedMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'FileInfoEvent';

  @override
  final MappableFields<FileInfoEvent> fields = const {};

  static FileInfoEvent _instantiate(DecodingData data) {
    throw MapperException.missingConstructor('FileInfoEvent');
  }

  @override
  final Function instantiate = _instantiate;
}

mixin FileInfoEventMappable {
  FileInfoEventCopyWith<FileInfoEvent, FileInfoEvent, FileInfoEvent>
  get copyWith;
}

abstract class FileInfoEventCopyWith<$R, $In extends FileInfoEvent, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call();
  FileInfoEventCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(Then<$Out2, $R2> t);
}

class FileInfoStartedMapper extends ClassMapperBase<FileInfoStarted> {
  FileInfoStartedMapper._();

  static FileInfoStartedMapper? _instance;
  static FileInfoStartedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = FileInfoStartedMapper._());
      FileInfoEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'FileInfoStarted';

  @override
  final MappableFields<FileInfoStarted> fields = const {};

  static FileInfoStarted _instantiate(DecodingData data) {
    return FileInfoStarted();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin FileInfoStartedMappable {
  FileInfoStartedCopyWith<FileInfoStarted, FileInfoStarted, FileInfoStarted>
  get copyWith =>
      _FileInfoStartedCopyWithImpl<FileInfoStarted, FileInfoStarted>(
        this as FileInfoStarted,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return FileInfoStartedMapper.ensureInitialized().stringifyValue(
      this as FileInfoStarted,
    );
  }

  @override
  bool operator ==(Object other) {
    return FileInfoStartedMapper.ensureInitialized().equalsValue(
      this as FileInfoStarted,
      other,
    );
  }

  @override
  int get hashCode {
    return FileInfoStartedMapper.ensureInitialized().hashValue(
      this as FileInfoStarted,
    );
  }
}

extension FileInfoStartedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, FileInfoStarted, $Out> {
  FileInfoStartedCopyWith<$R, FileInfoStarted, $Out> get $asFileInfoStarted =>
      $base.as((v, t, t2) => _FileInfoStartedCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class FileInfoStartedCopyWith<$R, $In extends FileInfoStarted, $Out>
    implements FileInfoEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  FileInfoStartedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _FileInfoStartedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, FileInfoStarted, $Out>
    implements FileInfoStartedCopyWith<$R, FileInfoStarted, $Out> {
  _FileInfoStartedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<FileInfoStarted> $mapper =
      FileInfoStartedMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  FileInfoStarted $make(CopyWithData data) => FileInfoStarted();

  @override
  FileInfoStartedCopyWith<$R2, FileInfoStarted, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _FileInfoStartedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class FileInfoPictureLoadRequestedMapper
    extends ClassMapperBase<FileInfoPictureLoadRequested> {
  FileInfoPictureLoadRequestedMapper._();

  static FileInfoPictureLoadRequestedMapper? _instance;
  static FileInfoPictureLoadRequestedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = FileInfoPictureLoadRequestedMapper._(),
      );
      FileInfoEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'FileInfoPictureLoadRequested';

  static bool _$replaceSelected(FileInfoPictureLoadRequested v) =>
      v.replaceSelected;
  static const Field<FileInfoPictureLoadRequested, bool> _f$replaceSelected =
      Field('replaceSelected', _$replaceSelected);

  @override
  final MappableFields<FileInfoPictureLoadRequested> fields = const {
    #replaceSelected: _f$replaceSelected,
  };

  static FileInfoPictureLoadRequested _instantiate(DecodingData data) {
    return FileInfoPictureLoadRequested(
      replaceSelected: data.dec(_f$replaceSelected),
    );
  }

  @override
  final Function instantiate = _instantiate;
}

mixin FileInfoPictureLoadRequestedMappable {
  FileInfoPictureLoadRequestedCopyWith<
    FileInfoPictureLoadRequested,
    FileInfoPictureLoadRequested,
    FileInfoPictureLoadRequested
  >
  get copyWith =>
      _FileInfoPictureLoadRequestedCopyWithImpl<
        FileInfoPictureLoadRequested,
        FileInfoPictureLoadRequested
      >(this as FileInfoPictureLoadRequested, $identity, $identity);
  @override
  String toString() {
    return FileInfoPictureLoadRequestedMapper.ensureInitialized()
        .stringifyValue(this as FileInfoPictureLoadRequested);
  }

  @override
  bool operator ==(Object other) {
    return FileInfoPictureLoadRequestedMapper.ensureInitialized().equalsValue(
      this as FileInfoPictureLoadRequested,
      other,
    );
  }

  @override
  int get hashCode {
    return FileInfoPictureLoadRequestedMapper.ensureInitialized().hashValue(
      this as FileInfoPictureLoadRequested,
    );
  }
}

extension FileInfoPictureLoadRequestedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, FileInfoPictureLoadRequested, $Out> {
  FileInfoPictureLoadRequestedCopyWith<$R, FileInfoPictureLoadRequested, $Out>
  get $asFileInfoPictureLoadRequested => $base.as(
    (v, t, t2) => _FileInfoPictureLoadRequestedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class FileInfoPictureLoadRequestedCopyWith<
  $R,
  $In extends FileInfoPictureLoadRequested,
  $Out
>
    implements FileInfoEventCopyWith<$R, $In, $Out> {
  @override
  $R call({bool? replaceSelected});
  FileInfoPictureLoadRequestedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _FileInfoPictureLoadRequestedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, FileInfoPictureLoadRequested, $Out>
    implements
        FileInfoPictureLoadRequestedCopyWith<
          $R,
          FileInfoPictureLoadRequested,
          $Out
        > {
  _FileInfoPictureLoadRequestedCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<FileInfoPictureLoadRequested> $mapper =
      FileInfoPictureLoadRequestedMapper.ensureInitialized();
  @override
  $R call({bool? replaceSelected}) => $apply(
    FieldCopyWithData({
      if (replaceSelected != null) #replaceSelected: replaceSelected,
    }),
  );
  @override
  FileInfoPictureLoadRequested $make(CopyWithData data) =>
      FileInfoPictureLoadRequested(
        replaceSelected: data.get(#replaceSelected, or: $value.replaceSelected),
      );

  @override
  FileInfoPictureLoadRequestedCopyWith<$R2, FileInfoPictureLoadRequested, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _FileInfoPictureLoadRequestedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class FileInfoPictureDownloadRequestedMapper
    extends ClassMapperBase<FileInfoPictureDownloadRequested> {
  FileInfoPictureDownloadRequestedMapper._();

  static FileInfoPictureDownloadRequestedMapper? _instance;
  static FileInfoPictureDownloadRequestedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = FileInfoPictureDownloadRequestedMapper._(),
      );
      FileInfoEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'FileInfoPictureDownloadRequested';

  static String _$artist(FileInfoPictureDownloadRequested v) => v.artist;
  static const Field<FileInfoPictureDownloadRequested, String> _f$artist =
      Field('artist', _$artist);
  static String _$album(FileInfoPictureDownloadRequested v) => v.album;
  static const Field<FileInfoPictureDownloadRequested, String> _f$album = Field(
    'album',
    _$album,
  );

  @override
  final MappableFields<FileInfoPictureDownloadRequested> fields = const {
    #artist: _f$artist,
    #album: _f$album,
  };

  static FileInfoPictureDownloadRequested _instantiate(DecodingData data) {
    return FileInfoPictureDownloadRequested(
      artist: data.dec(_f$artist),
      album: data.dec(_f$album),
    );
  }

  @override
  final Function instantiate = _instantiate;
}

mixin FileInfoPictureDownloadRequestedMappable {
  FileInfoPictureDownloadRequestedCopyWith<
    FileInfoPictureDownloadRequested,
    FileInfoPictureDownloadRequested,
    FileInfoPictureDownloadRequested
  >
  get copyWith =>
      _FileInfoPictureDownloadRequestedCopyWithImpl<
        FileInfoPictureDownloadRequested,
        FileInfoPictureDownloadRequested
      >(this as FileInfoPictureDownloadRequested, $identity, $identity);
  @override
  String toString() {
    return FileInfoPictureDownloadRequestedMapper.ensureInitialized()
        .stringifyValue(this as FileInfoPictureDownloadRequested);
  }

  @override
  bool operator ==(Object other) {
    return FileInfoPictureDownloadRequestedMapper.ensureInitialized()
        .equalsValue(this as FileInfoPictureDownloadRequested, other);
  }

  @override
  int get hashCode {
    return FileInfoPictureDownloadRequestedMapper.ensureInitialized().hashValue(
      this as FileInfoPictureDownloadRequested,
    );
  }
}

extension FileInfoPictureDownloadRequestedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, FileInfoPictureDownloadRequested, $Out> {
  FileInfoPictureDownloadRequestedCopyWith<
    $R,
    FileInfoPictureDownloadRequested,
    $Out
  >
  get $asFileInfoPictureDownloadRequested => $base.as(
    (v, t, t2) =>
        _FileInfoPictureDownloadRequestedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class FileInfoPictureDownloadRequestedCopyWith<
  $R,
  $In extends FileInfoPictureDownloadRequested,
  $Out
>
    implements FileInfoEventCopyWith<$R, $In, $Out> {
  @override
  $R call({String? artist, String? album});
  FileInfoPictureDownloadRequestedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _FileInfoPictureDownloadRequestedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, FileInfoPictureDownloadRequested, $Out>
    implements
        FileInfoPictureDownloadRequestedCopyWith<
          $R,
          FileInfoPictureDownloadRequested,
          $Out
        > {
  _FileInfoPictureDownloadRequestedCopyWithImpl(
    super.value,
    super.then,
    super.then2,
  );

  @override
  late final ClassMapperBase<FileInfoPictureDownloadRequested> $mapper =
      FileInfoPictureDownloadRequestedMapper.ensureInitialized();
  @override
  $R call({String? artist, String? album}) => $apply(
    FieldCopyWithData({
      if (artist != null) #artist: artist,
      if (album != null) #album: album,
    }),
  );
  @override
  FileInfoPictureDownloadRequested $make(CopyWithData data) =>
      FileInfoPictureDownloadRequested(
        artist: data.get(#artist, or: $value.artist),
        album: data.get(#album, or: $value.album),
      );

  @override
  FileInfoPictureDownloadRequestedCopyWith<
    $R2,
    FileInfoPictureDownloadRequested,
    $Out2
  >
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _FileInfoPictureDownloadRequestedCopyWithImpl<$R2, $Out2>(
        $value,
        $cast,
        t,
      );
}

class FileInfoPictureSelectedMapper
    extends ClassMapperBase<FileInfoPictureSelected> {
  FileInfoPictureSelectedMapper._();

  static FileInfoPictureSelectedMapper? _instance;
  static FileInfoPictureSelectedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = FileInfoPictureSelectedMapper._(),
      );
      FileInfoEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'FileInfoPictureSelected';

  static int _$index(FileInfoPictureSelected v) => v.index;
  static const Field<FileInfoPictureSelected, int> _f$index = Field(
    'index',
    _$index,
  );

  @override
  final MappableFields<FileInfoPictureSelected> fields = const {
    #index: _f$index,
  };

  static FileInfoPictureSelected _instantiate(DecodingData data) {
    return FileInfoPictureSelected(data.dec(_f$index));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin FileInfoPictureSelectedMappable {
  FileInfoPictureSelectedCopyWith<
    FileInfoPictureSelected,
    FileInfoPictureSelected,
    FileInfoPictureSelected
  >
  get copyWith =>
      _FileInfoPictureSelectedCopyWithImpl<
        FileInfoPictureSelected,
        FileInfoPictureSelected
      >(this as FileInfoPictureSelected, $identity, $identity);
  @override
  String toString() {
    return FileInfoPictureSelectedMapper.ensureInitialized().stringifyValue(
      this as FileInfoPictureSelected,
    );
  }

  @override
  bool operator ==(Object other) {
    return FileInfoPictureSelectedMapper.ensureInitialized().equalsValue(
      this as FileInfoPictureSelected,
      other,
    );
  }

  @override
  int get hashCode {
    return FileInfoPictureSelectedMapper.ensureInitialized().hashValue(
      this as FileInfoPictureSelected,
    );
  }
}

extension FileInfoPictureSelectedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, FileInfoPictureSelected, $Out> {
  FileInfoPictureSelectedCopyWith<$R, FileInfoPictureSelected, $Out>
  get $asFileInfoPictureSelected => $base.as(
    (v, t, t2) => _FileInfoPictureSelectedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class FileInfoPictureSelectedCopyWith<
  $R,
  $In extends FileInfoPictureSelected,
  $Out
>
    implements FileInfoEventCopyWith<$R, $In, $Out> {
  @override
  $R call({int? index});
  FileInfoPictureSelectedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _FileInfoPictureSelectedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, FileInfoPictureSelected, $Out>
    implements
        FileInfoPictureSelectedCopyWith<$R, FileInfoPictureSelected, $Out> {
  _FileInfoPictureSelectedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<FileInfoPictureSelected> $mapper =
      FileInfoPictureSelectedMapper.ensureInitialized();
  @override
  $R call({int? index}) =>
      $apply(FieldCopyWithData({if (index != null) #index: index}));
  @override
  FileInfoPictureSelected $make(CopyWithData data) =>
      FileInfoPictureSelected(data.get(#index, or: $value.index));

  @override
  FileInfoPictureSelectedCopyWith<$R2, FileInfoPictureSelected, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _FileInfoPictureSelectedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class FileInfoPictureTypeChangedMapper
    extends ClassMapperBase<FileInfoPictureTypeChanged> {
  FileInfoPictureTypeChangedMapper._();

  static FileInfoPictureTypeChangedMapper? _instance;
  static FileInfoPictureTypeChangedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = FileInfoPictureTypeChangedMapper._(),
      );
      FileInfoEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'FileInfoPictureTypeChanged';

  static ArtworkType _$type(FileInfoPictureTypeChanged v) => v.type;
  static const Field<FileInfoPictureTypeChanged, ArtworkType> _f$type = Field(
    'type',
    _$type,
  );

  @override
  final MappableFields<FileInfoPictureTypeChanged> fields = const {
    #type: _f$type,
  };

  static FileInfoPictureTypeChanged _instantiate(DecodingData data) {
    return FileInfoPictureTypeChanged(data.dec(_f$type));
  }

  @override
  final Function instantiate = _instantiate;
}

mixin FileInfoPictureTypeChangedMappable {
  FileInfoPictureTypeChangedCopyWith<
    FileInfoPictureTypeChanged,
    FileInfoPictureTypeChanged,
    FileInfoPictureTypeChanged
  >
  get copyWith =>
      _FileInfoPictureTypeChangedCopyWithImpl<
        FileInfoPictureTypeChanged,
        FileInfoPictureTypeChanged
      >(this as FileInfoPictureTypeChanged, $identity, $identity);
  @override
  String toString() {
    return FileInfoPictureTypeChangedMapper.ensureInitialized().stringifyValue(
      this as FileInfoPictureTypeChanged,
    );
  }

  @override
  bool operator ==(Object other) {
    return FileInfoPictureTypeChangedMapper.ensureInitialized().equalsValue(
      this as FileInfoPictureTypeChanged,
      other,
    );
  }

  @override
  int get hashCode {
    return FileInfoPictureTypeChangedMapper.ensureInitialized().hashValue(
      this as FileInfoPictureTypeChanged,
    );
  }
}

extension FileInfoPictureTypeChangedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, FileInfoPictureTypeChanged, $Out> {
  FileInfoPictureTypeChangedCopyWith<$R, FileInfoPictureTypeChanged, $Out>
  get $asFileInfoPictureTypeChanged => $base.as(
    (v, t, t2) => _FileInfoPictureTypeChangedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class FileInfoPictureTypeChangedCopyWith<
  $R,
  $In extends FileInfoPictureTypeChanged,
  $Out
>
    implements FileInfoEventCopyWith<$R, $In, $Out> {
  @override
  $R call({ArtworkType? type});
  FileInfoPictureTypeChangedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _FileInfoPictureTypeChangedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, FileInfoPictureTypeChanged, $Out>
    implements
        FileInfoPictureTypeChangedCopyWith<
          $R,
          FileInfoPictureTypeChanged,
          $Out
        > {
  _FileInfoPictureTypeChangedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<FileInfoPictureTypeChanged> $mapper =
      FileInfoPictureTypeChangedMapper.ensureInitialized();
  @override
  $R call({ArtworkType? type}) =>
      $apply(FieldCopyWithData({if (type != null) #type: type}));
  @override
  FileInfoPictureTypeChanged $make(CopyWithData data) =>
      FileInfoPictureTypeChanged(data.get(#type, or: $value.type));

  @override
  FileInfoPictureTypeChangedCopyWith<$R2, FileInfoPictureTypeChanged, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _FileInfoPictureTypeChangedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class FileInfoPictureDeletedMapper
    extends ClassMapperBase<FileInfoPictureDeleted> {
  FileInfoPictureDeletedMapper._();

  static FileInfoPictureDeletedMapper? _instance;
  static FileInfoPictureDeletedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = FileInfoPictureDeletedMapper._());
      FileInfoEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'FileInfoPictureDeleted';

  @override
  final MappableFields<FileInfoPictureDeleted> fields = const {};

  static FileInfoPictureDeleted _instantiate(DecodingData data) {
    return FileInfoPictureDeleted();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin FileInfoPictureDeletedMappable {
  FileInfoPictureDeletedCopyWith<
    FileInfoPictureDeleted,
    FileInfoPictureDeleted,
    FileInfoPictureDeleted
  >
  get copyWith =>
      _FileInfoPictureDeletedCopyWithImpl<
        FileInfoPictureDeleted,
        FileInfoPictureDeleted
      >(this as FileInfoPictureDeleted, $identity, $identity);
  @override
  String toString() {
    return FileInfoPictureDeletedMapper.ensureInitialized().stringifyValue(
      this as FileInfoPictureDeleted,
    );
  }

  @override
  bool operator ==(Object other) {
    return FileInfoPictureDeletedMapper.ensureInitialized().equalsValue(
      this as FileInfoPictureDeleted,
      other,
    );
  }

  @override
  int get hashCode {
    return FileInfoPictureDeletedMapper.ensureInitialized().hashValue(
      this as FileInfoPictureDeleted,
    );
  }
}

extension FileInfoPictureDeletedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, FileInfoPictureDeleted, $Out> {
  FileInfoPictureDeletedCopyWith<$R, FileInfoPictureDeleted, $Out>
  get $asFileInfoPictureDeleted => $base.as(
    (v, t, t2) => _FileInfoPictureDeletedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class FileInfoPictureDeletedCopyWith<
  $R,
  $In extends FileInfoPictureDeleted,
  $Out
>
    implements FileInfoEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  FileInfoPictureDeletedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _FileInfoPictureDeletedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, FileInfoPictureDeleted, $Out>
    implements
        FileInfoPictureDeletedCopyWith<$R, FileInfoPictureDeleted, $Out> {
  _FileInfoPictureDeletedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<FileInfoPictureDeleted> $mapper =
      FileInfoPictureDeletedMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  FileInfoPictureDeleted $make(CopyWithData data) => FileInfoPictureDeleted();

  @override
  FileInfoPictureDeletedCopyWith<$R2, FileInfoPictureDeleted, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _FileInfoPictureDeletedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class FileInfoPictureExportedMapper
    extends ClassMapperBase<FileInfoPictureExported> {
  FileInfoPictureExportedMapper._();

  static FileInfoPictureExportedMapper? _instance;
  static FileInfoPictureExportedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(
        _instance = FileInfoPictureExportedMapper._(),
      );
      FileInfoEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'FileInfoPictureExported';

  @override
  final MappableFields<FileInfoPictureExported> fields = const {};

  static FileInfoPictureExported _instantiate(DecodingData data) {
    return FileInfoPictureExported();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin FileInfoPictureExportedMappable {
  FileInfoPictureExportedCopyWith<
    FileInfoPictureExported,
    FileInfoPictureExported,
    FileInfoPictureExported
  >
  get copyWith =>
      _FileInfoPictureExportedCopyWithImpl<
        FileInfoPictureExported,
        FileInfoPictureExported
      >(this as FileInfoPictureExported, $identity, $identity);
  @override
  String toString() {
    return FileInfoPictureExportedMapper.ensureInitialized().stringifyValue(
      this as FileInfoPictureExported,
    );
  }

  @override
  bool operator ==(Object other) {
    return FileInfoPictureExportedMapper.ensureInitialized().equalsValue(
      this as FileInfoPictureExported,
      other,
    );
  }

  @override
  int get hashCode {
    return FileInfoPictureExportedMapper.ensureInitialized().hashValue(
      this as FileInfoPictureExported,
    );
  }
}

extension FileInfoPictureExportedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, FileInfoPictureExported, $Out> {
  FileInfoPictureExportedCopyWith<$R, FileInfoPictureExported, $Out>
  get $asFileInfoPictureExported => $base.as(
    (v, t, t2) => _FileInfoPictureExportedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class FileInfoPictureExportedCopyWith<
  $R,
  $In extends FileInfoPictureExported,
  $Out
>
    implements FileInfoEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  FileInfoPictureExportedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _FileInfoPictureExportedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, FileInfoPictureExported, $Out>
    implements
        FileInfoPictureExportedCopyWith<$R, FileInfoPictureExported, $Out> {
  _FileInfoPictureExportedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<FileInfoPictureExported> $mapper =
      FileInfoPictureExportedMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  FileInfoPictureExported $make(CopyWithData data) => FileInfoPictureExported();

  @override
  FileInfoPictureExportedCopyWith<$R2, FileInfoPictureExported, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _FileInfoPictureExportedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class FileInfoLookupAppliedMapper
    extends ClassMapperBase<FileInfoLookupApplied> {
  FileInfoLookupAppliedMapper._();

  static FileInfoLookupAppliedMapper? _instance;
  static FileInfoLookupAppliedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = FileInfoLookupAppliedMapper._());
      FileInfoEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'FileInfoLookupApplied';

  @override
  final MappableFields<FileInfoLookupApplied> fields = const {};

  static FileInfoLookupApplied _instantiate(DecodingData data) {
    return FileInfoLookupApplied();
  }

  @override
  final Function instantiate = _instantiate;
}

mixin FileInfoLookupAppliedMappable {
  FileInfoLookupAppliedCopyWith<
    FileInfoLookupApplied,
    FileInfoLookupApplied,
    FileInfoLookupApplied
  >
  get copyWith =>
      _FileInfoLookupAppliedCopyWithImpl<
        FileInfoLookupApplied,
        FileInfoLookupApplied
      >(this as FileInfoLookupApplied, $identity, $identity);
  @override
  String toString() {
    return FileInfoLookupAppliedMapper.ensureInitialized().stringifyValue(
      this as FileInfoLookupApplied,
    );
  }

  @override
  bool operator ==(Object other) {
    return FileInfoLookupAppliedMapper.ensureInitialized().equalsValue(
      this as FileInfoLookupApplied,
      other,
    );
  }

  @override
  int get hashCode {
    return FileInfoLookupAppliedMapper.ensureInitialized().hashValue(
      this as FileInfoLookupApplied,
    );
  }
}

extension FileInfoLookupAppliedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, FileInfoLookupApplied, $Out> {
  FileInfoLookupAppliedCopyWith<$R, FileInfoLookupApplied, $Out>
  get $asFileInfoLookupApplied => $base.as(
    (v, t, t2) => _FileInfoLookupAppliedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class FileInfoLookupAppliedCopyWith<
  $R,
  $In extends FileInfoLookupApplied,
  $Out
>
    implements FileInfoEventCopyWith<$R, $In, $Out> {
  @override
  $R call();
  FileInfoLookupAppliedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _FileInfoLookupAppliedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, FileInfoLookupApplied, $Out>
    implements FileInfoLookupAppliedCopyWith<$R, FileInfoLookupApplied, $Out> {
  _FileInfoLookupAppliedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<FileInfoLookupApplied> $mapper =
      FileInfoLookupAppliedMapper.ensureInitialized();
  @override
  $R call() => $apply(FieldCopyWithData({}));
  @override
  FileInfoLookupApplied $make(CopyWithData data) => FileInfoLookupApplied();

  @override
  FileInfoLookupAppliedCopyWith<$R2, FileInfoLookupApplied, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _FileInfoLookupAppliedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class FileInfoSaveRequestedMapper
    extends ClassMapperBase<FileInfoSaveRequested> {
  FileInfoSaveRequestedMapper._();

  static FileInfoSaveRequestedMapper? _instance;
  static FileInfoSaveRequestedMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = FileInfoSaveRequestedMapper._());
      FileInfoEventMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'FileInfoSaveRequested';

  static Map<TagField, String> _$changes(FileInfoSaveRequested v) => v.changes;
  static const Field<FileInfoSaveRequested, Map<TagField, String>> _f$changes =
      Field('changes', _$changes);
  static Id3Edit? _$id3(FileInfoSaveRequested v) => v.id3;
  static const Field<FileInfoSaveRequested, Id3Edit> _f$id3 = Field(
    'id3',
    _$id3,
    opt: true,
  );

  @override
  final MappableFields<FileInfoSaveRequested> fields = const {
    #changes: _f$changes,
    #id3: _f$id3,
  };

  static FileInfoSaveRequested _instantiate(DecodingData data) {
    return FileInfoSaveRequested(
      changes: data.dec(_f$changes),
      id3: data.dec(_f$id3),
    );
  }

  @override
  final Function instantiate = _instantiate;
}

mixin FileInfoSaveRequestedMappable {
  FileInfoSaveRequestedCopyWith<
    FileInfoSaveRequested,
    FileInfoSaveRequested,
    FileInfoSaveRequested
  >
  get copyWith =>
      _FileInfoSaveRequestedCopyWithImpl<
        FileInfoSaveRequested,
        FileInfoSaveRequested
      >(this as FileInfoSaveRequested, $identity, $identity);
  @override
  String toString() {
    return FileInfoSaveRequestedMapper.ensureInitialized().stringifyValue(
      this as FileInfoSaveRequested,
    );
  }

  @override
  bool operator ==(Object other) {
    return FileInfoSaveRequestedMapper.ensureInitialized().equalsValue(
      this as FileInfoSaveRequested,
      other,
    );
  }

  @override
  int get hashCode {
    return FileInfoSaveRequestedMapper.ensureInitialized().hashValue(
      this as FileInfoSaveRequested,
    );
  }
}

extension FileInfoSaveRequestedValueCopy<$R, $Out>
    on ObjectCopyWith<$R, FileInfoSaveRequested, $Out> {
  FileInfoSaveRequestedCopyWith<$R, FileInfoSaveRequested, $Out>
  get $asFileInfoSaveRequested => $base.as(
    (v, t, t2) => _FileInfoSaveRequestedCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class FileInfoSaveRequestedCopyWith<
  $R,
  $In extends FileInfoSaveRequested,
  $Out
>
    implements FileInfoEventCopyWith<$R, $In, $Out> {
  MapCopyWith<$R, TagField, String, ObjectCopyWith<$R, String, String>>
  get changes;
  @override
  $R call({Map<TagField, String>? changes, Id3Edit? id3});
  FileInfoSaveRequestedCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _FileInfoSaveRequestedCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, FileInfoSaveRequested, $Out>
    implements FileInfoSaveRequestedCopyWith<$R, FileInfoSaveRequested, $Out> {
  _FileInfoSaveRequestedCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<FileInfoSaveRequested> $mapper =
      FileInfoSaveRequestedMapper.ensureInitialized();
  @override
  MapCopyWith<$R, TagField, String, ObjectCopyWith<$R, String, String>>
  get changes => MapCopyWith(
    $value.changes,
    (v, t) => ObjectCopyWith(v, $identity, t),
    (v) => call(changes: v),
  );
  @override
  $R call({Map<TagField, String>? changes, Object? id3 = $none}) => $apply(
    FieldCopyWithData({
      if (changes != null) #changes: changes,
      if (id3 != $none) #id3: id3,
    }),
  );
  @override
  FileInfoSaveRequested $make(CopyWithData data) => FileInfoSaveRequested(
    changes: data.get(#changes, or: $value.changes),
    id3: data.get(#id3, or: $value.id3),
  );

  @override
  FileInfoSaveRequestedCopyWith<$R2, FileInfoSaveRequested, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _FileInfoSaveRequestedCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class FileInfoStateMapper extends ClassMapperBase<FileInfoState> {
  FileInfoStateMapper._();

  static FileInfoStateMapper? _instance;
  static FileInfoStateMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = FileInfoStateMapper._());
    }
    return _instance!;
  }

  @override
  final String id = 'FileInfoState';

  static FileTags? _$tags(FileInfoState v) => v.tags;
  static const Field<FileInfoState, FileTags> _f$tags = Field(
    'tags',
    _$tags,
    opt: true,
  );
  static FilePictures? _$filePictures(FileInfoState v) => v.filePictures;
  static const Field<FileInfoState, FilePictures> _f$filePictures = Field(
    'filePictures',
    _$filePictures,
    opt: true,
  );
  static List<EmbeddedPicture> _$pictures(FileInfoState v) => v.pictures;
  static const Field<FileInfoState, List<EmbeddedPicture>> _f$pictures = Field(
    'pictures',
    _$pictures,
    opt: true,
    def: const [],
  );
  static bool _$picturesChanged(FileInfoState v) => v.picturesChanged;
  static const Field<FileInfoState, bool> _f$picturesChanged = Field(
    'picturesChanged',
    _$picturesChanged,
    opt: true,
    def: false,
  );
  static int? _$selectedPicture(FileInfoState v) => v.selectedPicture;
  static const Field<FileInfoState, int> _f$selectedPicture = Field(
    'selectedPicture',
    _$selectedPicture,
    opt: true,
  );
  static ArtworkType _$newPictureType(FileInfoState v) => v.newPictureType;
  static const Field<FileInfoState, ArtworkType> _f$newPictureType = Field(
    'newPictureType',
    _$newPictureType,
    opt: true,
    def: ArtworkType.frontCover,
  );
  static bool _$notAnImage(FileInfoState v) => v.notAnImage;
  static const Field<FileInfoState, bool> _f$notAnImage = Field(
    'notAnImage',
    _$notAnImage,
    opt: true,
    def: false,
  );
  static bool _$downloading(FileInfoState v) => v.downloading;
  static const Field<FileInfoState, bool> _f$downloading = Field(
    'downloading',
    _$downloading,
    opt: true,
    def: false,
  );
  static bool _$noDownload(FileInfoState v) => v.noDownload;
  static const Field<FileInfoState, bool> _f$noDownload = Field(
    'noDownload',
    _$noDownload,
    opt: true,
    def: false,
  );
  static bool _$storedInDatabase(FileInfoState v) => v.storedInDatabase;
  static const Field<FileInfoState, bool> _f$storedInDatabase = Field(
    'storedInDatabase',
    _$storedInDatabase,
    opt: true,
    def: false,
  );
  static bool _$saving(FileInfoState v) => v.saving;
  static const Field<FileInfoState, bool> _f$saving = Field(
    'saving',
    _$saving,
    opt: true,
    def: false,
  );
  static String? _$saveError(FileInfoState v) => v.saveError;
  static const Field<FileInfoState, String> _f$saveError = Field(
    'saveError',
    _$saveError,
    opt: true,
  );
  static bool _$lookupApplied(FileInfoState v) => v.lookupApplied;
  static const Field<FileInfoState, bool> _f$lookupApplied = Field(
    'lookupApplied',
    _$lookupApplied,
    opt: true,
    def: false,
  );
  static bool _$saved(FileInfoState v) => v.saved;
  static const Field<FileInfoState, bool> _f$saved = Field(
    'saved',
    _$saved,
    opt: true,
    def: false,
  );

  @override
  final MappableFields<FileInfoState> fields = const {
    #tags: _f$tags,
    #filePictures: _f$filePictures,
    #pictures: _f$pictures,
    #picturesChanged: _f$picturesChanged,
    #selectedPicture: _f$selectedPicture,
    #newPictureType: _f$newPictureType,
    #notAnImage: _f$notAnImage,
    #downloading: _f$downloading,
    #noDownload: _f$noDownload,
    #storedInDatabase: _f$storedInDatabase,
    #saving: _f$saving,
    #saveError: _f$saveError,
    #lookupApplied: _f$lookupApplied,
    #saved: _f$saved,
  };

  static FileInfoState _instantiate(DecodingData data) {
    return FileInfoState(
      tags: data.dec(_f$tags),
      filePictures: data.dec(_f$filePictures),
      pictures: data.dec(_f$pictures),
      picturesChanged: data.dec(_f$picturesChanged),
      selectedPicture: data.dec(_f$selectedPicture),
      newPictureType: data.dec(_f$newPictureType),
      notAnImage: data.dec(_f$notAnImage),
      downloading: data.dec(_f$downloading),
      noDownload: data.dec(_f$noDownload),
      storedInDatabase: data.dec(_f$storedInDatabase),
      saving: data.dec(_f$saving),
      saveError: data.dec(_f$saveError),
      lookupApplied: data.dec(_f$lookupApplied),
      saved: data.dec(_f$saved),
    );
  }

  @override
  final Function instantiate = _instantiate;
}

mixin FileInfoStateMappable {
  FileInfoStateCopyWith<FileInfoState, FileInfoState, FileInfoState>
  get copyWith => _FileInfoStateCopyWithImpl<FileInfoState, FileInfoState>(
    this as FileInfoState,
    $identity,
    $identity,
  );
  @override
  String toString() {
    return FileInfoStateMapper.ensureInitialized().stringifyValue(
      this as FileInfoState,
    );
  }

  @override
  bool operator ==(Object other) {
    return FileInfoStateMapper.ensureInitialized().equalsValue(
      this as FileInfoState,
      other,
    );
  }

  @override
  int get hashCode {
    return FileInfoStateMapper.ensureInitialized().hashValue(
      this as FileInfoState,
    );
  }
}

extension FileInfoStateValueCopy<$R, $Out>
    on ObjectCopyWith<$R, FileInfoState, $Out> {
  FileInfoStateCopyWith<$R, FileInfoState, $Out> get $asFileInfoState =>
      $base.as((v, t, t2) => _FileInfoStateCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class FileInfoStateCopyWith<$R, $In extends FileInfoState, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  ListCopyWith<
    $R,
    EmbeddedPicture,
    ObjectCopyWith<$R, EmbeddedPicture, EmbeddedPicture>
  >
  get pictures;
  $R call({
    FileTags? tags,
    FilePictures? filePictures,
    List<EmbeddedPicture>? pictures,
    bool? picturesChanged,
    int? selectedPicture,
    ArtworkType? newPictureType,
    bool? notAnImage,
    bool? downloading,
    bool? noDownload,
    bool? storedInDatabase,
    bool? saving,
    String? saveError,
    bool? lookupApplied,
    bool? saved,
  });
  FileInfoStateCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(Then<$Out2, $R2> t);
}

class _FileInfoStateCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, FileInfoState, $Out>
    implements FileInfoStateCopyWith<$R, FileInfoState, $Out> {
  _FileInfoStateCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<FileInfoState> $mapper =
      FileInfoStateMapper.ensureInitialized();
  @override
  ListCopyWith<
    $R,
    EmbeddedPicture,
    ObjectCopyWith<$R, EmbeddedPicture, EmbeddedPicture>
  >
  get pictures => ListCopyWith(
    $value.pictures,
    (v, t) => ObjectCopyWith(v, $identity, t),
    (v) => call(pictures: v),
  );
  @override
  $R call({
    Object? tags = $none,
    Object? filePictures = $none,
    List<EmbeddedPicture>? pictures,
    bool? picturesChanged,
    Object? selectedPicture = $none,
    ArtworkType? newPictureType,
    bool? notAnImage,
    bool? downloading,
    bool? noDownload,
    bool? storedInDatabase,
    bool? saving,
    Object? saveError = $none,
    bool? lookupApplied,
    bool? saved,
  }) => $apply(
    FieldCopyWithData({
      if (tags != $none) #tags: tags,
      if (filePictures != $none) #filePictures: filePictures,
      if (pictures != null) #pictures: pictures,
      if (picturesChanged != null) #picturesChanged: picturesChanged,
      if (selectedPicture != $none) #selectedPicture: selectedPicture,
      if (newPictureType != null) #newPictureType: newPictureType,
      if (notAnImage != null) #notAnImage: notAnImage,
      if (downloading != null) #downloading: downloading,
      if (noDownload != null) #noDownload: noDownload,
      if (storedInDatabase != null) #storedInDatabase: storedInDatabase,
      if (saving != null) #saving: saving,
      if (saveError != $none) #saveError: saveError,
      if (lookupApplied != null) #lookupApplied: lookupApplied,
      if (saved != null) #saved: saved,
    }),
  );
  @override
  FileInfoState $make(CopyWithData data) => FileInfoState(
    tags: data.get(#tags, or: $value.tags),
    filePictures: data.get(#filePictures, or: $value.filePictures),
    pictures: data.get(#pictures, or: $value.pictures),
    picturesChanged: data.get(#picturesChanged, or: $value.picturesChanged),
    selectedPicture: data.get(#selectedPicture, or: $value.selectedPicture),
    newPictureType: data.get(#newPictureType, or: $value.newPictureType),
    notAnImage: data.get(#notAnImage, or: $value.notAnImage),
    downloading: data.get(#downloading, or: $value.downloading),
    noDownload: data.get(#noDownload, or: $value.noDownload),
    storedInDatabase: data.get(#storedInDatabase, or: $value.storedInDatabase),
    saving: data.get(#saving, or: $value.saving),
    saveError: data.get(#saveError, or: $value.saveError),
    lookupApplied: data.get(#lookupApplied, or: $value.lookupApplied),
    saved: data.get(#saved, or: $value.saved),
  );

  @override
  FileInfoStateCopyWith<$R2, FileInfoState, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _FileInfoStateCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

