import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart' show internal;
import 'package:particles_flutter/src/component/particle/particle.dart';

/// A paper confetti piece: a rectangle that spins in the plane
/// ([rotationSpeed]) *and* flips end over end ([flipSpeed]), so it flashes
/// thin and wide as it falls like real cut paper.
///
/// ```dart
/// ConfettiParticle(
///   width: 8,
///   height: 12,
///   color: Colors.pink,
///   velocity: Offset.zero,       // set by the burst pattern
///   rotationSpeed: 3,
///   flipSpeed: 9,
///   lifetime: 3,
///   endOpacity: 0,
/// )
/// ```
///
/// Use it as the `particleFactory` of a [BurstEmitter], or reach for
/// `ParticleEffect.confetti()` for a complete, ready-made effect.
///
/// [ConfettiParticle.shape] tumbles any [Path] the same way — stars, hearts,
/// petals, leaves.
class ConfettiParticle extends Particle {
  /// Creates a confetti piece of [width] × [height].
  ConfettiParticle({
    required this.width,
    required this.height,
    required super.color,
    required super.velocity,
    this.flipSpeed = 8,
    this.flipPhase = 0,
    this.cornerRadius = 1,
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
  })  : path = null,
        hasRoundedSprite = cornerRadius * 16 > _shorter(width, height);

  /// Creates a piece cut to [path] instead of a rectangle: star and heart
  /// confetti, falling petals, autumn leaves.
  ///
  /// The path must be centered on the origin; `ParticlePaths` has ready-made
  /// ones, and one [Path] instance can be shared by every piece.
  ///
  /// ```dart
  /// ConfettiParticle.shape(
  ///   path: ParticlePaths.star(radius: 7),
  ///   color: Colors.amber,
  ///   velocity: Offset.zero,
  ///   rotationSpeed: 3,
  ///   lifetime: 3,
  /// )
  /// ```
  ConfettiParticle.shape({
    required Path this.path,
    required super.color,
    required super.velocity,
    this.flipSpeed = 8,
    this.flipPhase = 0,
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
  })  : width = 0,
        height = 0,
        cornerRadius = 0,
        hasRoundedSprite = false;

  /// The shape of a piece made with [ConfettiParticle.shape]; `null` for a
  /// rectangular piece.
  final Path? path;

  /// Width of the piece in logical pixels (`0` for a [path] piece).
  final double width;

  /// Height of the piece in logical pixels (`0` for a [path] piece).
  final double height;

  @override
  late final Size bodySize =
      path == null ? Size(width, height) : Particle.sizeAround(path!);

  /// How fast the piece flips end over end, in radians per second.
  final double flipSpeed;

  /// Starting angle of the flip in radians, so pieces don't flip in unison.
  final double flipPhase;

  /// Corner radius of the piece.
  final double cornerRadius;

  /// Whether the engine may draw this piece as a quad in a batch instead of
  /// calling [paint]: a rectangular piece of the plain class, with corners
  /// no rounder than a sprite can show.
  ///
  /// The batch has two sprites for a piece: a square one and one whose
  /// corners are rounded by an eighth of its side (a 1 px radius on an 8 px
  /// piece). A [cornerRadius] of up to a fifth of the shorter side is close
  /// enough to that; a rounder piece — a pill, a disc — paints itself.
  @internal
  late final bool isSpriteBatchable =
      runtimeType == ConfettiParticle && path == null && _cornersFitSprite;

  bool get _cornersFitSprite {
    final shorter = _shorter(width, height);
    // No corners to speak of, or no piece (the batch leaves it out).
    if (!(cornerRadius > 0) || !(shorter > 0)) return true;
    return cornerRadius * 5 <= shorter;
  }

  /// Whether the batch draws this piece from the round-cornered sprite
  /// rather than the square one: whichever is nearer to [cornerRadius].
  /// (Read for every piece in every frame, so it is worked out once.)
  @internal
  final bool hasRoundedSprite;

  static double _shorter(double width, double height) {
    final w = width.abs(), h = height.abs();
    return w < h ? w : h;
  }

  /// How far the piece is through its flip right now: `1` and `-1` are
  /// face-on (front and back), `0` is edge-on.
  @internal
  double get flip => cos(flipPhase + age * flipSpeed);

  @override
  void drawParticle(Canvas canvas, Size size) {
    // Squash one axis with a cosine to fake a 3D flip. The back of the
    // paper is a touch darker than the front.
    final flip = this.flip;
    final shape = path;
    final h = height * flip.abs();
    // Edge-on: too thin to see.
    if (shape == null ? h < 0.3 : flip.abs() < 0.03) return;
    final paint = fillPaint;
    if (flip < 0) {
      final c = paint.color;
      paint.color = Color.from(
        alpha: c.a,
        red: c.r * 0.78,
        green: c.g * 0.78,
        blue: c.b * 0.78,
      );
    }
    if (shape != null) {
      canvas.scale(1, flip.abs());
      canvas.drawPath(shape, paint);
      return;
    }
    final rect = Rect.fromCenter(center: Offset.zero, width: width, height: h);
    if (cornerRadius > 0) {
      canvas.drawRRect(
        RRect.fromRectXY(rect, cornerRadius, cornerRadius),
        paint,
      );
    } else {
      canvas.drawRect(rect, paint);
    }
  }
}
