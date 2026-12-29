import 'dart:math';

import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

/// Comets with glowing heads and fading tails, and a burst of sparks
/// wherever the stage is tapped.
class CometsToy extends StatefulWidget {
  const CometsToy({super.key});

  static const code = '''
final sparks = BurstEmitterController();

GestureDetector(
  behavior: HitTestBehavior.opaque,
  onTapDown: (details) => sparks.trigger(
    at: details.localPosition,
  ),
  child: Particles(
    boundType: BoundType.wrapAround,
    particles: List.generate(60, (_) {
      final angle = rng.nextDouble() * 2 * pi;
      final speed = 60 + rng.nextDouble() * 90;
      return CircularParticle(
        radius: 1.5 + rng.nextDouble() * 1.5,
        glowSigma: 4,
        color: Colors.white,
        velocity: Offset(
          cos(angle) * speed,
          sin(angle) * speed,
        ),
        lifetime: 2.5 + rng.nextDouble() * 3,
        colorGradient: const [
          Colors.white,
          Color(0xFFF472B6),
          Color(0xFF8B5CF6),
        ],
        startOpacity: 0, // both ends at 0:
        endOpacity: 0, // fade in, then out
        trailEnabled: true,
        trailLength: 18,
        trailWidth: 2.5,
      );
    }),
    burstEmitters: [
      BurstEmitter(
        controller: sparks,
        particleCount: 48,
        pattern: const RadialBurst(
          minSpeed: 80,
          maxSpeed: 320,
        ),
        physics: const ParticlePhysics(
          gravityScale: 260,
          drag: 1.2,
        ),
        particleFactory: (index, total) =>
            CircularParticle(
          radius: 2.2,
          color: const Color(0xFFFBBF24),
          // The pattern sets the velocity.
          velocity: Offset.zero,
          lifetime: 1.3,
          endScale: 0,
          endOpacity: 0,
        ),
      ),
    ],
  ),
)''';

  @override
  State<CometsToy> createState() => _CometsToyState();
}

class _CometsToyState extends State<CometsToy> {
  final _sparks = BurstEmitterController();
  late final List<Particle> _comets;
  late final List<BurstEmitter> _bursts;

  @override
  void initState() {
    super.initState();
    final rng = Random();
    _comets = List.generate(60, (_) {
      final angle = rng.nextDouble() * 2 * pi;
      final speed = 60 + rng.nextDouble() * 90;
      return CircularParticle(
        radius: 1.5 + rng.nextDouble() * 1.5,
        glowSigma: 4,
        color: Colors.white,
        velocity: Offset(cos(angle) * speed, sin(angle) * speed),
        lifetime: 2.5 + rng.nextDouble() * 3,
        colorGradient: const [
          Colors.white,
          Color(0xFFF472B6),
          Color(0xFF8B5CF6),
        ],
        startOpacity: 0,
        endOpacity: 0,
        trailEnabled: true,
        trailLength: 18,
        trailWidth: 2.5,
      );
    });
    _bursts = [
      BurstEmitter(
        controller: _sparks,
        particleCount: 48,
        pattern: const RadialBurst(minSpeed: 80, maxSpeed: 320),
        physics: const ParticlePhysics(gravityScale: 260, drag: 1.2),
        particleFactory: (index, total) => CircularParticle(
          radius: 2.2,
          color: const Color(0xFFFBBF24),
          velocity: Offset.zero,
          lifetime: 1.3,
          endScale: 0,
          endOpacity: 0,
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (details) => _sparks.trigger(at: details.localPosition),
      child: Particles(
        particles: _comets,
        boundType: BoundType.wrapAround,
        burstEmitters: _bursts,
      ),
    );
  }
}
