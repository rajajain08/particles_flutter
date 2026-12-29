import 'scenario.dart';
import 'scenes/animated_background_scenes.dart';
import 'scenes/atmospheric_particles_scenes.dart';
import 'scenes/confetti_scenes.dart';
import 'scenes/diagnostic_scenes.dart';
import 'scenes/flutter_confetti_scenes.dart';
import 'scenes/flutter_floating_particles_scenes.dart';
import 'scenes/particle_field_scenes.dart';
import 'scenes/particles_flutter_scenes.dart';
import 'scenes/particles_network_scenes.dart';
import 'scenes/simple_snowfall_scenes.dart';
import 'scenes/snowfall_or_anythings_scenes.dart';

/// Everything the benchmark can run. Filter with `--dart-define=ONLY=...`.
final scenarios = <Scenario>[
  ...particlesFlutterScenarios,
  ...animatedBackgroundScenarios,
  ...atmosphericParticlesScenarios,
  ...confettiScenarios,
  ...flutterConfettiScenarios,
  ...flutterFloatingParticlesScenarios,
  ...particleFieldScenarios,
  ...particlesNetworkScenarios,
  ...simpleSnowfallScenarios,
  ...snowfallOrAnythingsScenarios,
  // Not a benchmark: `--dart-define=DIAGNOSTIC=true` adds a picture that
  // shows how the backend blends each way of drawing.
  if (const bool.fromEnvironment('DIAGNOSTIC')) ...diagnosticScenarios,
];
