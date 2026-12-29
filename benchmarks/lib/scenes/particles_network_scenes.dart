import 'package:flutter/material.dart';
import 'package:particles_network/particles_network.dart';

import '../scenario.dart';

const _package = 'particles_network';

// VERSION: this is particles_network 1.9.6. The latest release, 1.9.7, needs
// Flutter >= 3.50 and does not resolve on Flutter 3.44. Its changelog says the
// default line renderer changed and is much faster, so results from this file
// describe 1.9.6 only. On Flutter >= 3.50 pin 1.9.7 and rerun; the widget
// parameters used here are kept (deprecated) in 1.9.7.
const _version = '1.9.6, not the latest: 1.9.7 needs Flutter >= 3.50 and has '
    'a new default line renderer';

// `particleCount` particles are created once (particle_simulation.dart,
// updateSize) and bounce off the edges, so all of them stay on screen and
// are drawn every frame (optimized_network_painter.dart, _drawParticles).
//
// Speed is in pixels per frame, not per second, so it depends on the
// display: the values below give the reference speeds at 120 Hz and half of
// that at 60 Hz. Radius is 1 + random * maxSize.

Scenario _network(int count) => Scenario(
      package: _package,
      scene: 'network',
      count: count,
      note: 'v$_version; lines within 110 px, all pairs; radius 1-3 px '
          '(reference 2); speed is per frame, set for 120 Hz',
      build: () => ParticleNetwork(
        particleCount: count,
        maxSpeed: 0.5, // (random - 0.5) * 0.5 px/frame = +-30 px/s at 120 Hz
        maxSize: 2,
        lineDistance: 110,
        lineWidth: 1.2,
        particleColor: Colors.white70,
        lineColor: Colors.white70,
      ),
    );

Scenario _circles(int count) => Scenario(
      package: _package,
      scene: 'circles',
      count: count,
      note: 'v$_version; lines switched off (drawNetwork: false); one colour; '
          'speed is per frame, set for 120 Hz',
      build: () => ParticleNetwork(
        particleCount: count,
        drawNetwork: false,
        maxSpeed: 80 / 120, // +-40 px/s at 120 Hz
        maxSize: 3, // radius 1-4 px
        particleColor: const Color(0xB3FFFFFF),
      ),
    );

final particlesNetworkScenarios = <Scenario>[
  for (final n in const [1000, 5000, 10000, 20000]) _circles(n),
  for (final n in const [300, 1000]) _network(n),
];
