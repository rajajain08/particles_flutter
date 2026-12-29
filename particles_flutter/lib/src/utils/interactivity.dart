import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:particles_flutter/src/component/particle/particle.dart';
import 'package:particles_flutter/src/component/particle_scope.dart';

/// Lets the pointer push particles around: a tap (or click) shoves nearby
/// particles away, and on desktop/web the hovering cursor parts them.
///
/// Pass it to `Particles.interaction`:
///
/// ```dart
/// Particles(
///   particles: dots,
///   boundType: BoundType.wrapAround,
///   interaction: const ParticleInteraction(
///     awayRadius: 150,      // tap pushes particles this far
///     enableHover: true,    // mouse cursor repels too
///     hoverRadius: 90,      // ...within this distance (default: awayRadius)
///   ),
/// )
/// ```
///
/// The interaction layer covers the whole canvas and takes tap gestures on
/// it. Leave `interaction` unset when the particles are a see-through
/// overlay above tappable UI.
class ParticleInteraction extends StatefulWidget {
  /// Creates tap and hover interaction for a [Particles] engine.
  const ParticleInteraction({
    super.key,
    this.onTapAnimation = true,
    this.awayRadius = 100,
    this.awayAnimationDuration = const Duration(milliseconds: 600),
    this.awayAnimationCurve = Curves.easeIn,
    this.enableHover = false,
    double? hoverRadius,
  }) : _hoverRadius = hoverRadius;

  /// An interaction that does nothing.
  const ParticleInteraction.none({
    super.key,
    this.onTapAnimation = false,
    this.awayRadius = 0,
    this.awayAnimationDuration = Duration.zero,
    this.awayAnimationCurve = Curves.easeIn,
    this.enableHover = false,
    double? hoverRadius = 0,
  }) : _hoverRadius = hoverRadius;

  /// Radius of a tap, in pixels. Particles inside it are pushed out to its
  /// edge.
  final double awayRadius;

  /// Whether particles glide away from a tap (true) or jump there instantly
  /// (false).
  final bool onTapAnimation;

  /// How long the glide away from a tap takes.
  final Duration awayAnimationDuration;

  /// Easing of the glide away from a tap.
  final Curve awayAnimationCurve;

  /// Whether a hovering mouse cursor pushes particles away.
  final bool enableHover;

  /// Radius of the cursor's push, in pixels. Particles within this distance
  /// are pushed out to its edge. Defaults to [awayRadius], so the cursor
  /// reaches as far as a tap does.
  double get hoverRadius => _hoverRadius ?? awayRadius;
  final double? _hoverRadius;

  @override
  State<ParticleInteraction> createState() => _InteractivityState();
}

class _InteractivityState extends State<ParticleInteraction>
    with TickerProviderStateMixin {
  final List<AnimationController> _activeControllers = [];

  /// The engine's live particle list, provided via [ParticleScope].
  List<Particle> get _particles => ParticleScope.of(context);

  /// Where a particle at [position] ends up after a push of [radius] from
  /// [center], or null when it is out of reach.
  static Offset? _pushed(Offset position, Offset center, double radius) {
    final dx = position.dx - center.dx;
    final dy = position.dy - center.dy;
    final distance = sqrt(dx * dx + dy * dy);
    if (distance >= radius) return null;
    // A particle exactly under the pointer has no direction to flee in.
    if (distance <= 0.0001) return position;
    final push = (radius - distance) / distance;
    return Offset(position.dx + dx * push, position.dy + dy * push);
  }

  void _onTap(Offset tap) {
    final radius = widget.awayRadius;
    if (radius <= 0) return;
    final particles = _particles;

    if (!widget.onTapAnimation ||
        widget.awayAnimationDuration <= Duration.zero) {
      for (int i = 0; i < particles.length; i++) {
        final target = _pushed(particles[i].position, tap, radius);
        if (target != null) particles[i].updatePosition = target;
      }
      ParticleScope.notifyMoved(context);
      return;
    }

    // Animate only the particles in reach, with one listener for the lot.
    final affected = <Particle>[];
    final begins = <Offset>[];
    final ends = <Offset>[];
    for (int i = 0; i < particles.length; i++) {
      final p = particles[i];
      final target = _pushed(p.position, tap, radius);
      if (target == null) continue;
      affected.add(p);
      begins.add(p.position);
      ends.add(target);
    }
    if (affected.isEmpty) return;

    final controller = AnimationController(
      duration: widget.awayAnimationDuration,
      vsync: this,
    );
    _activeControllers.add(controller);
    final curve = widget.awayAnimationCurve;
    controller.addListener(() {
      // Positions are mutated directly; asking the engine to repaint is
      // enough (and is what keeps a paused scene in step), no setState.
      final t = curve.transform(controller.value);
      for (int i = 0; i < affected.length; i++) {
        affected[i].updatePosition = Offset.lerp(begins[i], ends[i], t)!;
      }
      if (mounted) ParticleScope.notifyMoved(context);
    });
    controller.forward().whenCompleteOrCancel(() {
      if (_activeControllers.remove(controller)) controller.dispose();
    });
  }

  void _onHover(Offset pointer) {
    final particles = _particles;
    final radius = widget.hoverRadius;
    for (int i = 0; i < particles.length; i++) {
      final target = _pushed(particles[i].position, pointer, radius);
      if (target != null) particles[i].updatePosition = target;
    }
    ParticleScope.notifyMoved(context);
  }

  @override
  void dispose() {
    for (final c in _activeControllers) {
      c.dispose();
    }
    _activeControllers.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: MouseCursor.defer,
      onHover:
          widget.enableHover ? (event) => _onHover(event.localPosition) : null,
      child: GestureDetector(
        onTapDown: (TapDownDetails details) => _onTap(details.localPosition),
      ),
    );
  }
}
