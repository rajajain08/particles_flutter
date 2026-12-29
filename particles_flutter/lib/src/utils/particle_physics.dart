import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/painting.dart';

/// A point that pulls particles toward it (positive [strength]) or pushes
/// them away (negative [strength]) while they're within [radius].
///
/// Force falls off linearly with distance — full strength at the attractor's
/// center, zero at [radius]. [position] is a callback so the attractor can
/// follow a moving point (e.g. the user's finger) every frame.
///
/// ```dart
/// Offset pointer = Offset.zero; // updated from a Listener/MouseRegion
///
/// ParticlePhysics(
///   gravityScale: 0,
///   maxSpeed: 400,
///   attractors: [
///     Attractor(
///       position: () => pointer,
///       strength: 4000, // negative repels
///       radius: 260,
///     ),
///   ],
/// )
/// ```
class Attractor {
  /// Creates an attraction (or, with negative [strength], repulsion) point.
  const Attractor({
    required this.position,
    required this.strength,
    required this.radius,
  });

  /// Attractor's location in the engine's coordinate space, evaluated fresh
  /// every frame.
  final Offset Function() position;

  /// Acceleration (px/s²) at the attractor's center. Positive pulls
  /// particles in, negative pushes them away.
  final double strength;

  /// Distance in pixels beyond which the attractor has no effect.
  final double radius;

  /// Returns the velocity delta this attractor applies to a particle at
  /// [particlePosition] over [deltaTime].
  Offset forceOn(Offset particlePosition, double deltaTime) {
    final center = position();
    final dx = center.dx - particlePosition.dx;
    final dy = center.dy - particlePosition.dy;
    final distance = sqrt(dx * dx + dy * dy);
    if (distance <= 0.0001 || distance >= radius) return Offset.zero;

    final falloff = 1.0 - (distance / radius);
    final magnitude = strength * falloff * deltaTime;
    return Offset(dx / distance * magnitude, dy / distance * magnitude);
  }
}

/// Forces applied to particles every frame: gravity, wind, air drag,
/// turbulence, steering and [Attractor]s, with an optional speed cap.
///
/// Pass it to `Particles.particlePhysics` (main particle pool) or
/// `BurstEmitter.physics` (that emitter's burst particles). All values are
/// in logical pixels and seconds.
///
/// ```dart
/// // Snow: gentle gravity, a breeze to the right and some swirl.
/// const ParticlePhysics(
///   gravityScale: 12,
///   wind: Offset(8, 0),
///   turbulence: 30,
///   maxSpeed: 90,
/// )
///
/// // Confetti: strong gravity, air resistance slows the launch.
/// const ParticlePhysics(gravityScale: 600, drag: 1.6)
///
/// // Fireflies: no gravity, wander around but keep their own pace.
/// const ParticlePhysics(gravityScale: 0, turbulence: 30, steering: 0.6)
/// ```
class ParticlePhysics {
  /// Creates a set of forces. Every force defaults to "off" except gravity,
  /// which defaults to a light `9.8` px/s² downward.
  const ParticlePhysics({
    this.gravityScale = 9.8,
    this.attractors = const [],
    this.maxSpeed,
    this.wind = Offset.zero,
    this.drag = 0,
    this.turbulence = 0,
    this.turbulenceScale = 140,
    this.steering = 0,
    this.spring = 0,
    this.springDamping = 1,
  })  : assert(drag >= 0, 'drag cannot be negative'),
        assert(steering >= 0, 'steering cannot be negative'),
        assert(spring >= 0, 'spring cannot be negative'),
        assert(springDamping >= 0, 'springDamping cannot be negative'),
        assert(turbulenceScale > 0, 'turbulenceScale must be positive');

  /// Downward acceleration in px/s². Negative values make particles rise.
  /// `0` disables gravity.
  final double gravityScale;

  /// Attraction/repulsion points applied every frame alongside gravity.
  final List<Attractor> attractors;

  /// Caps particle speed (px/s) after all forces are applied. Without a
  /// cap, attractors can accelerate particles indefinitely as they pass
  /// close to the attractor's center every frame. `null` = no cap.
  final double? maxSpeed;

  /// Constant acceleration in px/s² — a steady breeze. `Offset(30, 0)`
  /// pushes everything to the right.
  final Offset wind;

