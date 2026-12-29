import 'dart:math';
import 'dart:ui';

/// How a [BurstEmitter] spreads the velocities of the particles in a burst.
///
/// Angles are in radians, measured clockwise from "right" in screen space:
/// `0` is right, `pi / 2` is down, `-pi / 2` is straight up. Speeds are in
/// pixels per second.
///
/// * [RadialBurst] — every direction (explosions, pops, fireworks).
/// * [ConeBurst] — inside a cone (confetti cannons, fountains, sprays).
/// * [DirectionalBurst] — one direction with a little jitter (jets, sparks).
/// * [CustomBurst] — your own function.
sealed class BurstPattern {
  /// Const constructor for subclasses.
  const BurstPattern();

  /// Returns the launch velocity of particle [index] out of [total].
  Offset resolveVelocity(int index, int total, Random rng);
}

/// Fires particles evenly in all directions.
///
/// ```dart
/// const RadialBurst(minSpeed: 150, maxSpeed: 400)
/// ```
class RadialBurst extends BurstPattern {
  /// Creates a radial spread with speeds between [minSpeed] and [maxSpeed].
  const RadialBurst({
    this.minSpeed = 100.0,
    this.maxSpeed = 300.0,
  });

  /// Slowest launch speed in px/s.
  final double minSpeed;

  /// Fastest launch speed in px/s.
  final double maxSpeed;

  @override
  Offset resolveVelocity(int index, int total, Random rng) {
    // A lone particle has no ring to take a place in: any direction.
    final angle = total <= 1
        ? rng.nextDouble() * 2 * pi
        : (index / total) * 2 * pi + rng.nextDouble() * 0.1;
    final speed = minSpeed + rng.nextDouble() * (maxSpeed - minSpeed);
    return Offset(cos(angle) * speed, sin(angle) * speed);
  }
}

/// Fires particles randomly inside a cone.
///
/// ```dart
/// // A fountain: straight up, 45° to either side.
/// const ConeBurst(angle: -pi / 2, spread: pi / 4, minSpeed: 300, maxSpeed: 600)
/// ```
class ConeBurst extends BurstPattern {
  /// Creates a cone centered on [angle] that opens [spread] radians to
  /// either side.
  const ConeBurst({
    this.angle = -pi / 2,
    this.spread = pi / 4,
    this.minSpeed = 100.0,
    this.maxSpeed = 300.0,
  });

  /// Center direction of cone in radians. Default: straight up (-π/2).
  final double angle;

  /// Half-angle of cone in radians. e.g. π/4 = 45° to either side.
  final double spread;

  /// Slowest launch speed in px/s.
  final double minSpeed;

  /// Fastest launch speed in px/s.
  final double maxSpeed;

  @override
  Offset resolveVelocity(int index, int total, Random rng) {
    final a = angle + (rng.nextDouble() * 2 - 1) * spread;
    final speed = minSpeed + rng.nextDouble() * (maxSpeed - minSpeed);
    return Offset(cos(a) * speed, sin(a) * speed);
  }
}

/// Fires particles in one direction with a small random spread.
///
/// ```dart
/// // A jet to the right.
/// const DirectionalBurst(angle: 0, spreadVariance: 0.15)
/// ```
class DirectionalBurst extends BurstPattern {
  /// Creates a jet along [angle] with up to [spreadVariance] radians of
  /// jitter either side.
  const DirectionalBurst({
    this.angle = -pi / 2,
    this.spreadVariance = 0.2,
    this.minSpeed = 100.0,
    this.maxSpeed = 300.0,
  });

  /// Direction in radians. Default: straight up (-π/2).
  final double angle;

  /// Random variance added to angle per particle (radians).
  final double spreadVariance;

  /// Slowest launch speed in px/s.
  final double minSpeed;

  /// Fastest launch speed in px/s.
  final double maxSpeed;

  @override
  Offset resolveVelocity(int index, int total, Random rng) {
    final a = angle + (rng.nextDouble() * 2 - 1) * spreadVariance;
    final speed = minSpeed + rng.nextDouble() * (maxSpeed - minSpeed);
    return Offset(cos(a) * speed, sin(a) * speed);
  }
}

/// Computes each particle's launch velocity with your own function.
///
/// ```dart
/// // A perfect ring.
/// CustomBurst((index, total) {
///   final a = index / total * 2 * pi;
///   return Offset(cos(a), sin(a)) * 220;
/// })
/// ```
class CustomBurst extends BurstPattern {
  /// Creates a pattern from [velocityBuilder].
  const CustomBurst(this.velocityBuilder);

  /// Returns the launch velocity (px/s) of particle `index` out of `total`.
  final Offset Function(int index, int total) velocityBuilder;

  @override
  Offset resolveVelocity(int index, int total, Random rng) {
    return velocityBuilder(index, total);
  }
}
