import 'dart:ui';

import 'package:flutter/foundation.dart' show internal;
import 'package:particles_flutter/src/component/particle/particle.dart';
import 'package:particles_flutter/src/painters/sprite_batch.dart';

/// A circle (or ring) particle — the fastest shape to draw.
///
/// ```dart
/// CircularParticle(
///   radius: 3,
///   color: Colors.white,
///   velocity: const Offset(20, 10), // px per second
/// )
/// ```
///
/// Set [glowSigma] for a soft halo (fireflies, stars, embers) or
/// [strokeWidth] to draw an outlined ring (bubbles).
/// [CircularParticle.soft] is a ball with no hard edge at all, for fire,
/// smoke, fog and bokeh lights.
class CircularParticle extends Particle {
  /// Creates a circular particle with the given [radius].
  CircularParticle({
    required this.radius,
    required super.color,
    required super.velocity,
    this.glowSigma = 0,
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
  })  : isSoft = false,
        _glowFilter =
            glowSigma > 0 ? MaskFilter.blur(BlurStyle.normal, glowSigma) : null;

  /// Creates a soft particle: a disc whose edge is blurred away. Layer
  /// many of them for fire, smoke, fog, clouds or out-of-focus lights —
  /// with `Particles(blendMode: BlendMode.plus)` where they should glow.
  ///
  /// [softness] is how far the blur spreads, as a fraction of [radius]:
  /// around `0.3` is a ball with a soft rim, `0.6` (the default) a puff
  /// with no edge left.
  ///
  /// ```dart
  /// CircularParticle.soft(
  ///   radius: 14,
  ///   color: Colors.orange.withValues(alpha: 0.5),
  ///   velocity: const Offset(0, -80),
  ///   lifetime: 1,
  ///   endOpacity: 0,
  /// )
  /// ```
  CircularParticle.soft({
    required this.radius,
    required super.color,
    required super.velocity,
    double softness = 0.6,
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
  })  : assert(softness > 0, 'softness must be positive'),
        isSoft = true,
        strokeWidth = 0,
        glowSigma = radius * softness,
        _glowFilter = MaskFilter.blur(BlurStyle.normal, radius * softness);

  /// Whether this is a [CircularParticle.soft] particle: only the blurred
  /// disc is drawn, without a sharp one on top.
  final bool isSoft;

  /// Radius of the circle in logical pixels (before scale-over-lifetime).
  final double radius;

  @override
  late final Size bodySize = Size.square(radius * 2);

  /// Blur sigma of a soft glow halo drawn behind the particle. 0 = no glow.
  ///
  /// The halo is a blurred circle at ~1.8x [radius] in the particle's current
  /// color, so fades/color-over-lifetime apply to it too.
  ///
  /// In a scene the engine batches (32 or more plain circles in a row) the
  /// halo is stamped from a pre-rendered sprite and costs next to nothing.
  /// In smaller groups, and with `Particles(batched: false)`, it is a real
  /// blur per particle per frame.
  final double glowSigma;

  /// Outline width. `0` (the default) draws a filled disc; anything larger
  /// draws a ring of that thickness instead — handy for bubbles.
  final double strokeWidth;

  final MaskFilter? _glowFilter;

  /// Subclasses may override [drawParticle] or [rotate]; only the plain
  /// class can take the shortcut in [paint].
  late final bool _isPlainCircle = runtimeType == CircularParticle;

  /// Whether the engine may draw this particle from its sprite sheet
  /// instead of calling [paint]: a plain filled circle (with or without a
  /// glow), not a subclass and not a ring, and — if it glows — with a halo
  /// the sheet has a sprite for.
  @internal
  late final bool isSpriteBatchable =
      _isPlainCircle && strokeWidth == 0 && _hasHaloSprite;

  /// A halo's look depends on its blur relative to the disc that is
  /// blurred, which no animation changes; the sheet holds halos for a
  /// range of those ratios. One outside it — a rim much thinner than the
  /// circle, or a haze many times its size — is a real blur, per particle.
  bool get _hasHaloSprite {
    // Nothing is drawn without a size, whatever the glow.
    if (!(radius > 0)) return true;
    if (isSoft) return SpriteSheet.hasGlowFor(glowSigma / radius);
    return !(glowSigma > 0) ||
        SpriteSheet.hasGlowFor(glowSigma / (radius * 1.8));
  }

  static final Paint _glowPaint = Particle.sharedPaint();
  static final Paint _strokePaint =
      Particle.sharedPaint(Paint()..style = PaintingStyle.stroke);

  /// Circles look the same at any rotation, so the common case skips the
  /// per-particle save/translate/rotate/scale/restore and draws straight at
  /// [position].
  @override
  void paint(Canvas canvas, Size size) {
    final scale = currentScale;
    if (currentOpacity <= 0 || scale == 0) return;
    if (!_isPlainCircle || (scale != 1.0 && _glowFilter != null)) {
      // A scaled glow needs the canvas transform so the blur scales too.
      super.paint(canvas, size);
      return;
    }
    final s = scale.abs();
    _draw(canvas, position, radius * s, strokeWidth * s);
  }

  @override
  void drawParticle(Canvas canvas, Size size) {
    _draw(canvas, Offset.zero, radius, strokeWidth);
  }

  void _draw(Canvas canvas, Offset center, double r, double stroke) {
    final color = paintColor;
    final glow = _glowFilter;
    if (isSoft) {
      canvas.drawCircle(
        center,
        r,
        _glowPaint
          ..color = color
          ..maskFilter = glow,
      );
      return;
    }
    if (glow != null) {
      canvas.drawCircle(
        center,
        r * 1.8,
        _glowPaint
          ..color = color
          ..maskFilter = glow,
      );
    }
    if (stroke > 0) {
      canvas.drawCircle(
        center,
        r,
        _strokePaint
          ..color = color
          ..strokeWidth = stroke,
      );
    } else {
      canvas.drawCircle(center, r, fillPaint);
    }
  }
}
