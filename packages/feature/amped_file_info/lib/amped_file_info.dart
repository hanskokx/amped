/// The File Info dialog: a file's tags, format details and artwork.
library;

export "src/api/file_info_api.dart"
    show
        BookReader,
        VideoReader,
        CoverDownloader,
        FileInfoSaver,
        ImageExporter,
        ImageOpener,
        PictureReader,
        TagReader;
export "src/flow/file_info_flow.dart";
export "src/generated/file_info_localizations.dart";
