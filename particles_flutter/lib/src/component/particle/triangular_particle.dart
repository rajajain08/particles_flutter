import 'dart:ui';

import 'package:particles_flutter/src/component/particle/particle.dart';

/// A filled isosceles triangle particle pointing up — shards, sparks, arrows.
///
/// ```dart
/// TriangularParticle(
///   width: 8,
///   height: 8,
///   color: Colors.orange,
///   velocity: const Offset(40, -40),
///   rotationSpeed: 2,
/// )
/// ```
class TriangularParticle extends Particle {
  /// Creates a triangle [width] wide at the base and [height] tall, centered
  /// on its position.
  TriangularParticle({
    required this.height,
    required this.width,
    required super.color,
    required super.velocity,
    super.rotationSpeed,
    super.alignToVelocity,
    super.target,
    super.startPosition,
    super.lifetime,
    super.endColor,
    super.colorGradient,
    super.colorCurve,
    super.startScale,
    super.endScale,
    super.scaleCurve,
    super.startOpacity,
    super.endOpacity,
    super.opacityCurve,
    super.trailEnabled,
    super.trailLength,
    super.trailFade,
    super.trailWidth,
  });

  /// Height of the triangle in logical pixels.
  final double height;

  /// Width of the triangle's base in logical pixels.
  final double width;

  @override
  late final Size bodySize = Size(width, height);

  Path? _path;

  @override
  void drawParticle(Canvas canvas, Size size) {
    // A subclass may compute a different outline every frame; only the
    // plain triangle is safe to cache.
    final path = runtimeType == TriangularParticle
        ? (_path ??= getTrianglePath())
        : getTrianglePath();
    canvas.drawPath(path, fillPaint);
  }

  /// The triangle outline, centered on the origin so it rotates around its
  /// middle.
  Path getTrianglePath() {
    return Path()
      ..moveTo(-width / 2, height / 2)
      ..lineTo(0, -height / 2)
      ..lineTo(width / 2, height / 2)
      ..close();
  }
}
