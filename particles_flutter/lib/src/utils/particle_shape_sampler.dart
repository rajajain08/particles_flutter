import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Turns text, an icon or an image into a list of points, so particles can
/// be arranged into that shape — particle text, logo reveals, dissolve and
/// assemble effects.
///
/// Give each particle one of the points as its `startPosition`:
///
/// ```dart
/// final size = MediaQuery.sizeOf(context);
/// final points = await ParticleShapeSampler.fromText(
///   'HELLO',
///   style: const TextStyle(fontSize: 120, fontWeight: FontWeight.bold),
///   maxPoints: 600,
/// );
/// final particles = [
///   for (final point in ParticleShapeSampler.centered(points, size))
///     CircularParticle(
///       radius: 1.5,
///       color: Colors.white,
///       velocity: Offset.zero,
///       startPosition: point,
///     ),
/// ];
/// ```
///
/// Points are relative to the top-left corner of the rendered text/image;
/// use `offset` or [centered] to place the shape on your canvas.
///
/// The sampler rasterizes offscreen, so in a `testWidgets` test wrap calls
/// in `tester.runAsync(() async { ... })`.
abstract final class ParticleShapeSampler {
  /// Renders [text] offscreen and returns sample points covering its
  /// non-transparent pixels, offset by [offset].
  ///
  /// [step] controls sampling density in pixels between candidate points
  /// (lower = denser, more points). [maxPoints] caps the result, randomly
  /// choosing among candidates so shape coverage stays even when capped
  /// (pass [random] to make the choice reproducible). [alphaThreshold]
  /// (0-255) is the minimum pixel alpha to count as "inside" the shape.
  static Future<List<Offset>> fromText(
    String text, {
    TextStyle style = const TextStyle(fontSize: 96, color: Color(0xFFFFFFFF)),
    Offset offset = Offset.zero,
    double step = 4,
    int? maxPoints,
    int alphaThreshold = 32,
    Random? random,
  }) async {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();

    final width = painter.width.ceil();
    final height = painter.height.ceil();
    if (width <= 0 || height <= 0) {
      painter.dispose();
      return const [];
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    painter.paint(canvas, Offset.zero);
    final picture = recorder.endRecording();
    painter.dispose();

    final image = await picture.toImage(width, height);
    picture.dispose();
    try {
      return await fromImage(
        image,
        offset: offset,
        step: step,
        maxPoints: maxPoints,
        alphaThreshold: alphaThreshold,
        random: random,
      );
    } finally {
      image.dispose();
    }
  }

  /// Samples the glyph of [icon] drawn at [size] logical pixels. See
  /// [fromText] for the other parameters.
  ///
  /// ```dart
  /// final points = await ParticleShapeSampler.fromIcon(
  ///   Icons.favorite,
  ///   size: 200,
  ///   step: 5,
  /// );
  /// ```
  static Future<List<Offset>> fromIcon(
    IconData icon, {
    double size = 160,
    Offset offset = Offset.zero,
    double step = 4,
    int? maxPoints,
    int alphaThreshold = 32,
    Random? random,
  }) {
    return fromText(
      String.fromCharCode(icon.codePoint),
      style: TextStyle(
        fontSize: size,
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
        color: const Color(0xFFFFFFFF),
        height: 1,
      ),
      offset: offset,
      step: step,
      maxPoints: maxPoints,
      alphaThreshold: alphaThreshold,
      random: random,
    );
  }

  /// Returns sample points covering [image]'s non-transparent pixels,
  /// offset by [offset]. See [fromText] for parameter semantics.
  static Future<List<Offset>> fromImage(
    ui.Image image, {
    Offset offset = Offset.zero,
    double step = 4,
    int? maxPoints,
    int alphaThreshold = 32,
    Random? random,
  }) async {
    final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (byteData == null) return const [];

    final points = _samplePoints(
      byteData,
      image.width,
      image.height,
      offset: offset,
      step: step,
      alphaThreshold: alphaThreshold,
    );

    if (maxPoints == null || points.length <= maxPoints) return points;

    points.shuffle(random ?? Random());
    return points.sublist(0, maxPoints);
  }

  /// Returns [points] shifted so their bounding box is centered in a canvas
  /// of size [within].
  static List<Offset> centered(List<Offset> points, Size within) {
    if (points.isEmpty) return points;
    double minX = double.infinity, minY = double.infinity;
    double maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    for (final p in points) {
      if (p.dx < minX) minX = p.dx;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dy > maxY) maxY = p.dy;
    }
    final shift = Offset(
      (within.width - (maxX - minX)) / 2 - minX,
      (within.height - (maxY - minY)) / 2 - minY,
    );
    return [for (final p in points) p + shift];
  }

  static List<Offset> _samplePoints(
    ByteData byteData,
    int width,
    int height, {
    required Offset offset,
    required double step,
    required int alphaThreshold,
  }) {
    final points = <Offset>[];
    final stride = step.floor().clamp(1, 1 << 30);

    for (int y = 0; y < height; y += stride) {
      for (int x = 0; x < width; x += stride) {
        final pixelIndex = (y * width + x) * 4;
        final alpha = byteData.getUint8(pixelIndex + 3);
        if (alpha >= alphaThreshold) {
          points.add(Offset(x + offset.dx, y + offset.dy));
        }
      }
    }
    return points;
  }
}
