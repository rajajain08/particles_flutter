part of 'particle_effect.dart';

/// The scenes that fill a background and are steered every frame: a flock,
/// bokeh lights, smoke and the star tunnel.
extension _AmbientScenes on _ParticleEffectState {
  // --- Swarm -------------------------------------------------------------

  /// A dart: a triangle with a notch cut out of its base, pointing up.
  static Path _dart(double length) {
    final half = length * 0.34;
    return Path()
      ..moveTo(0, -length / 2)
      ..lineTo(half, length / 2)
      ..lineTo(0, length * 0.24)
      ..lineTo(-half, length / 2)
      ..close();
  }

  _Scene _swarm(Size size) {
    final s = widget.scale;
    const palette = [
      Color(0xFFFFFFFF),
      Color(0xFFDCEBFF),
      Color(0xFFB9D4FF),
      Color(0xFFFFE9C9),
    ];
    // A few sizes of bird, shared by the whole flock.
    final darts = [
      for (final length in const [8.0, 9.5, 11.0, 12.5]) _dart(length * s),
    ];
    // The birds are sized in pixels, so the flock is too: it looks the
    // same in a small box as on a big screen, only with fewer birds.
    final flock = Flock(
      cohesion: 0.55,
      separation: 1.8,
      perceptionRadius: 46 * s,
      separationDistance: 21 * s,
      minSpeed: 70,
      maxSpeed: 135,
      maxForce: 150,
      wander: 110,
      avoidRadius: 130,
      random: _rng,
    );
    return _Scene(
      boundType: BoundType.WrapAround,
      // Slow currents in the air push whole groups off course, so the
      // flock keeps turning, splitting and meeting again instead of
      // settling into one straight line.
      physics: const ParticlePhysics(
        gravityScale: 0,
        turbulence: 110,
        turbulenceScale: 170,
      ),
      particles: List.generate(_count(size, 6.5, 30, 420), (_) {
        final depth = _rng.nextDouble();
        final color = _pick(palette);
        final heading = _between(0, 2 * pi);
        return PathParticle(
          path: darts[(depth * darts.length).floor().clamp(0, 3)],
          color: color.withValues(alpha: color.a * (0.55 + depth * 0.45)),
          velocity: Offset.fromDirection(heading, _between(70, 120)),
          alignToVelocity: true,
        )..rotation = heading + pi / 2;
      }),
      onTick: (birds, deltaTime) {
        flock
          ..worldSize = _canvas
          // Asked for anew: the effect may have moved under a pointer
          // that has not (a page scrolled with the wheel).
          ..avoid = widget.interactive ? _locatePointer() : null
          ..update(birds, deltaTime);
      },
    );
  }

  // --- Bokeh -------------------------------------------------------------

  _Scene _bokeh(Size size) {
    final s = widget.scale;
    const palette = [
      Color(0xFFFFD7A1),
      Color(0xFFFFB5C8),
      Color(0xFFA7D4FF),
      Color(0xFFFFF0CC),
      Color(0xFFC6B5FF),
    ];
    // Lights are sized to the canvas: a handful of big discs, whatever
    // the size of the widget.
    final unit = (size.shortestSide / 320).clamp(0.5, 2.6).toDouble();
    final count = _count(size, 0.72, 20, 90);
    // Each light breathes at its own pace.
    final pace = Float32List(count);
    final phase = Float32List(count);
    var time = 0.0;
    return _Scene(
      blendMode: BlendMode.plus,
      // The lights are big; keep the ones at the edges inside the widget.
      clipBehavior: Clip.hardEdge,
      physics: const ParticlePhysics(
        gravityScale: 0,
        turbulence: 5,
        turbulenceScale: 260,
        steering: 0.5,
      ),
      particles: List.generate(count, (i) {
        pace[i] = _between(0.35, 0.9);
        phase[i] = _between(0, 2 * pi);
        // Mostly small lights, a few big ones far out of focus; the
        // bigger, the fainter.
        final blur = pow(_rng.nextDouble(), 1.7).toDouble();
        final color = _pick(palette);
        final angle = _between(0, 2 * pi);
        final drift = _between(3, 11) * unit;
        return CircularParticle.soft(
          radius: (9 + blur * 42) * unit * s,
          softness: 0.13 + blur * 0.12,
          color: color.withValues(alpha: color.a * (0.5 - blur * 0.32)),
          velocity: Offset(cos(angle) * drift, sin(angle) * drift * 0.6),
          lifetime: _between(7, 15),
          // Comes up slowly, stays, goes down slowly — and turns up
          // somewhere else.
          startOpacity: 0,
          endOpacity: 0,
          opacityCurve: const _Glow(),
          startScale: 0.86,
          endScale: 1.12,
        );
      }),
      onTick: (lights, deltaTime) {
        time += deltaTime;
        final box = _canvas;
        final known = min(lights.length, count);
        for (var i = 0; i < known; i++) {
          final light = lights[i] as CircularParticle;
          // The engine has just set the fade of its life; the shimmer
          // goes on top.
          light.updateCurrentOpacity = light.currentOpacity *
              (0.8 + 0.2 * sin(time * pace[i] + phase[i]));
          // One that has drifted out of sight (or was left outside when
          // the widget shrank) starts its next life now, inside. Its
          // blurred rim reaches a good way past its radius.
          final reach =
              (light.radius + 2.5 * light.glowSigma) * light.currentScale;
          final at = light.position;
          if (at.dx < -reach ||
              at.dy < -reach ||
              at.dx > box.width + reach ||
              at.dy > box.height + reach) {
            light.age = light.lifetime ?? 0;
          }
        }
      },
    );
  }