  /// Air resistance: the fraction of speed shed per second (roughly).
  /// `0` is a vacuum; `1`–`3` gives confetti and sparks their quick launch
  /// and slow drift.
  final double drag;

  /// Strength (px/s²) of a smooth, slowly changing swirl field that nudges
  /// particles around — organic drift for snow, fireflies, embers, dust.
  /// `0` disables it.
  final double turbulence;

  /// Approximate size in pixels of the [turbulence] swirls. Larger values
  /// make neighbouring particles move together; smaller values make each
  /// particle wander on its own.
  final double turbulenceScale;

  /// How strongly (per second) each particle steers back toward its own
  /// initial `velocity`. `0` disables it.
  ///
  /// Use it with [turbulence] or [attractors] so particles can be disturbed
  /// without drifting off forever: snow keeps falling, fireflies keep
  /// wandering at their own pace, a swarm settles after the pointer leaves.
  /// `0.5`–`2` is a gentle pull; higher values snap back quickly.
  ///
  /// Particles fired by a `BurstEmitter` are normally built with a zero
  /// `velocity` (the burst pattern launches them), so for bursts steering
  /// simply slows them down, like [drag].
  final double steering;

  /// How hard a particle is pulled toward its `Particle.target`: the
  /// stiffness of a spring between the two, in 1/s². `0` (the default)
  /// switches it off; particles without a target are never affected.
  ///
  /// This is what makes particles assemble into a shape and come back to it
  /// after being pushed away: text, logos, grids, morphing between layouts.
  /// Around `30` drifts into place in about a second, `120` snaps.
  ///
  /// ```dart
  /// Particles(
  ///   particlePhysics: const ParticlePhysics(gravityScale: 0, spring: 60),
  ///   particles: [
  ///     for (final point in points)
  ///       CircularParticle(
  ///         radius: 1.5,
  ///         color: Colors.white,
  ///         velocity: Offset.zero,
  ///         target: point,
  ///       ),
  ///   ],
  /// )
  /// ```
  final double spring;

  /// How quickly a [spring] stops swinging. `1` (the default) is critical
  /// damping: the particle arrives at its target without overshooting.
  /// Lower values wobble around it first, `0` never settles, higher values
  /// creep in.
  final double springDamping;

  /// Returns [velocity] after [deltaTime] seconds of gravity.
  Offset applyGravity(Offset velocity, double deltaTime) {
    return Offset(velocity.dx, velocity.dy + gravityScale * deltaTime);
  }

  /// Sums every attractor's force on a particle at [position] into a
  /// velocity delta for this frame.
  Offset applyAttractors(Offset position, double deltaTime) {
    var dx = 0.0, dy = 0.0;
    for (final attractor in attractors) {
      final force = attractor.forceOn(position, deltaTime);
      dx += force.dx;
      dy += force.dy;
    }
    return Offset(dx, dy);
  }

  /// Clamps [velocity] to [maxSpeed] if set, preserving direction.
  Offset clampSpeed(Offset velocity) {
    final cap = maxSpeed;
    if (cap == null) return velocity;
    final speed = velocity.distance;
    if (speed <= cap || speed == 0) return velocity;
    final scale = cap / speed;
    return Offset(velocity.dx * scale, velocity.dy * scale);
  }

  // One period of a sine in 4096 steps (a step is under a tenth of a
  // degree).
  static const int _waveSize = 4096;
  static const int _waveMask = _waveSize - 1;
  static const int _quarterWave = _waveSize ~/ 4;
  static final Float64List _wave = Float64List.fromList([
    for (var i = 0; i < _waveSize; i++) sin(i * 2 * pi / _waveSize),
  ]);

  /// Where the angle [radians] falls in [_wave].
  static int _waveIndex(double radians) {
    // NaN, infinity and absurd coordinates would not survive the integer
    // math; they simply read the start of the table.
    if (!(radians > -1e8 && radians < 1e8)) return 0;
    return (radians * (_waveSize / (2 * pi))).floor() & _waveMask;
  }

