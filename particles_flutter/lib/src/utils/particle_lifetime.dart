import 'package:flutter/animation.dart';
import 'package:particles_flutter/src/component/particle/particle.dart';

/// Applies the color/scale/opacity-over-lifetime animations of a particle.
///
/// Internal to the engine: called once per frame for every particle that has
/// a lifetime.
abstract final class ParticleLifetime {
  /// Recomputes [p]'s current color, scale and opacity from its lifetime
  /// progress. Does nothing for particles without a lifetime.
  static void update(Particle p) {
    if (p.lifetime == null) return;
    final t = p.lifetimeProgress;

    // Color
    final gradient = p.colorGradient;
    if (gradient != null && gradient.length >= 2) {
      p.updateCurrentColor = _lerpGradient(gradient, _ease(p.colorCurve, t));
    } else {
      final end = p.endColor;
      if (end != null) {
        p.updateCurrentColor =
            Color.lerp(p.color, end, _ease(p.colorCurve, t))!;
      }
    }

    // Scale
    final endScale = p.endScale;
    if (endScale != null) {
      p.updateCurrentScale =
          p.startScale + (endScale - p.startScale) * _ease(p.scaleCurve, t);
    }

    // Opacity
    final endOpacity = p.endOpacity;
    if (endOpacity != null) {
      final o = _ease(p.opacityCurve, t);
      final double opacity;
      if (p.startOpacity == 0.0 && endOpacity == 0.0) {
        // Both ends invisible → triangle: fade in, peak at mid-life, fade out.
        opacity = o <= 0.5 ? o * 2.0 : (1.0 - o) * 2.0;
      } else {
        opacity = p.startOpacity + (endOpacity - p.startOpacity) * o;
      }
      p.updateCurrentOpacity = opacity < 0 ? 0 : (opacity > 1 ? 1 : opacity);
    }
  }

  static double _ease(Curve curve, double t) =>
      identical(curve, Curves.linear) ? t : curve.transform(t);

  static Color _lerpGradient(List<Color> stops, double t) {
    if (t <= 0) return stops.first;
    if (t >= 1) return stops.last;
    final scaled = t * (stops.length - 1);
    final i = scaled.floor();
    return Color.lerp(stops[i], stops[i + 1], scaled - i)!;
  }
}
