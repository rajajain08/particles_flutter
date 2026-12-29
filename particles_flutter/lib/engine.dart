/// The particle engine: the [Particles] widget, the [Particle] base class,
/// emitters, bursts and the shape sampler.
///
/// Prefer the single import
/// `package:particles_flutter/particles_flutter.dart`, which exports this
/// library together with every shape, physics, interaction and the
/// ready-made effects.
library;

export 'src/component/particle/circular_particle.dart';
export 'src/component/particle/particle.dart';
export 'src/component/particle_line.dart';
export 'src/particles_engine.dart';
export 'src/utils/bound_type.dart';
export 'src/utils/burst_emitter.dart';
export 'src/utils/burst_pattern.dart';
export 'src/utils/emitter.dart';
export 'src/utils/particle_shape_sampler.dart';
