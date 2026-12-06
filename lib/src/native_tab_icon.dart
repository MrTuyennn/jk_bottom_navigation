import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Logical size (dp / pt) the native side draws a custom icon at.
const double kNativeTabBarIconSize = 24;

/// A Flutter-side icon for a [NativeTabItem], drawn by the native tab bar.
///
/// The icon is rasterised in Dart and sent to the platform as a PNG. The native
/// side uses it as a *template*: only its shape (alpha) counts, and it is tinted
/// with the bar's colours, so the lens can recolour it like a built-in icon.
/// Multi-colour artwork therefore renders as a single colour.
@immutable
sealed class NativeTabIcon {
  const NativeTabIcon();

  /// An icon glyph, e.g. `NativeTabIcon.data(Icons.home)`. Works with any icon
  /// font (Material, Cupertino, Lucide, Font Awesome, ...).
  const factory NativeTabIcon.data(IconData data) = _DataIcon;

  /// An SVG from an asset bundle.
  const factory NativeTabIcon.svgAsset(
    String assetName, {
    AssetBundle? bundle,
    String? package,
  }) = _SvgAssetIcon;

  /// An SVG from a string of SVG markup.
  const factory NativeTabIcon.svgString(String svg) = _SvgStringIcon;

  /// Draws the icon into a square PNG of `size * pixelRatio` pixels.
  ///
  /// The artwork is white on transparent, centred, aspect ratio preserved.
  Future<Uint8List> toPng({
    double size = kNativeTabBarIconSize,
    double pixelRatio = 1,
  }) async {
    final int px = (size * pixelRatio).ceil().clamp(1, 1024);
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    await paint(canvas, px.toDouble());
    final ui.Picture picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(px, px);
      final ByteData? bytes = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (bytes == null) {
        throw StateError('Could not encode $this as PNG');
      }
      return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
    } finally {
      image?.dispose();
      picture.dispose();
    }
  }

  /// Paints the icon centred in a `px` × `px` square.
  @protected
  Future<void> paint(Canvas canvas, double px);

  /// A widget showing the icon, used by the non-native fallback bar.
  Widget toWidget({double size = kNativeTabBarIconSize, Color? color});
}

class _DataIcon extends NativeTabIcon {
  const _DataIcon(this.data);

  final IconData data;

  @override
  Future<void> paint(Canvas canvas, double px) async {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(data.codePoint),
        style: TextStyle(
          fontFamily: data.fontFamily,
          package: data.fontPackage,
          fontFamilyFallback: data.fontFamilyFallback,
          fontSize: px,
          height: 1,
          color: const Color(0xFFFFFFFF),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset((px - painter.width) / 2, (px - painter.height) / 2),
    );
    painter.dispose();
  }

  @override
  Widget toWidget({double size = kNativeTabBarIconSize, Color? color}) =>
      Icon(data, size: size, color: color);

  @override
  bool operator ==(Object other) => other is _DataIcon && other.data == data;

  @override
  int get hashCode => data.hashCode;

  @override
  String toString() => 'NativeTabIcon.data($data)';
}

abstract class _SvgIcon extends NativeTabIcon {
  const _SvgIcon();

  BytesLoader get loader;

  @override
  Future<void> paint(Canvas canvas, double px) async {
    final PictureInfo info = await vg.loadPicture(loader, null);
    try {
      final Size src = info.size;
      if (src.isEmpty) throw StateError('$this has an empty viewBox');
      final double scale = px / (src.width > src.height ? src.width : src.height);
      canvas
        ..translate((px - src.width * scale) / 2, (px - src.height * scale) / 2)
        ..scale(scale)
        ..drawPicture(info.picture);
    } finally {
      info.picture.dispose();
    }
  }
}

class _SvgAssetIcon extends _SvgIcon {
  const _SvgAssetIcon(this.assetName, {this.bundle, this.package});

  final String assetName;
  final AssetBundle? bundle;
  final String? package;

  @override
  BytesLoader get loader => SvgAssetLoader(
    assetName,
    assetBundle: bundle ?? rootBundle,
    packageName: package,
  );

  @override
  Widget toWidget({double size = kNativeTabBarIconSize, Color? color}) =>
      SvgPicture.asset(
        assetName,
        bundle: bundle,
        package: package,
        width: size,
        height: size,
        colorFilter: color == null
            ? null
            : ColorFilter.mode(color, BlendMode.srcIn),
      );

  @override
  bool operator ==(Object other) =>
      other is _SvgAssetIcon &&
      other.assetName == assetName &&
      other.bundle == bundle &&
      other.package == package;

  @override
  int get hashCode => Object.hash(assetName, bundle, package);

  @override
  String toString() => 'NativeTabIcon.svgAsset($assetName)';
}

class _SvgStringIcon extends _SvgIcon {
  const _SvgStringIcon(this.svg);

  final String svg;

  @override
  BytesLoader get loader => SvgStringLoader(svg);

  @override
  Widget toWidget({double size = kNativeTabBarIconSize, Color? color}) =>
      SvgPicture.string(
        svg,
        width: size,
        height: size,
        colorFilter: color == null
            ? null
            : ColorFilter.mode(color, BlendMode.srcIn),
      );

  @override
  bool operator ==(Object other) => other is _SvgStringIcon && other.svg == svg;

  @override
  int get hashCode => svg.hashCode;

  @override
  String toString() => 'NativeTabIcon.svgString(${svg.length} chars)';
}
