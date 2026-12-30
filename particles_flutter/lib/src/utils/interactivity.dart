import 'dart:math';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/widgets.dart';
import 'package:particles_flutter/src/component/particle/particle.dart';
import 'package:particles_flutter/src/component/particle_scope.dart';

/// What the pointer does to the particles around it. Chosen with
/// [ParticleInteraction.mode].
///
/// ```dart
/// Particles(
///   particles: dots,
///   interaction: const ParticleInteraction(
///     mode: PointerMode.attract,
///     enableHover: true, // follow the mouse cursor, not only a finger
///   ),
/// )
/// ```
enum PointerMode {
  /// Pushes particles away. A tap shoves everything within
  /// [ParticleInteraction.awayRadius] out to its edge, and a hovering
  /// cursor parts the particles around it. The default, and what the
  /// package has always done.
  repel,

  /// Gathers particles. While a finger is down (or the cursor hovers)
  /// every particle within reach is drawn in and mills about around the
  /// pointer, following it as it moves. When the pointer lifts or leaves,
  /// they go their own way again.
  attract,

  /// Stirs particles. Those within reach are swept into orbit around the
  /// pointer, like cream in a stirred cup, the middle turning quickest:
  /// clockwise, or counter-clockwise with a negative
  /// [ParticleInteraction.strength]. They drift off again when the pointer
  /// lifts or leaves.
  swirl,
}

/// Lets the pointer act on the particles: push them away, gather them or
/// stir them, and optionally be joined to them by lines.
///
/// Pass it to `Particles.interaction`. With no arguments a tap (or click)
/// shoves nearby particles away:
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
/// [mode] changes what the pointer does. [PointerMode.attract] and
/// [PointerMode.swirl] work for as long as a finger is down — press and
/// drag — and, with [enableHover], wherever the mouse cursor is:
///
/// ```dart
/// Particles(
///   particles: dots,
///   boundType: BoundType.bounce,
///   connectDots: true,
///   interaction: const ParticleInteraction(
///     mode: PointerMode.attract,
///     enableHover: true,
///     connectPointer: true, // lines from the pointer to the dots near it
///   ),
/// )
/// ```
///
/// The interaction layer covers the whole canvas and takes the pointer
/// events on it. Leave `interaction` unset when the particles are a
/// see-through overlay above tappable UI.
class ParticleInteraction extends StatefulWidget {
  /// Creates pointer interaction for a [Particles] engine.
  const ParticleInteraction({
    super.key,
    this.onTapAnimation = true,
    this.awayRadius = 100,
    this.awayAnimationDuration = const Duration(milliseconds: 600),
    this.awayAnimationCurve = Curves.easeIn,
    this.enableHover = false,
    double? hoverRadius,
    this.mode = PointerMode.repel,
    this.strength = 600,
    this.connectPointer = false,
  }) : _hoverRadius = hoverRadius;

  /// An interaction that moves nothing: both radii are zero, so [mode] and
  /// [strength] have nothing to act on unless a radius is given as well.
  ///
  /// On its own it does nothing at all. With [connectPointer] it is the
  /// way to draw the lines without disturbing the particles:
  ///
  /// ```dart
  /// const ParticleInteraction.none(enableHover: true, connectPointer: true)
  /// ```
  const ParticleInteraction.none({
    super.key,
    this.onTapAnimation = false,
    this.awayRadius = 0,
    this.awayAnimationDuration = Duration.zero,
    this.awayAnimationCurve = Curves.easeIn,
    this.enableHover = false,
    double? hoverRadius = 0,
    this.mode = PointerMode.repel,
    this.strength = 600,
    this.connectPointer = false,
  }) : _hoverRadius = hoverRadius;

  /// Reach of a touch (or a held mouse button), in pixels.
  ///
  /// With [PointerMode.repel] this is the radius of a tap: particles inside
  /// it are pushed out to its edge. With the other modes it is how far from
  /// the finger particles are attracted or stirred.
  final double awayRadius;

  /// Whether particles glide away from a tap (true) or jump there instantly
  /// (false). Only used by [PointerMode.repel].
  final bool onTapAnimation;

  /// How long the glide away from a tap takes. Only used by
  /// [PointerMode.repel].
  final Duration awayAnimationDuration;

  /// Easing of the glide away from a tap. Only used by [PointerMode.repel].
  final Curve awayAnimationCurve;

  /// Whether a hovering mouse cursor acts on the particles too: it pushes,
  /// attracts or stirs them according to [mode], within [hoverRadius], and
  /// [connectPointer] draws its lines to it. Without it only a touch or a
  /// held mouse button does anything.
  final bool enableHover;

  /// Reach of the hovering cursor, in pixels: with [PointerMode.repel]
  /// particles within this distance are pushed out to its edge, with the
  /// other modes they are attracted or stirred. Defaults to [awayRadius],
  /// so the cursor reaches as far as a touch does.
  double get hoverRadius => _hoverRadius ?? awayRadius;
  final double? _hoverRadius;

  /// What the pointer does to the particles within its reach. Defaults to
  /// [PointerMode.repel].
  ///
  /// [PointerMode.attract] and [PointerMode.swirl] are forces: they change
  /// each particle's `currentVelocity` a little every frame, on the
  /// engine's clock, so the motion is smooth, the same at every frame
  /// rate, slowed by `Particles.timeScale` and still while the scene is
  /// `paused`. What happens once the pointer lets go depends on the scene.
  /// Where nothing else acts on the particles — no
  /// `Particles.particlePhysics`, no `Particles.restitution` below 1 — they
  /// ease back to the velocity they were created with. Otherwise the
  /// scene's own forces take over: give the physics some `steering` or
  /// `drag` if the particles should calm down again.
  ///
  /// ```dart
  /// // A whirlpool under the finger.
  /// const ParticleInteraction(mode: PointerMode.swirl, awayRadius: 140)
  /// ```
  final PointerMode mode;

