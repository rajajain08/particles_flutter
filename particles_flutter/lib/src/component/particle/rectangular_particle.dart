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
  /// of calling [paint]: only the plain class, not a subclass, and not a
  /// long thin one.
  ///
  /// In a batch a rectangle is a square sprite stretched over its width and
  /// height, soft edge and all. Stretched very unevenly — a rain streak, a
  /// spark — the edge along the long sides is squeezed into a fraction of
  /// a pixel, and turned at an angle they come out jagged. Such a
  /// rectangle paints itself, with a properly anti-aliased edge.
  @internal
  late final bool isSpriteBatchable =
      runtimeType == RectangularParticle && _stretchesEvenly;

  /// How many times longer than it is wide (or wider than it is long) a
  /// rectangle can be and still be drawn from a square sprite.
  static const double _mostUneven = 2.5;

  bool get _stretchesEvenly {
    final w = width.abs(), h = height.abs();
    // Without a size (or with one that is not a number) there is nothing
    // to stretch: the batch leaves such a rectangle out.
    if (!(w > 0 && h > 0)) return true;
    return w > h ? w <= h * _mostUneven : h <= w * _mostUneven;
  }

  @override
  void drawParticle(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromCenter(center: Offset.zero, width: width, height: height),
      fillPaint,
    );
  }
}
