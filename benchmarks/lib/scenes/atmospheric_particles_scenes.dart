import 'package:atmospheric_particles/atmospheric_particles.dart';
import 'package:flutter/widgets.dart';

import '../scenario.dart';

const _package = 'atmospheric_particles';

// The package keeps exactly `particleCount` particles for the lifetime of the
// widget (particle_canvas.dart, _initializeParticles) and wraps them at the
// edges, so the count on screen is the count asked for.

Scenario _circles(int count) => Scenario(
      package: _package,
      scene: 'circles',
      count: count,
      note: 'one colour and opacity for all particles; radii in 0.25 px steps',
      build: () => AtmosphericParticles(
        particleCount: count,
        // The reference draws white at 0.4-1.0 opacity; this is its mean.
        particleColor: const Color(0xB3FFFFFF),
        minParticleRadius: 1,
        maxParticleRadius: 4,
        minHorizontalVelocity: -40,
        maxHorizontalVelocity: 40,
        minVerticalVelocity: -40,
        maxVerticalVelocity: 40,
        child: const SizedBox.expand(),
      ),
    );

/// The package's README "falling snow" recipe, with size and speed moved to
/// the reference scene's ranges.
Scenario _snow(int count) => Scenario(
      package: _package,
      scene: 'snow',
      count: count,
      note: 'one colour and opacity for all flakes; straight fall, no sway',
      build: () => AtmosphericParticles(
        particleCount: count,
        particleColor: const Color(0xCCFFFFFF),
        minParticleRadius: 1,
        maxParticleRadius: 3.5,
        minVerticalVelocity: 26,
        maxVerticalVelocity: 98,
        minHorizontalVelocity: -6,
        maxHorizontalVelocity: 6,
        child: const SizedBox.expand(),
      ),
    );

final atmosphericParticlesScenarios = <Scenario>[
  for (final n in const [1000, 5000, 10000, 20000]) _circles(n),
  for (final n in const [1000, 5000]) _snow(n),
];
