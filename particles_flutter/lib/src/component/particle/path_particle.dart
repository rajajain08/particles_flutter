import 'dart:math';
import 'dart:ui';

import 'package:particles_flutter/src/component/particle/particle.dart';

/// A particle that fills (or strokes) any [Path] — stars, hearts, arrows,
/// custom logos.
///
/// The path must be centered on the origin so it rotates around its middle.
/// [ParticlePaths] has ready-made paths:
///
/// ```dart
/// PathParticle(
///   path: ParticlePaths.star(radius: 8),
///   color: Colors.amber,
///   velocity: const Offset(0, 30),
///   rotationSpeed: 1.5,
/// )
/// ```
///
/// The same [Path] instance can (and should) be shared by many particles.
class PathParticle extends Particle {
  /// Creates a particle that draws [path].
  PathParticle({
    required this.path,
    required super.color,
    required super.velocity,
    this.strokeWidth = 0,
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

  /// The shape to draw, centered on the origin.
  final Path path;

  @override
  late final Size bodySize = Particle.sizeAround(path);

  /// Outline width. `0` (the default) fills the path; anything larger
  /// strokes its outline instead.
  final double strokeWidth;

  static final Paint _strokePaint = Particle.sharedPaint(Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round);

  @override
  void drawParticle(Canvas canvas, Size size) {
    if (strokeWidth > 0) {
      canvas.drawPath(
        path,
        _strokePaint
          ..color = paintColor
          ..strokeWidth = strokeWidth,
      );
    } else {
      canvas.drawPath(path, fillPaint);
    }
  }
}

/// Ready-made origin-centered paths for [PathParticle].
abstract final class ParticlePaths {
  /// A star with [points] tips. [radius] is the distance from the center to
  /// a tip; the inner corners sit at `radius * innerRatio`.
  static Path star({
    double radius = 8,
    int points = 5,
    double innerRatio = 0.45,
  }) {
    assert(points >= 2);
    final path = Path();
    final step = pi / points;
    for (var i = 0; i < points * 2; i++) {
      final r = i.isEven ? radius : radius * innerRatio;
      final a = -pi / 2 + i * step;
      final x = cos(a) * r, y = sin(a) * r;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    return path..close();
  }

  /// A heart that reaches [radius] pixels to either side of its center (it
  /// is a little less tall than it is wide).
  static Path heart({double radius = 8}) {
    // The classic parametric heart curve, sampled into a polygon: x spans
    // -16..16 and y spans about -17 (the tip) to 12 (the lobes).
    const segments = 40;
    final scale = radius / 16;
    final path = Path();
    for (var i = 0; i < segments; i++) {
      final t = i / segments * 2 * pi;
      final sine = sin(t);
      final x = 16 * sine * sine * sine;
      final y =
          13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t) + 2.5;
      // Screen y grows downward, so flip the curve to put the tip at the
      // bottom.
      if (i == 0) {
        path.moveTo(x * scale, -y * scale);
      } else {
        path.lineTo(x * scale, -y * scale);
      }
    }
    return path..close();
  }

  /// A flower petal (or a small leaf) whose tips are [radius] pixels above
  /// and below its center.
  static Path petal({double radius = 6}) {
    final h = radius, w = radius * 0.84;
    return Path()
      ..moveTo(0, -h)
      ..cubicTo(w * 1.25, -h * 0.45, w, h * 0.7, 0, h)
      ..cubicTo(-w, h * 0.7, -w * 1.25, -h * 0.45, 0, -h)
      ..close();
  }

  /// A regular polygon with [sides] corners at distance [radius] from the
  /// center (3 = triangle, 6 = hexagon, …).
  static Path polygon({double radius = 8, int sides = 6}) {
    assert(sides >= 3);
    final path = Path();
    for (var i = 0; i < sides; i++) {
      final a = -pi / 2 + i * 2 * pi / sides;
      final x = cos(a) * radius, y = sin(a) * radius;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    return path..close();
  }

  /// A four-armed sparkle (✦) with tips at distance [radius].
  static Path sparkle({double radius = 8, double pinch = 0.18}) {
    final c = radius * pinch;
    return Path()
      ..moveTo(0, -radius)
      ..quadraticBezierTo(c, -c, radius, 0)
      ..quadraticBezierTo(c, c, 0, radius)
      ..quadraticBezierTo(-c, c, -radius, 0)
      ..quadraticBezierTo(-c, -c, 0, -radius)
      ..close();
  }

  /// A six-armed snowflake outline with arms of length [radius]. Draw it
  /// with a `strokeWidth` on the [PathParticle].
  static Path snowflake({double radius = 8}) {
    final path = Path();
    for (var i = 0; i < 6; i++) {
      final a = i * pi / 3;
      final dx = cos(a), dy = sin(a);
      path
        ..moveTo(0, 0)
        ..lineTo(dx * radius, dy * radius);
      // Two small barbs two-thirds of the way along each arm.
      final bx = dx * radius * 0.62, by = dy * radius * 0.62;
      for (final side in const [-1.0, 1.0]) {
        final b = a + side * pi / 4;
        path
          ..moveTo(bx, by)
          ..lineTo(bx + cos(b) * radius * 0.3, by + sin(b) * radius * 0.3);
      }
    }
    return path;
  }
}
