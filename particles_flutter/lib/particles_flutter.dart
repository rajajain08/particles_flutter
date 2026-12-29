/// Particle effects for Flutter.
///
/// One import gives you everything:
///
/// ```dart
/// import 'package:particles_flutter/particles_flutter.dart';
/// ```
///
/// * **Ready-made effects** — [ParticleEffect] has one-line snow, rain,
///   confetti, fireworks, fire, smoke, hearts, sparkles, bokeh lights,
///   petals, starfield, shooting stars, a warp-speed star tunnel, fireflies,
///   bubbles, embers, a connected particle network, a flock of birds, text
///   and shapes made of particles, a sparkling pointer trail, floating emoji
///   and your own images. [showConfetti] fires confetti over the whole
///   screen from anywhere.
/// * **The engine** — [Particles] animates any list of [Particle]s, with
///   edge behaviour ([BoundType]), connecting lines ([ConnectionStyle]),
///   a per-frame hook for rules of your own and expiry callbacks.
/// * **Shapes** — [CircularParticle], [RectangularParticle],
///   [RoundRectangularParticle], [TriangularParticle], [OvoidalParticle],
///   [ImageParticle], [PathParticle] (stars, hearts, any path),
///   [TextParticle] (emoji) and [ConfettiParticle].
/// * **Emitters** — [Emitter] streams particles from a point or region;
///   [BurstEmitter] fires explosions on a schedule or on demand through a
///   [BurstEmitterController].
/// * **Physics** — [ParticlePhysics] adds gravity, wind, drag, turbulence,
///   steering, springs and [Attractor]s; [Flock] makes particles fly as a
///   flock.
/// * **Interaction** — [ParticleInteraction] lets taps and the mouse push
///   particles away, gather them or stir them ([PointerMode]), and joins
///   the pointer to them with lines.
/// * **Shape sampling** — [ParticleShapeSampler] turns text, icons and
///   images into particle positions.
library;

// The whole engine, minus a few internals that the original entry point
// exported by accident (they remain available from `engine.dart`).
export 'engine.dart'
    hide
        // ignore: deprecated_member_use_from_same_package
        from_lifetime,
        getWrapPosition,
        checkForBounce,
        outOfBound,
        ParticleLine;
export 'interactions.dart';
export 'physics.dart';
export 'presets.dart';
export 'shapes.dart';
