import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart' show internal;
import 'package:particles_flutter/src/component/particle/particle.dart';
import 'package:particles_flutter/src/utils/burst_emitter.dart';
import 'package:particles_flutter/src/utils/burst_pattern.dart';
import 'package:particles_flutter/src/utils/particle_physics.dart';

/// Releases the particles of a [Particles] widget from a point (or region)
/// over time, instead of scattering them all over the canvas at once.
///
/// Particles are released in clusters of [clusterSize], one cluster every
/// [delay]. With [recycles] a particle that leaves the canvas or outlives
/// its lifetime is sent back to the emitter, so the stream never ends.
///
/// ```dart
/// // A fountain from the bottom center.
/// Particles(
///   boundType: BoundType.none,
///   particlePhysics: const ParticlePhysics(gravityScale: 300),
///   particleEmitter: Emitter(
///     startPosition: Offset(width / 2, height),
///     startPositionRadius: 8,
///     clusterSize: 4,
///     delay: const Duration(milliseconds: 60),
///     recycles: true,
///   ),
///   particles: drops, // give them an upward velocity
/// )
/// ```
///
/// The emitter works through the list given to `Particles.particles` from
/// the front, and the canvas shows the part of that list it has released so
/// far. The list stays yours to edit while the scene runs: an entry you
/// replace is shown from the next frame on (where *it* is — position it
/// yourself), an entry you add is released when its turn comes, and an
/// entry you remove is gone.
///
/// ```dart
/// particles.add(drop);            // comes out of the emitter in its turn
/// particles.remove(particles[0]); // gone; nobody is released early
/// ```
///
/// For a one-shot explosion of particles use a [BurstEmitter] instead.
class Emitter {
  /// Emits from within [startPositionRadius] of the fixed point
  /// [startPosition].
  const Emitter({
    required this.startPosition,
    this.startPositionRadius = 0,
    this.clusterSize = 1,
    this.delay = const Duration(milliseconds: 0),
    this.recycles = false,
  }) : area = null;

  /// Emits from a random point inside a rectangle computed from the canvas
  /// size — a strip along an edge, a band, the whole canvas, …
  ///
  /// Because [area] receives the live canvas size it keeps working when the
  /// widget is resized and when [Particles] sizes itself from its parent.
  ///
  /// ```dart
  /// // Embers rising from the whole bottom edge.
  /// Emitter.area(
  ///   area: (size) => Rect.fromLTWH(0, size.height, size.width, 4),
  ///   clusterSize: 2,
  ///   delay: const Duration(milliseconds: 80),
  ///   recycles: true,
  /// )
  /// ```
  const Emitter.area({
    required Rect Function(Size size) this.area,
    this.clusterSize = 1,
    this.delay = const Duration(milliseconds: 0),
    this.recycles = false,
  })  : startPosition = Offset.zero,
        startPositionRadius = 0;

  /// Emission position in the engine's coordinate space. Unused when [area]
  /// is set.
  final Offset startPosition;

  /// Maximum distance (on each axis) from [startPosition] at which a
  /// particle may spawn.
  final double startPositionRadius;

  /// Spawn rectangle as a function of the canvas size, or `null` when the
  /// emitter uses [startPosition]. See [Emitter.area].
  final Rect Function(Size size)? area;

  /// The number of particles released together in a single cluster.
  final int clusterSize;

  /// The time between clusters.
  final Duration delay;

  /// Whether the emitter re-uses particles that exit the boundary or outlive
  /// their lifetime, creating an endless stream.
  ///
  /// Recycling on exit requires the engine's `boundType` to be
  /// [BoundType.none]. A particle has left once it is more than a few
  /// pixels beyond an edge and not on its way back, so the emitter itself
  /// may sit outside the canvas and send its particles in — rain released
  /// above the top edge, say.
  final bool recycles;

  static final Random _fallbackRandom = Random();

  /// Picks a spawn point for a canvas of [size].
  Offset spawnPosition(Size size, [Random? random]) {
    final rng = random ?? _fallbackRandom;
    final region = area;
    if (region != null) {
      final rect = region(size);
      return Offset(
        rect.left + rng.nextDouble() * rect.width,
        rect.top + rng.nextDouble() * rect.height,
      );
    }
    return Offset(
      startPosition.dx + ((rng.nextDouble() * 2 - 1) * startPositionRadius),
      startPosition.dy + ((rng.nextDouble() * 2 - 1) * startPositionRadius),
    );
  }

