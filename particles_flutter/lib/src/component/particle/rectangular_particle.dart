import 'dart:ui';

import 'package:flutter/foundation.dart' show internal;
import 'package:particles_flutter/src/component/particle/particle.dart';

/// A filled rectangle particle. Combine with [rotationSpeed] for tumbling
/// paper, or a tall thin rectangle for rain streaks and sparks.
///
/// ```dart
/// RectangularParticle(
///   width: 6,
///   height: 12,
///   color: Colors.pink,
///   velocity: const Offset(0, 80),
///   rotationSpeed: 3, // radians per second
/// )
/// ```
class RectangularParticle extends Particle {
  /// Creates a [width] × [height] rectangle centered on its position.
  RectangularParticle({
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

  /// Height of the rectangle in logical pixels.
  final double height;

  /// Width of the rectangle in logical pixels.
  final double width;

  @override
  late final Size bodySize = Size(width, height);

  /// Whether the engine may draw this particle as a quad in a batch instead
  /// of calling [paint]: only the plain class, not a subclass.
  @internal
  late final bool isSpriteBatchable = runtimeType == RectangularParticle;

  @override
  void drawParticle(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromCenter(center: Offset.zero, width: width, height: height),
      fillPaint,
    );
  }
}
