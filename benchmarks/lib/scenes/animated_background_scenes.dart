import 'package:animated_background/animated_background.dart';
import 'package:flutter/material.dart';

import '../scenario.dart';

const _package = 'animated_background';

/// The README usage: a State with a ticker provider hosting
/// `AnimatedBackground(behaviour: RandomParticleBehaviour(...))`.
class _Field extends StatefulWidget {
  const _Field(this.count);

  final int count;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> with TickerProviderStateMixin {
  // `particleCount` particles are created once (particles.dart, init) and a
  // particle that leaves the canvas is given a new random position on the
  // same frame, so the pool never shrinks. One drawCircle each.
  late final _behaviour = RandomParticleBehaviour(
    options: ParticleOptions(
      particleCount: widget.count,
      baseColor: Colors.white,
      spawnMinRadius: 1,
      spawnMaxRadius: 4,
      // The reference has a velocity of +-40 px/s on each axis: speeds of
      // 0-57 px/s, 31 on average.
      spawnMinSpeed: 5,
      spawnMaxSpeed: 57,
      // 0.4-1.0 opacity like the reference. A particle is skipped while its
      // opacity is exactly 0, so it is spawned at the minimum instead of at
      // the default 0.
      spawnOpacity: 0.4,
      minOpacity: 0.4,
      maxOpacity: 1.0,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return AnimatedBackground(
      behaviour: _behaviour,
      vsync: this,
      child: const SizedBox.expand(),
    );
  }
}

Scenario _circles(int count) => Scenario(
      package: _package,
      scene: 'circles',
      count: count,
      note: 'a particle leaving the edge reappears at a random position '
          '(no wrap or bounce)',
      build: () => _Field(count),
    );

final animatedBackgroundScenarios = <Scenario>[
  for (final n in const [1000, 5000, 10000, 20000]) _circles(n),
];
