/// What a running preview can be told.
typedef PreviewControl = ({void Function() stop, void Function(bool paused) pause});

/// Server side: there is no picture to draw.
PreviewControl runPreview(Object canvas, String source, {required bool still}) =>
    (stop: () {}, pause: (_) {});
