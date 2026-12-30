/// Ready-made particle effects in one line: [ParticleEffect] (snow, rain,
/// confetti, fireworks, fire, smoke, hearts, sparkles, bokeh, petals,
/// starfield, shooting stars, warp, fireflies, bubbles, embers, network,
/// swarm, text, shape, trail, emoji, images), plus [showConfetti] and
/// [showParticleEffect] to play one over the whole screen.
///
/// Prefer the single import
/// `package:particles_flutter/particles_flutter.dart`.
library;

export 'src/presets/particle_effect.dart';
// What an effect takes as an argument and this package defines: with this
// import alone, every option of every effect can be written.
export 'src/utils/burst_emitter.dart' show BurstEmitterController;
export 'src/utils/interactivity.dart' show PointerMode;
