import 'package:flutter/widgets.dart';
import 'package:snowfall_or_anythings/snowfall_or_anythings.dart';

import '../scenario.dart';

const _package = 'snowfall_or_anythings';

// `numberOfParticles` particles are created once (snowfall_widget.dart,
// _createParticles) and recycled from bottom to top, so the count is exact.
//
// ParticleType.circular is used because the reference snow is made of plain
// circles; the package's default, ParticleType.snowflake, strokes 18 lines
// per flake and would be a heavier scene than the reference.
//
// The package's own formulas: radius = 2 + random * particleSize, speed =
// 60 * (1 + random * particleSpeed) px/s. particleSize 1 gives 2-3 px (mean
// area close to the reference's 1-4.2 px flakes) and particleSpeed 0.6 gives
// 60-96 px/s (reference 26-98). Smaller or slower is not possible.
Scenario _snow(int count) => Scenario(
      package: _package,
      scene: 'snow',
      count: count,
      note: 'circular type (the default snowflake type strokes 18 lines per '
          'flake); radius 2-3 px, one colour and opacity',
      build: () => SnowfallOrAnythings(
        numberOfParticles: count,
        particleType: ParticleType.circular,
        particleColor: const Color(0xCCFFFFFF),
        particleSize: 1,
        particleSpeed: 0.6,
      ),
    );

final snowfallOrAnythingsScenarios = <Scenario>[
  for (final n in const [1000, 5000]) _snow(n),
];
