import 'package:simple_snowfall/simple_snowfall.dart';

import '../scenario.dart';

const _package = 'simple_snowfall';

// `numberOfSnowflakes` is a persistent pool (snowfall_simulation.dart,
// _syncPersistentPoolSize): a flake that leaves the bottom is moved back to
// the top, never removed, and all of them go into one drawRawAtlas call.
// A flake wraps 16-28 px outside the edges, so on a 1280 x 800 window about
// 7% of them are just off screen at any moment
// (test/particle_count_test.dart).
//
// The config is the package's default circle snow with radius and speed
// moved to the reference scene's ranges. With parallax on (the default) the
// drawn radius is radius * (0.45 + 0.55 * depth), depth 0.25-1, so
// 1.5-4.1 px here gives 0.9-4.1 px on screen (mean 2.2; reference 1-4.2,
// mean 2.2), and gravity 70 falls at 39-70 px/s (reference 26-98).
Scenario _snow(int count) => Scenario(
      package: _package,
      scene: 'snow',
      count: count,
      note: 'circle sprites, parallax depth, default wind and sway',
      build: () => SnowfallWidget(
        config: SnowfallConfig(
          numberOfSnowflakes: count,
          gravity: 70,
          minRadius: 1.5,
          maxRadius: 4.1,
        ),
      ),
    );

final simpleSnowfallScenarios = <Scenario>[
  for (final n in const [1000, 5000]) _snow(n),
];
