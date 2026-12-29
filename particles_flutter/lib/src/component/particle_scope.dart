import 'package:flutter/widgets.dart';
import 'package:particles_flutter/src/component/particle/particle.dart';

/// Where the pointer is while it acts on the particles of an engine.
///
/// The engine owns one and hands it down through [ParticleScope];
/// [ParticleInteraction] writes to it from its pointer handlers and the
/// engine reads it every frame, which is how a finger or a cursor becomes a
/// force (and, with `ParticleInteraction.connectPointer`, the end of a set
/// of lines) on the engine's own clock.
class ParticlePointer {
  /// Creates a pointer that is not on the canvas. [onChanged] is called
  /// after every change.
  ParticlePointer({this.onChanged});

  /// Called after the pointer has moved, been pressed or been released.
  final VoidCallback? onChanged;

  /// Where the pointer is, in the engine's coordinate space, or `null`
  /// while no finger is down on the canvas and no followed cursor is over
  /// it.
  Offset? get position => _position;
  Offset? _position;

  /// Whether the pointer is pressed (a finger, or a held mouse button)
  /// rather than a hovering cursor. Decides which radius applies.
  bool get pressed => _pressed;
  bool _pressed = false;

  /// Puts the pointer at [position].
  void moveTo(Offset position, {required bool pressed}) {
    if (_position == position && _pressed == pressed) return;
    _position = position;
    _pressed = pressed;
    onChanged?.call();
  }

  /// Takes the pointer off the canvas: the finger was lifted, the cursor
  /// left.
  void release() {
    if (_position == null) return;
    _position = null;
    _pressed = false;
    onChanged?.call();
  }
}

/// Internal inherited widget the engine uses to hand its live particle list
/// to [ParticleInteraction] without the interaction widget holding mutable
/// back-references to engine state.
class ParticleScope extends InheritedWidget {
  /// Exposes [particles] to [child].
  const ParticleScope({
    super.key,
    required this.particles,
    this.onParticlesMoved,
    this.pointer,
    required super.child,
  });

  /// The engine's live particle list. The list instance is stable for the
  /// lifetime of the engine state; its contents are mutated in place.
  ///
  /// In a scene with an emitter this is the part of the list that has been
  /// released so far.
  final List<Particle> particles;

  /// Called by the interaction layer after it has moved particles, so the
  /// engine can repaint even when its own clock is paused.
  final VoidCallback? onParticlesMoved;

  /// Where the interaction layer reports the pointer to the engine.
  final ParticlePointer? pointer;

  /// Reads the nearest scope without registering a build dependency, so it is
  /// safe to call from gesture/hover handlers. Returns an empty list when the
  /// caller is not inside a [Particles] engine.
  static List<Particle> of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<ParticleScope>();
    return scope?.particles ?? const [];
  }

  /// The pointer of the nearest engine, or `null` when the caller is not
  /// inside a [Particles] engine. Registers no build dependency.
  static ParticlePointer? pointerOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ParticleScope>()?.pointer;

  /// Tells the nearest engine that particles were moved from outside its
  /// simulation step.
  static void notifyMoved(BuildContext context) {
    context
        .getInheritedWidgetOfExactType<ParticleScope>()
        ?.onParticlesMoved
        ?.call();
  }

  @override
  bool updateShouldNotify(ParticleScope oldWidget) =>
      !identical(oldWidget.particles, particles);
}
