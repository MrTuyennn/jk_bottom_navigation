import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where the Android bar and its lens are right now, in the coordinates of the platform view.
@immutable
class LensFrame {
  const LensFrame({required this.bar, required this.lens, required this.hold});

  /// Parses the `onLens` message: bar `l, t, w, h`, lens `l, t, w, h`, then hold.
  static LensFrame? fromMessage(Object? message) {
    if (message is! List<Object?> || message.length != 9) return null;
    final List<double> v = <double>[
      for (final Object? e in message) (e! as num).toDouble(),
    ];
    return LensFrame(
      bar: Rect.fromLTWH(v[0], v[1], v[2], v[3]),
      lens: Rect.fromLTWH(v[4], v[5], v[6], v[7]),
      hold: v[8].clamp(0, 1),
    );
  }

  final Rect bar;
  final Rect lens;

  /// 0 = resting pill, 1 = the lens is glass.
  final double hold;

  @override
  bool operator ==(Object other) =>
      other is LensFrame &&
      other.bar == bar &&
      other.lens == lens &&
      other.hold == hold;

  @override
  int get hashCode => Object.hash(bar, lens, hold);
}

/// Loads the refraction shader, once per isolate.
Future<ui.FragmentProgram> loadLensProgram() =>
    _program ??= ui.FragmentProgram.fromAsset(
      'packages/jk_bottom_navigation/android/shaders/lens_refraction.frag',
    );
Future<ui.FragmentProgram>? _program;

/// Frosts the page behind the Android tab bar and refracts it through the lens.
///
/// An Android view cannot read the pixels Flutter has drawn, so Flutter does this part itself,
/// with backdrop filters underneath the platform view. Needs Impeller
/// ([ui.ImageFilter.isShaderFilterSupported]).
class LensBackdrop extends LeafRenderObjectWidget {
  const LensBackdrop({super.key, required this.program, required this.frame});

  final ui.FragmentProgram program;
  final ValueListenable<LensFrame?> frame;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLensBackdrop(
    program.fragmentShader(),
    frame,
    MediaQuery.devicePixelRatioOf(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderLensBackdrop)
      ..frame = frame
      ..devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
  }
}

class _RenderLensBackdrop extends RenderBox {
  _RenderLensBackdrop(this._shader, this._frame, this._devicePixelRatio);

  // Keep in step with the iOS values in LensPhysics.swift.
  static const double _band = 11;
  static const double _spread = 7;
  static const double _blurSigma = 12;

  final ui.FragmentShader _shader;

  /// Both filters read the page as it was before either of them ran.
  final BackdropKey _key = BackdropKey();

  final LayerHandle<ClipRRectLayer> _barClip = LayerHandle<ClipRRectLayer>();
  final LayerHandle<BackdropFilterLayer> _blur =
      LayerHandle<BackdropFilterLayer>();
  final LayerHandle<ClipRRectLayer> _lensClip = LayerHandle<ClipRRectLayer>();
  final LayerHandle<BackdropFilterLayer> _lens =
      LayerHandle<BackdropFilterLayer>();

  ValueListenable<LensFrame?> _frame;
  set frame(ValueListenable<LensFrame?> value) {
    if (identical(value, _frame)) return;
    if (attached) _frame.removeListener(markNeedsPaint);
    _frame = value;
    if (attached) _frame.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _frame.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _frame.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _barClip.layer = null;
    _blur.layer = null;
    _lensClip.layer = null;
    _lens.layer = null;
    _shader.dispose();
    super.dispose();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool get alwaysNeedsCompositing => true;

  static RRect _capsule(Rect rect) =>
      RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2));

  @override
  void paint(PaintingContext context, Offset offset) {
    final LensFrame? frame = _frame.value;
    if (frame == null || frame.bar.isEmpty) return;

    _barClip.layer = context.pushClipRRect(
      true,
      offset,
      frame.bar,
      _capsule(frame.bar),
      (PaintingContext context, Offset offset) {
        final BackdropFilterLayer layer = _blur.layer ??= BackdropFilterLayer();
        layer
          ..filter = ui.ImageFilter.blur(
            sigmaX: _blurSigma,
            sigmaY: _blurSigma,
            tileMode: TileMode.clamp,
          )
          ..backdropKey = _key;
        context.pushLayer(layer, (PaintingContext _, Offset _) {}, offset);
      },
      oldLayer: _barClip.layer,
    );

    if (frame.hold < 0.004 || frame.lens.isEmpty) {
      _lensClip.layer = null;
      _lens.layer = null;
      return;
    }

    // The shader works in the pixels of the whole backdrop, not of this box.
    final Offset origin = localToGlobal(Offset.zero);
    final Rect lens = frame.lens.shift(origin);
    final double dpr = _devicePixelRatio;
    // Indices 0 and 1 are the backdrop size, which the engine fills in.
    _shader
      ..setFloat(2, lens.left * dpr)
      ..setFloat(3, lens.top * dpr)
      ..setFloat(4, lens.width * dpr)
      ..setFloat(5, lens.height * dpr)
      ..setFloat(6, frame.hold)
      ..setFloat(7, dpr)
      ..setFloat(8, _band)
      ..setFloat(9, _spread);

    _lensClip.layer = context.pushClipRRect(
      true,
      offset,
      frame.lens,
      _capsule(frame.lens),
      (PaintingContext context, Offset offset) {
        final BackdropFilterLayer layer = _lens.layer ??= BackdropFilterLayer();
        layer
          // The lens bends the *frosted* page, the same blur as the bar, so the content under the
          // bar cannot be read through it.
          ..filter = ui.ImageFilter.compose(
            outer: ui.ImageFilter.shader(_shader),
            inner: ui.ImageFilter.blur(
              sigmaX: _blurSigma,
              sigmaY: _blurSigma,
              tileMode: TileMode.clamp,
            ),
          )
          ..backdropKey = _key;
        context.pushLayer(layer, (PaintingContext _, Offset _) {}, offset);
      },
      oldLayer: _lensClip.layer,
    );
  }
}