  // --- Smoke -------------------------------------------------------------

  _Scene _smoke(Size size) {
    final s = widget.scale;
    const palette = [
      Color(0xFF8F949B),
      Color(0xFFA4A9AF),
      Color(0xFF7C8188),
      Color(0xFF999EA5),
    ];
    final origin = widget.origin;
    final spread = widget.spread;
    final source = origin.alongSize(size);
    // The smoke has from its source to the top edge to thin out in, and
    // its puffs are sized to that climb.
    final climb = max(source.dy, size.height * 0.3);
    final unit = climb / 300;
    final bed = size.width * spread;
    // Enough puffs to make the smoke dense where it starts, however wide
    // the source is.
    final count = widget.count ??
        (40 + 330 * bed / climb).round().clamp(40, 1200).toInt();
    final wind = widget.wind;
    // A puff starts small and dense and swells to several times its size.
    const born = 0.45, grown = 2.4;
    // Turbulence billows it; steering keeps it climbing and leaning,
    // firmly enough that no puff is ever blown back down.
    final physics = ParticlePhysics(
      gravityScale: 0,
      turbulence: 60 * unit,
      turbulenceScale: 150 * unit,
      steering: 1.7,
    );
    return _Scene(
      // A puff is wider than it looks; keep it inside the widget.
      clipBehavior: Clip.hardEdge,
      emitter: _stream(
        size,
        area: (size) {
          final at = origin.alongSize(size);
          final half = size.width * spread / 2;
          // Never so far outside that the engine takes a new puff for one
          // that has left.
          final left = (at.dx - half).clamp(-4.0, size.width + 4);
          final right = (at.dx + half).clamp(left, size.width + 4);
          final top = at.dy.clamp(0.0, size.height) - 4;
          return Rect.fromLTRB(left, top, right, top + 8);
        },
        clusterSize: max(1, count ~/ 110),
        delay: const Duration(milliseconds: 30),
        physics: physics,
      ),
      physics: physics,
      particles: List.generate(count, (_) {
        final color = _pick(palette);
        // Seconds it takes to get to the top; some puffs make it only
        // part of the way.
        final life = _between(2.8, 5.2);
        final reach = _between(0.62, 1.02);
        return CircularParticle.soft(
          radius: _between(15, 27) * unit * s,
          softness: 0.6,
          color: color.withValues(alpha: color.a * _between(0.42, 0.62)),
          velocity: Offset(
            wind * _between(0.6, 1.4) + _between(-9, 9) * unit,
            -climb * reach / life,
          ),
          lifetime: life,
          startScale: born,
          endScale: grown,
          startOpacity: 0,
          endOpacity: 0,
          opacityCurve: const _Thinning(born / grown),
        );
      }),
    );
  }

  // --- Warp --------------------------------------------------------------

  _Scene _warp(Size size) {
    final s = widget.scale;
    const palette = [
      Color(0xFFFFFFFF),
      Color(0xFFFFFFFF),
      Color(0xFFCFE0FF),
      Color(0xFFBFD0FF),
      Color(0xFFFFF1D6),
      Color(0xFFE2CFFF),
    ];
    final count = _count(size, 3.2, 110, 600);
    // How fast each star streams outward, as a share of its distance from
    // the centre per second: nearer stars pass quicker.
    final rate = Float32List(count);
    return _Scene(
      // Stars fly out of the widget; their streaks should not.
      clipBehavior: Clip.hardEdge,
      ownsSpeed: true,
      particles: List.generate(count, (i) {
        rate[i] = _between(0.5, 1.5);
        return CircularParticle(
          radius: _between(0.6, 1.25) * s,
          color: _pick(palette),
          velocity: Offset.zero,
          trailEnabled: true,
          trailLength: 12,
          trailWidth: _between(1.1, 1.9) * s,
        );
      }),
      onTick: (stars, deltaTime) => _flyStars(stars, rate, deltaTime),
    );
  }

