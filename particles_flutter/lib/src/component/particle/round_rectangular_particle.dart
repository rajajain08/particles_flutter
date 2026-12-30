import 'dart:ui';

import 'package:particles_flutter/src/component/particle/particle.dart';

/// A filled rectangle with rounded corners — pills, capsules, soft confetti.
///
/// ```dart
/// RoundRectangularParticle(
///   width: 12,
///   height: 4,
///   cornerRadius: 2,
///   color: Colors.teal,
///   velocity: const Offset(30, 0),
/// )
/// ```
class RoundRectangularParticle extends Particle {
  /// Creates a [width] × [height] rounded rectangle centered on its position.
  RoundRectangularParticle({
    required this.height,
    required this.width,
    required this.cornerRadius,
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

  /// Height of the rectangle in logical pixels.
  final double height;

  /// Width of the rectangle in logical pixels.
  final double width;

  @override
  late final Size bodySize = Size(width, height);

  /// Radius of every corner in logical pixels.
  final double cornerRadius;

  @override
  void drawParticle(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectXY(
        Rect.fromCenter(center: Offset.zero, width: width, height: height),
        cornerRadius,
        cornerRadius,
      ),
      fillPaint,
    );
  }
}