  /// Emits [particles] into [render] cluster by cluster, waiting [delay]
  /// between clusters.
  ///
  /// Under a [Particles] engine this base implementation hands the work
  /// back to the engine, which releases the particles on its own clock (so
  /// emission pauses and resumes with the animation), places them with
  /// [spawnPosition] and shows the released front of [particles] itself,
  /// so that list can be edited while the scene runs. A subclass that
  /// overrides `emit` without calling `super` keeps full control, exactly
  /// as before: whatever it adds to [render] is what the canvas shows.
  ///
  /// Called directly, it runs the release loop itself on wall-clock timers.
  /// It does not know the canvas size then, so an [Emitter.area] emitter
  /// sees an empty canvas.
  Future<void> emit(List<Particle> particles, List<Particle> render) async {
    if (_calledByEngine) {
      // No subclass replaced this method: let the engine drive emission.
      _engineTakesOver = true;
      return;
    }
    for (int index = 0; index < particles.length;) {
      for (int cluster = 0;
          cluster < clusterSize && index < particles.length;
          cluster++) {
        particles[index].updatePosition = spawnPosition(Size.zero);
        render.add(particles[index]);
        index++;
      }

      await Future.delayed(delay);
    }
  }

  static bool _calledByEngine = false;
  static bool _engineTakesOver = false;

  /// Starts emission on behalf of an engine by calling [emit].
  ///
  /// Returns true when the engine should release the particles itself (the
  /// normal case), false when a subclass's own `emit` is doing it.
  @internal
  bool beginEmission(List<Particle> particles, List<Particle> render) {
    _calledByEngine = true;
    _engineTakesOver = false;
    try {
      unawaited(emit(particles, render));
    } finally {
      _calledByEngine = false;
    }
    return _engineTakesOver;
  }

  /// Sends [particle] back to the emitter: new spawn position, initial
  /// velocity and age zero.
  ///
  /// This form does not know the canvas size. The engine calls [respawn],
  /// which does.
  void recycle(Particle particle) {
    particle.updatePosition = spawnPosition(Size.zero);

    // Reset the particle velocity to its initial value on recycle - in case of physics
    particle.updateVelocity = particle.velocity;
    particle.updateAge = 0.0;
  }

  /// Sends [particle] back to the emitter on a canvas of [size], drawing
  /// randomness from [random]. Called by the engine when a particle of a
  /// recycling emitter leaves the canvas or outlives its lifetime.
  void respawn(Particle particle, Size size, Random random) {
    if (runtimeType != Emitter) {
      // A subclass may have customised [recycle]; let it run, then place
      // the particle properly when the spawn region depends on the size.
      recycle(particle);
      if (area != null) particle.position = spawnPosition(size, random);
      return;
    }
    particle.position = spawnPosition(size, random);
    particle.currentVelocity = particle.velocity;
    particle.age = 0.0;
  }

  /// Shorthand factory for creating a [BurstEmitter]. Takes the same
  /// arguments as the [BurstEmitter] constructor.
  static BurstEmitter burst({
    Offset Function(Size size)? position,
    Rect Function(Size size)? area,
    required int particleCount,
    required Particle Function(int index, int total) particleFactory,
    BurstPattern pattern = const RadialBurst(),
    Duration initialDelay = Duration.zero,
    int repeatCount = 1,
    Duration repeatInterval = Duration.zero,
    double positionRadius = 0.0,
    ParticlePhysics? physics,
    bool enableTrails = false,
    BurstEmitterController? controller,
    int maxPoolSize = 500,
    void Function(Particle particle)? onParticleExpired,
  }) {
    return BurstEmitter(
      position: position,
      area: area,
      particleCount: particleCount,
      particleFactory: particleFactory,
      pattern: pattern,
      initialDelay: initialDelay,
      repeatCount: repeatCount,
      repeatInterval: repeatInterval,
      positionRadius: positionRadius,
      physics: physics,
      enableTrails: enableTrails,
      controller: controller,
      maxPoolSize: maxPoolSize,
      onParticleExpired: onParticleExpired,
    );
  }
}