  /// Sends every star straight away from the centre, faster the farther
  /// out it is — which is all that perspective is — and brings the ones
  /// that have left back to the middle.
  void _flyStars(List<Particle> stars, Float32List rate, double deltaTime) {
    final size = _canvas;
    final centre = widget.origin.alongSize(size);
    // The pace asked for is approached, not jumped to: that is what makes
    // a change of speed feel like the ship accelerating.
    final wanted = widget.speed;
    _warpSpeed += (wanted - _warpSpeed) * (1 - exp(-deltaTime * 1.7));
    if ((wanted - _warpSpeed).abs() < 1e-4) _warpSpeed = wanted;
    final pace = _warpSpeed * 0.95;

    // The farthest corner: a star is fully bright once it is this far out.
    final reach = max(
      max(centre.distance, (centre - size.bottomRight(Offset.zero)).distance),
      max((centre - size.topRight(Offset.zero)).distance,
          (centre - size.bottomLeft(Offset.zero)).distance),
    );
    if (!(reach > 0)) return;
    final known = min(stars.length, rate.length);
    for (var i = 0; i < known; i++) {
      final star = stars[i];
      var dx = star.position.dx - centre.dx;
      var dy = star.position.dy - centre.dy;
      var distance = sqrt(dx * dx + dy * dy);
      // A star has left when the end of its streak has: the oldest point
      // of its trail. (Going by the star itself would cut a long streak
      // off in mid-air.)
      final tail =
          star.trailCount > 0 ? star.trailPositionAt(0) : star.position;
      if (distance < 0.5 ||
          distance > reach * 40 ||
          tail.dx < -4 ||
          tail.dy < -4 ||
          tail.dx > size.width + 4 ||
          tail.dy > size.height + 4) {
        // A new star comes into view somewhere ahead: anywhere around the
        // centre, more often near it. (Were they all born in the middle,
        // the middle would be crowded and the edges nearly empty.)
        final angle = _between(0, 2 * pi);
        distance = reach * (0.02 + 0.8 * pow(_rng.nextDouble(), 0.75));
        dx = cos(angle) * distance;
        dy = sin(angle) * distance;
        star
          ..position = centre + Offset(dx, dy)
          ..age = 0
          ..clearTrail();
      }
      final k = rate[i] * pace;
      star.currentVelocity = Offset(dx * k, dy * k);
      // Faint and small in the distance, bright and big as it passes.
      final near = distance >= reach ? 1.0 : distance / reach;
      // It fades in rather than popping up — quicker the faster the ship
      // flies, or it would be gone before it was seen.
      final shown = star.age * (pace < 1 ? 1 : pace) / 0.35;
      final arriving = shown >= 1 ? 1.0 : shown;
      star
        ..updateCurrentOpacity = arriving * (0.3 + 0.7 * near)
        ..updateCurrentScale = 0.7 + 1.5 * near;
    }
  }
}

/// Opacity of a puff of smoke that swells to `1 / shrunk` times its size
/// over its life, for particles whose `startOpacity` and `endOpacity` are
/// both `0`: it appears quickly, then thins as it spreads — the same smoke
/// over a growing area — and has gone by the end.
class _Thinning extends Curve {
  const _Thinning(this.shrunk);

  /// Its size at birth as a fraction of its size at the end.
  final double shrunk;

  static const double _appear = 0.06;

  @override
  double transformInternal(double t) {
    if (t < _appear) return 0.5 * t / _appear;
    // Its size now, as a multiple of its size at birth.
    final swollen = 1 + (1 / shrunk - 1) * t;
    final left = (1 - t) / (1 - _appear);
    // Spread over its whole area it would thin with the square of its
    // size; smoke billows in clumps, so it holds together a little better.
    return 1 - 0.5 * left / (swollen * sqrt(swollen));
  }
}

/// Opacity of a light that comes up slowly, stays and goes down slowly,
/// for particles whose `startOpacity` and `endOpacity` are both `0`.
///
/// It is dark for the first sixth of its life. The engine starts a
/// particle that has just been given a new place up to 15 % into its life;
/// a light must not turn up there already half lit.
class _Glow extends Curve {
  const _Glow();

  static const double _dark = 0.16, _lit = 0.46, _dimming = 0.7;

  @override
  double transformInternal(double t) {
    if (t < _dark) return 0;
    if (t < _lit) return 0.5 * _ease((t - _dark) / (_lit - _dark));
    if (t < _dimming) return 0.5;
    return 0.5 + 0.5 * _ease((t - _dimming) / (1 - _dimming));
  }

  /// Slow at both ends.
  static double _ease(double u) => u * u * (3 - 2 * u);
}