  /// Returns the new velocity of a particle at [position] moving at
  /// [velocity] after [deltaTime] seconds of every configured force.
  ///
  /// [time] is the engine clock in seconds; it animates the [turbulence]
  /// field. [cruiseVelocity] is the velocity [steering] pulls back toward —
  /// the engine passes the particle's initial `velocity`. [target] is the
  /// point [spring] pulls toward — the engine passes `Particle.target`.
  Offset integrate(
    Offset velocity,
    Offset position,
    double deltaTime, {
    double time = 0,
    Offset cruiseVelocity = Offset.zero,
    Offset? target,
  }) {
    // A subclass may have overridden the individual force methods; route
    // gravity, attractors and the speed cap through them in that case.
    final bool custom = runtimeType != ParticlePhysics;
    double vx, vy;
    if (custom) {
      final afterGravity = applyGravity(velocity, deltaTime);
      vx = afterGravity.dx + wind.dx * deltaTime;
      vy = afterGravity.dy + wind.dy * deltaTime;
    } else {
      vx = velocity.dx + wind.dx * deltaTime;
      vy = velocity.dy + (gravityScale + wind.dy) * deltaTime;
    }

    if (turbulence != 0) {
      // A cheap, smooth flow field made of two layers of drifting vortices.
      // Each layer is the curl of a scalar potential, so the field has no
      // sinks: particles swirl around instead of bunching up.
      //
      // The sines and cosines come from a table: this runs for every
      // particle on every frame, and a field of noise does not need the
      // last digits.
      final k = 2 * pi / turbulenceScale;
      final wave = _wave;
      final i1 = _waveIndex(position.dx * k + time * 0.31);
      final j1 = _waveIndex(position.dy * k - time * 0.23);
      // Second layer: finer, rotated and drifting the other way.
      final i2 = _waveIndex(
          (position.dx * 0.8 + position.dy * 0.6) * k * 1.9 - time * 0.4);
      final j2 = _waveIndex(
          (position.dy * 0.8 - position.dx * 0.6) * k * 1.9 + time * 0.29);
      final sinX1 = wave[i1], cosX1 = wave[(i1 + _quarterWave) & _waveMask];
      final sinY1 = wave[j1], cosY1 = wave[(j1 + _quarterWave) & _waveMask];
      final sinX2 = wave[i2], cosX2 = wave[(i2 + _quarterWave) & _waveMask];
      final sinY2 = wave[j2], cosY2 = wave[(j2 + _quarterWave) & _waveMask];
      final ax2 = -sinX2 * sinY2, ay2 = -cosX2 * cosY2;
      final push = turbulence * deltaTime;
      vx += (-sinX1 * sinY1 * 0.65 + (ax2 * 0.8 - ay2 * 0.6) * 0.35) * push;
      vy += (-cosX1 * cosY1 * 0.65 + (ax2 * 0.6 + ay2 * 0.8) * 0.35) * push;
    }

    if (custom) {
      final pull = applyAttractors(position, deltaTime);
      vx += pull.dx;
      vy += pull.dy;
    } else if (attractors.isNotEmpty) {
      for (var i = 0; i < attractors.length; i++) {
        final force = attractors[i].forceOn(position, deltaTime);
        vx += force.dx;
        vy += force.dy;
      }
    }

    if (drag > 0) {
      final damping = 1 / (1 + drag * deltaTime);
      vx *= damping;
      vy *= damping;
    }

    if (spring > 0 && target != null) {
      // A damped spring, stepped implicitly so that even a stiff one on a
      // long frame settles instead of exploding.
      final damping = 2 * sqrt(spring) * springDamping;
      final denominator =
          1 + damping * deltaTime + spring * deltaTime * deltaTime;
      vx = (vx + spring * (target.dx - position.dx) * deltaTime) / denominator;
      vy = (vy + spring * (target.dy - position.dy) * deltaTime) / denominator;
    }

    if (steering > 0) {
      // Implicit step toward the cruise velocity: stable for any deltaTime.
      final pull = steering * deltaTime;
      final blend = pull / (1 + pull);
      vx += (cruiseVelocity.dx - vx) * blend;
      vy += (cruiseVelocity.dy - vy) * blend;
    }

    if (custom) return clampSpeed(Offset(vx, vy));

    final cap = maxSpeed;
    if (cap != null) {
      final speedSquared = vx * vx + vy * vy;
      if (speedSquared > cap * cap) {
        final scale = cap / sqrt(speedSquared);
        vx *= scale;
        vy *= scale;
      }
    }
    return Offset(vx, vy);
  }
}
