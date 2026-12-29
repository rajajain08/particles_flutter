part of 'particle_effect.dart';

extension _TrailScene on _ParticleEffectState {
  _Scene _trail(Size size) {
    final s = widget.scale;
    const palette = [
      Color(0xFFFFFFFF),
      Color(0xFFFFE08A),
      Color(0xFFFFD166),
      Color(0xFFFFB703),
      Color(0xFFFF9EC4),
    ];
    final glints = max(0, widget.count ?? 90);
    // The glowing line under the glints is drawn with more, shorter-lived
    // dots.
    final dots = glints * 2;
    final paths = [
      for (final radius in const [3.4, 4.6, 6.2, 8.8])
        ParticlePaths.sparkle(radius: radius * s),
    ];
    // Fired by the pointer and by nothing else: a controller of their own
    // keeps the emitters off any schedule.
    final byHand = BurstEmitterController();

    // The light the pointer leaves on its path: it glows and is gone in
    // half a second.
    final glow = BurstEmitter(
      controller: byHand,
      particleCount: dots == 0 ? 0 : 1,
      maxPoolSize: max(1, dots),
      pattern: const ConeBurst(angle: 0, spread: pi, minSpeed: 0, maxSpeed: 14),
      physics: const ParticlePhysics(gravityScale: 0, drag: 2),
      particleFactory: (_, __) => CircularParticle(
        radius: _between(1.2, 2.2) * s,
        glowSigma: 2.6 * s,
        color: _pick(palette),
        velocity: Offset.zero,
        lifetime: _between(0.3, 0.62),
        endScale: 0.2,
        endOpacity: 0,
        opacityCurve: Curves.easeIn,
      ),
    );
    // The glints shaken off it: they flare up, drift, sink a little and
    // go out.
    final sparkle = BurstEmitter(
      controller: byHand,
      particleCount: glints == 0 ? 0 : 1,
      maxPoolSize: max(1, glints),
      pattern: const ConeBurst(angle: 0, spread: pi, minSpeed: 6, maxSpeed: 46),
      physics: const ParticlePhysics(gravityScale: 48, drag: 1.3),
      particleFactory: (_, __) {
        // Mostly small ones, with the odd big flash.
        final pick = (pow(_rng.nextDouble(), 1.7) * paths.length).floor();
        final spin = _between(0.5, 2.2);
        return PathParticle(
          path: paths[pick.clamp(0, paths.length - 1)],
          color: _pick(palette),
          velocity: Offset.zero,
          rotationSpeed: _rng.nextBool() ? spin : -spin,
          lifetime: _between(0.55, 1.25),
          startScale: 0,
          endScale: 1,
          scaleCurve: const _Flare(),
          endOpacity: 0,
          opacityCurve: _ParticleEffectState._lateFade,
        );
      },
    );

    // What the pointer's travel has earned but has not been drawn yet:
    // a dot every few pixels, a glint every dozen.
    var owedDots = 0.0, owedGlints = 0.0;
    final dotEvery = 4.2 * (s < 0.5 ? 0.5 : s);
    final glintEvery = 11.5 * (s < 0.5 ? 0.5 : s);

    void scatter(BurstEmitter emitter, Offset from, Offset to, int count,
        double jitter) {
      for (var i = 0; i < count; i++) {
        final t = (i + _rng.nextDouble()) / count;
        emitter.trigger(
          at: Offset(
            from.dx + (to.dx - from.dx) * t + _between(-jitter, jitter),
            from.dy + (to.dy - from.dy) * t + _between(-jitter, jitter),
          ),
        );
      }
    }

    return _Scene(
      bursts: [glow, sparkle],
      restsWhenIdle: true,
      onPointer: (from, to) {
        if (from == null) {
          // It has only just arrived (or a finger has come down): one
          // glint, so that a tap leaves a mark too.
          glow.trigger(at: to);
          sparkle.trigger(at: to);
          return;
        }
        final travel = (to - from).distance;
        if (!(travel > 0)) return;
        owedDots += travel / dotEvery;
        owedGlints += travel / glintEvery;
        // A pointer that jumps across the screen does not empty the pool.
        final newDots = min(owedDots.floor(), 48);
        final newGlints = min(owedGlints.floor(), 18);
        owedDots -= owedDots.floor();
        owedGlints -= owedGlints.floor();
        scatter(glow, from, to, newDots, 1.6 * s);
        scatter(sparkle, from, to, newGlints, 6 * s);
      },
    );
  }
}

/// A scale that jumps up and dies away: a glint catching the light.
class _Flare extends Curve {
  const _Flare();

  @override
  double transformInternal(double t) {
    if (t < 0.16) return t / 0.16;
    final rest = (t - 0.16) / 0.84;
    return 1 - rest * sqrt(rest);
  }
}
