import 'dart:ui';

import 'package:particles_flutter/src/component/particle/particle.dart';

/// What happens when a particle reaches the edge of the [Particles] canvas.
///
/// ```dart
/// Particles(
///   boundType: BoundType.wrapAround, // endless starfield / snow
///   particles: stars,
/// )
/// ```
///
/// Both spellings work: the lowerCamelCase constants ([none], [wrapAround],
/// [bounce]) are aliases of the original PascalCase values ([None],
/// [WrapAround], [Bounce]).
enum BoundType {
  /// Particles leave the canvas and keep going. With a recycling [Emitter]
  /// they are sent back to the emitter instead.
  // ignore: constant_identifier_names
  None,

  /// Particles leaving one edge re-enter from the opposite edge.
  // ignore: constant_identifier_names
  WrapAround,

  /// Particles bounce off the edges. `Particles.restitution` sets how much
  /// of their speed they keep.
  // ignore: constant_identifier_names
  Bounce;

  /// Alias of [None]: particles leave the canvas.
  static const BoundType none = None;

  /// Alias of [WrapAround]: particles re-enter from the opposite edge.
  static const BoundType wrapAround = WrapAround;

  /// Alias of [Bounce]: particles bounce off the edges, keeping as much of
  /// their speed as `Particles.restitution` says.
  static const BoundType bounce = Bounce;
}

/// Wraps a position that left the `0..maxX` × `0..maxY` box back in from the
/// opposite side.
Offset getWrapPosition(double nextX, double nextY, double maxX, double maxY) {
  if (nextX > maxX) {
    // Exceeding right bound
    nextX = nextX - maxX;
  } else if (nextX < 0) {
    // Exceeding left bound
    nextX = nextX + maxX;
  }
  if (nextY > maxY) {
    // Exceeding bottom bound
    nextY = nextY - maxY;
  } else if (nextY < 0) {
    // Exceeding top bound
    nextY = nextY + maxY;
  }
  return Offset(nextX, nextY);
}

/// Clamps a position to the `0..maxX` × `0..maxY` box and reflects
/// [particle]'s velocity on the axis that hit a wall.
Offset checkForBounce(
    double nextX, double nextY, double maxX, double maxY, Particle particle) {
  if (nextX > maxX) {
    // Exceeding right bound
    particle.updateVelocity =
        Offset(-particle.currentVelocity.dx, particle.currentVelocity.dy);
    nextX = maxX;
  } else if (nextX < 0) {
    // Exceeding left bound
    particle.updateVelocity =
        Offset(-particle.currentVelocity.dx, particle.currentVelocity.dy);
    nextX = 0;
  }
  if (nextY > maxY) {
    // Exceeding bottom bound
    particle.updateVelocity =
        Offset(particle.currentVelocity.dx, -particle.currentVelocity.dy);
    nextY = maxY;
  } else if (nextY < 0) {
    // Exceeding top bound
    particle.updateVelocity =
        Offset(particle.currentVelocity.dx, -particle.currentVelocity.dy);
    nextY = 0;
  }
  return Offset(nextX, nextY);
}

/// Whether a position is more than [overflow] pixels outside the
/// `0..maxX` × `0..maxY` box.
bool outOfBound(double nextX, double nextY, double maxX, double maxY,
    {double overflow = 5}) {
  return nextX > maxX + overflow ||
      nextX < 0 - overflow ||
      nextY > maxY + overflow ||
      nextY < 0 - overflow;
}
