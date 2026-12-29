import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_floating_particles/flutter_floating_particles.dart';

import '../scenario.dart';

const _package = 'flutter_floating_particles';

// Continuous ("ambient") particles: `particleCount` of them are generated
// once (particle_effects_widget.dart, _generateParticles) and each is written
// into the single drawRawAtlas call on every frame (particle_system.dart,
// _paintAmbient) unless its opacity is 0, which minOpacity > 0 rules out.
// `adaptiveQuality`, which would draw fewer of them on slow frames, is off by
// default and is left off.

Scenario _circles(int count) => Scenario(
      package: _package,
      scene: 'circles',
      count: count,
      note: 'dots wander around a home point (ParticleDirection.none); the '
          'package has no free drift with wrapping; opacity twinkles',
      build: () => ParticleEffects(
        config: ParticleConfig(
          direction: ParticleDirection.none,
          particleCount: count,
          // Sizes are diameters.
          minSize: 2,
          maxSize: 8,
          particleColor: Colors.white,
          minOpacity: 0.4,
          maxOpacity: 1.0,
          // Dots wander up to 30 px from home at up to about 30 px/s (the
          // reference's average speed). A wider wander would carry more
          // than 5% of them past the edges.
          driftAmplitude: 30,
          velocityMultiplier: 4,
        ),
      ),
    );

/// The package's snow preset, with plain circles of the reference's size and
/// speed in place of its glowing 4-12 px snowflake sprites.
Scenario _snow(int count) => Scenario(
      package: _package,
      scene: 'snow',
      count: count,
      note: 'snow preset drawn as plain circles of the reference size '
          '(the preset itself uses glowing, spinning 4-12 px snowflakes)',
      build: () => ParticleEffects(
        config: ParticleConfig.snow.copyWith(
          particleCount: count,
          particleType: ParticleType.circle,
          minSize: 2,
          maxSize: 8.4,
          enableGlow: false,
          enableRotation: false,
          // A flake of average speed crosses the screen in 15 s / (0.75 *
          // 1.4) = 14 s: 56 px/s on an 800 px window (reference 55).
          velocityMultiplier: 1.4,
        ),
      ),
    );

Scenario _network(int count) => Scenario(
      package: _package,
      scene: 'network',
      count: count,
      note: 'network preset; lines within 110 px (maxDistance 116, of which '
          'the faintest 5% are not drawn) in 4 opacity steps; dots wander '
          'around a home point',
      build: () => ParticleEffects(
        config: ParticleConfig.network.copyWith(
          particleCount: count,
          minSize: 4,
          maxSize: 4,
          particleColor: Colors.white70,
          // The preset's 40 px wander leaves 6% of the dots off screen.
          driftAmplitude: 30,
          connections: const ParticleConnections(
            // Lines under 5% strength are not drawn (particle_system.dart,
            // _addLine), i.e. beyond 95% of maxDistance. 116 px therefore
            // draws the pairs closer than 110 px, the same lines as the
            // reference.
            maxDistance: 116,
            strokeWidth: 1.2,
            // Otherwise a mouse resting on the window adds lines of its own.
            connectPointer: false,
          ),
        ),
      ),
    );

/// Confetti from an emitter at the reference's launch point, with the
/// reference's launch speeds, gravity and drag.
///
/// An emitted particle lives for 70-100% of the emitter's `lifespan`, picked
/// at random (particle_system.dart, _emit), so 85% on average. With
/// lifespan = 2 s / 0.85 the average life is the reference's 2 s, and
///
///     count alive = rate * average life = (count / 2) * 2 = count
///
/// once the first particles start to expire, 2.4 s after the scene starts.
/// A particle is alive, and written into the draw call, for its whole life
/// whether or not it is still on screen, as in the reference.
Scenario _confetti(int count) => Scenario(
      package: _package,
      scene: 'confetti',
      count: count,
      note: 'steady emitter (count/2 per second, mean life 2 s) instead of '
          'volleys; spinning squares, no flip, fade over the last 30% of life',
      build: () => ParticleEffects(
        config: ParticleConfig.confetti.copyWith(
          particleCount: 0,
          // Squares with the area of the reference's 6-10 x 9-15 px pieces.
          minSize: 8,
          maxSize: 12,
          gradientColors: const [
            Color(0xFFFF4D6D),
            Color(0xFFFFB703),
            Color(0xFF06D6A0),
            Color(0xFF3A86FF),
            Color(0xFF8338EC),
          ],
          // Emitted particles are capped at 5000 unless maxParticles says
          // otherwise; leave room above the largest count.
          maxParticles: count + count ~/ 5,
          emitters: [
            ParticleEmitter(
              alignment: const Alignment(0, -0.4),
              rate: count / 2,
              spread: 2 * pi,
              minSpeed: 150,
              maxSpeed: 450,
              gravity: 300,
              drag: 1.6,
              lifespan: const Duration(milliseconds: 2353),
            ),
          ],
        ),
      ),
    );

final flutterFloatingParticlesScenarios = <Scenario>[
  for (final n in const [1000, 5000, 10000, 20000]) _circles(n),
  for (final n in const [1000, 5000]) _snow(n),
  for (final n in const [300, 1000]) _network(n),
  for (final n in const [500, 2000, 5000]) _confetti(n),
];
