import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../../app/theme.dart';

/// A swarm that circles the pointer: one [Attractor] pulls it in from a
/// distance, a second, smaller one pushes it out of the middle. Both read
/// their position every frame.
class FollowToy extends StatefulWidget {
  const FollowToy({super.key});

  static const code = '''
Offset pointer = Offset.zero;

Listener(
  behavior: HitTestBehavior.opaque,
  onPointerHover: (event) =>
      pointer = event.localPosition,
  onPointerMove: (event) =>
      pointer = event.localPosition,
  child: Particles(
    boundType: BoundType.wrapAround,
    particlePhysics: ParticlePhysics(
      gravityScale: 0,
      maxSpeed: 260,
      turbulence: 60,
      turbulenceScale: 90,
      steering: 0.3, // back to their own pace
      attractors: [
        // Pulls from a distance...
        Attractor(
          position: () => pointer, // every frame
          strength: 900,
          radius: 300,
        ),
        // ...and pushes up close: a ring.
        Attractor(
          position: () => pointer,
          strength: -2200,
          radius: 70,
        ),
      ],
    ),
    particles: List.generate(
      900,
      (i) => CircularParticle(
        radius: 1 + rng.nextDouble() * 1.4,
        color: colors[i % colors.length],
        velocity: Offset(
          rng.nextDouble() * 60 - 30,
          rng.nextDouble() * 60 - 30,
        ),
        trailEnabled: true,
        trailWidth: 2,
      ),
    ),
  ),
)

// Until a pointer shows up, the demo moves
// the point around by itself.''';

  @override
  State<FollowToy> createState() => _FollowToyState();
}

class _FollowToyState extends State<FollowToy>
    with SingleTickerProviderStateMixin {
  static const _colors = [Pg.violet, Pg.pink, Pg.amber, Colors.white];

  late final List<Particle> _particles;
  late final ParticlePhysics _physics;
  late final Ticker _autopilot;

  Size _size = Size.zero;
  Offset _point = Offset.zero;

  /// Whether a real pointer is steering; otherwise the point wanders.
  bool _steered = false;

  @override
  void initState() {
    super.initState();
    final rng = Random();
    _particles = List.generate(
      900,
      (i) => CircularParticle(
        radius: 1 + rng.nextDouble() * 1.4,
        color: _colors[i % _colors.length],
        velocity: Offset(
          rng.nextDouble() * 60 - 30,
          rng.nextDouble() * 60 - 30,
        ),
        trailEnabled: true,
        trailWidth: 2,
      ),
    );
    _physics = ParticlePhysics(
      gravityScale: 0,
      maxSpeed: 260,
      turbulence: 60,
      turbulenceScale: 90,
      steering: 0.3,
      attractors: [
        Attractor(position: () => _point, strength: 900, radius: 300),
        Attractor(position: () => _point, strength: -2200, radius: 70),
      ],
    );
    _autopilot = createTicker(_wander)..start();
  }

  void _wander(Duration elapsed) {
    if (_steered) return;
    final t = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _point = _size.center(Offset.zero) +
        Offset(
          cos(t * 0.9) * _size.width * 0.3,
          sin(t * 1.3) * _size.height * 0.28,
        );
  }

  void _steer(PointerEvent event) {
    _steered = true;
    _point = event.localPosition;
  }

  @override
  void dispose() {
    _autopilot.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        return MouseRegion(
          onExit: (_) => _steered = false,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _steer,
            onPointerMove: _steer,
            onPointerHover: _steer,
            onPointerUp: (_) => _steered = false,
            child: Particles(
              particles: _particles,
              boundType: BoundType.wrapAround,
              particlePhysics: _physics,
            ),
          ),
        );
      },
    );
  }
}