  /// How hard the pointer acts in [PointerMode.attract] and
  /// [PointerMode.swirl]: the strongest acceleration it gives a particle,
  /// in px/s². Defaults to `600`; `0` switches the force off.
  ///
  /// The sign only matters to [PointerMode.swirl], which turns
  /// counter-clockwise when it is negative. [PointerMode.repel] does not
  /// use it.
  ///
  /// ```dart
  /// const ParticleInteraction(mode: PointerMode.swirl, strength: -900)
  /// ```
  final double strength;

  /// Whether lines are drawn from the pointer to the particles around it —
  /// the "grab" look of a particle network.
  ///
  /// The lines exist only while the pointer is on the canvas (a finger
  /// down, or the cursor hovering with [enableHover]) and are styled by
  /// `Particles.connectionStyle` exactly like the lines between particles:
  /// they reach `maxDistance`, use its color and width, and fade with
  /// distance. They do not need `Particles.connectDots`; switch that on
  /// as well to draw the network between the particles.
  ///
  /// ```dart
  /// Particles(
  ///   particles: dots,
  ///   connectDots: true,
  ///   connectionStyle: const ConnectionStyle(maxDistance: 140),
  ///   // Lines only; the pointer moves nothing.
  ///   interaction: const ParticleInteraction.none(
  ///     enableHover: true,
  ///     connectPointer: true,
  ///   ),
  /// )
  /// ```
  final bool connectPointer;

  @override
  State<ParticleInteraction> createState() => _InteractivityState();
}

class _InteractivityState extends State<ParticleInteraction>
    with TickerProviderStateMixin {
  final List<AnimationController> _activeControllers = [];

  /// The engine's live particle list, provided via [ParticleScope].
  List<Particle> get _particles => ParticleScope.of(context);

  /// The engine's pointer as last written to, kept so it can be let go of
  /// when this widget goes away.
  ParticlePointer? _pointer;

  /// The finger (or held mouse button) being followed, if any.
  int? _pressed;

  /// Whether the mouse cursor is over the canvas right now.
  bool _cursorInside = false;

  /// Whether the engine needs to know where the pointer is: it does for the
  /// modes that are forces and for the lines to the pointer. A plain repel
  /// is done right here, in the tap and hover handlers.
  bool get _follows =>
      widget.mode != PointerMode.repel || widget.connectPointer;

  ParticlePointer? get _enginePointer =>
      _pointer = ParticleScope.pointerOf(context);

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
    if (!mounted) return;
    final particles = _particles;
    final radius = widget.hoverRadius;
    for (int i = 0; i < particles.length; i++) {
      final target = _pushed(particles[i].position, pointer, radius);
      if (target != null) particles[i].updatePosition = target;
    }
    ParticleScope.notifyMoved(context);
  }

  // --- The pointer the engine follows -------------------------------------

  void _press(PointerDownEvent event) {
    // One at a time: a second finger does not take the particles from the
    // first.
    if (!mounted || _pressed != null) return;
    _pressed = event.pointer;
    _enginePointer?.moveTo(event.localPosition, pressed: true);
  }

  void _drag(PointerMoveEvent event) {
    // (A finger that went down before this left the tree still reports
    // here when it moves or lifts.)
    if (!mounted || event.pointer != _pressed) return;
    _enginePointer?.moveTo(event.localPosition, pressed: true);
  }

  void _lift(PointerEvent event) {
    if (!mounted || event.pointer != _pressed) return;
    _pressed = null;
    // A mouse whose button is let go is still there, hovering — unless it
    // was dragged off the canvas first.
    if (event is PointerUpEvent &&
        event.kind == PointerDeviceKind.mouse &&
        widget.enableHover &&
        _cursorInside) {
      _enginePointer?.moveTo(event.localPosition, pressed: false);
    } else {
      _enginePointer?.release();
    }
  }

  void _hoverAt(Offset position) {
    if (!mounted) return;
    _cursorInside = true;
    if (_pressed == null) _enginePointer?.moveTo(position, pressed: false);
  }

  void _leave() {
    if (!mounted) return;
    _cursorInside = false;
    // A drag that started here goes on outside, until the button is let go.
    if (_pressed == null) _enginePointer?.release();
  }

  @override
  void didUpdateWidget(ParticleInteraction oldWidget) {
    super.didUpdateWidget(oldWidget);
    final pointer = _pointer;
    if (pointer == null || pointer.position == null) return;
    // What the pointer was doing may just have been switched off.
    if (!_follows || (!pointer.pressed && !widget.enableHover)) {
      _pressed = null;
      pointer.release();
    }
  }

  @override
  void dispose() {
    for (final c in _activeControllers) {
      c.dispose();
    }
    _activeControllers.clear();
    _pressed = null;
    _pointer?.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repels = widget.mode == PointerMode.repel;
    final follows = _follows;
    final hovers = widget.enableHover;
    final Widget layer = MouseRegion(
      cursor: MouseCursor.defer,
      onEnter:
          hovers && follows ? (event) => _hoverAt(event.localPosition) : null,
      onHover: hovers
          ? (event) {
              if (repels) _onHover(event.localPosition);
              if (follows) _hoverAt(event.localPosition);
            }
          : null,
      onExit: hovers && follows ? (event) => _leave() : null,
      child: GestureDetector(
        onTapDown: repels
            ? (TapDownDetails details) => _onTap(details.localPosition)
            : null,
      ),
    );
    if (!follows) return layer;
    return Listener(
      onPointerDown: _press,
      onPointerMove: _drag,
      onPointerUp: _lift,
      onPointerCancel: _lift,
      child: layer,
    );
  }
}
