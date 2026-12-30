import 'dart:ui';

import 'package:particles_flutter/src/component/particle/particle.dart';

/// A filled ellipse particle — petals, leaves, stretched droplets.
///
/// ```dart
/// OvoidalParticle(
///   width: 14,
///   height: 8,
///   color: Colors.green,
///   velocity: const Offset(10, 40),
///   rotationSpeed: 1,
/// )
/// ```
class OvoidalParticle extends Particle {
  /// Creates a [width] × [height] ellipse centered on its position.
  OvoidalParticle({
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

  /// Height of the ellipse in logical pixels.
  final double height;

  /// Width of the ellipse in logical pixels.
  final double width;

  @override
  late final Size bodySize = Size(width, height);

  @override
  void drawParticle(Canvas canvas, Size size) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: width, height: height),
      fillPaint,
    );
  }
}
