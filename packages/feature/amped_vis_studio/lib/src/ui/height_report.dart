import "package:flutter/rendering.dart";
import "package:flutter/widgets.dart";

/// Reports how tall its child is, for a host that sizes the view to fit it.
class HeightReport extends SingleChildRenderObjectWidget {
  const HeightReport({required this.onHeight, required super.child, super.key});

  final void Function(double height) onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderReport(onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderReport renderObject,
  ) => renderObject.onHeight = onHeight;
}

class _RenderReport extends RenderProxyBox {
  _RenderReport(this.onHeight);

  void Function(double height) onHeight;
  double _last = -1;

  @override
  void performLayout() {
    super.performLayout();
    if (size.height != _last) {
      _last = size.height;
      final height = size.height;
      WidgetsBinding.instance.addPostFrameCallback((_) => onHeight(height));
    }
  }
}
