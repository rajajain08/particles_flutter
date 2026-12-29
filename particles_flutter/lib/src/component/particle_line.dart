import 'package:flutter/rendering.dart';
import 'package:particles_flutter/src/component/particle/particle.dart';

/// Styling for the lines drawn between close particles when
/// `Particles.connectDots` is enabled — the classic "particle network" /
/// constellation look — and for the lines from the pointer to the particles
/// around it (`ParticleInteraction.connectPointer`).
///
/// ```dart
/// Particles(
///   connectDots: true,
///   connectionStyle: const ConnectionStyle(
///     maxDistance: 140,
///     color: Colors.white24,
///     strokeWidth: 1,
///   ),
///   particles: dots,
/// )
/// ```
class ConnectionStyle {
  /// Creates a connection style.
  const ConnectionStyle({
    this.maxDistance = 110,
    this.color,
    this.strokeWidth = 1.2,
    this.distanceFade = true,
  });

  /// Particles closer than this (in px) get connected. It is also how far
  /// the lines of `ParticleInteraction.connectPointer` reach from the
  /// pointer.
  final double maxDistance;

  /// Line color. `null` uses the color of one of the two particles, and the
  /// line then fades with them: it is never more opaque than the fainter of
  /// its two ends. A line to the pointer takes the color of its particle.
  final Color? color;

  /// Line stroke width.
  final double strokeWidth;

  /// Fade the line out as the distance approaches [maxDistance].
  final bool distanceFade;
}

/// One connecting line between two particles (or between a particle and
/// the pointer, for which an invisible particle stands in as the
/// [destination]). Created, pooled and painted by the engine; you normally
/// never need this class — style the lines with [ConnectionStyle] instead.
class ParticleLine extends CustomPainter {
  /// Creates a line from [origin] to [destination] that is [length] px long.
  ParticleLine(this.origin, this.destination, this.length,
      [this.style = const ConnectionStyle()]);

  /// The paint used for the most recently drawn line.
  static Paint? randomColorPaint;

  static final Paint _linePaint = Particle.sharedPaint();

  /// Particle the line starts at (and takes its color from).
  Particle origin;

  /// Particle the line ends at.
  Particle destination;

  /// Distance between the two particles in pixels.
  double length;

  /// How the line is drawn.
  ConnectionStyle style;

  /// The color a line borrows from its particles when the style names none:
  /// the origin's color, at the opacity of whichever end is fainter.
  Color get endpointColor {
    final from = origin.paintColor;
    final toAlpha = destination.paintColor.a;
    return toAlpha < from.a ? from.withValues(alpha: toAlpha) : from;
  }

  /// Points the pooled line at a new pair of particles.
  void reset(Particle newOrigin, Particle newDestination, double newLength) {
    origin = newOrigin;
    destination = newDestination;
    length = newLength;
  }

  @override
  void paint(Canvas canvas, Size size) {
    var color = style.color ?? endpointColor;
    if (style.distanceFade) {
      final fade = (1 - length / style.maxDistance).clamp(0.0, 1.0);
      color = color.withValues(alpha: color.a * fade);
    }
    final paint = _linePaint
      ..color = color
      ..strokeWidth = style.strokeWidth;
    randomColorPaint = paint;
    canvas.drawLine(origin.position, destination.position, paint);
  }

  @override
  bool shouldRepaint(ParticleLine oldDelegate) => true;
}
