import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:particles_flutter/src/component/particle/particle.dart';
import 'package:particles_flutter/src/painters/image_atlas.dart';
import 'package:particles_flutter/src/utils/burst_pattern.dart';
import 'package:particles_flutter/src/utils/particle_lifetime.dart';
import 'package:particles_flutter/src/utils/particle_physics.dart';

/// Fires bursts on a [BurstEmitter] from your own code: taps, button
/// presses, game events, a successful payment.
///
/// ```dart
/// final confetti = BurstEmitterController();
///
/// // ... pass `controller: confetti` to one or more BurstEmitters ...
///
/// confetti.trigger();                    // fire at the emitter's position
/// confetti.trigger(at: tapPosition);     // or at a specific point
/// confetti.clear();                      // remove what is on screen, now
/// ```
///
/// One controller can drive any number of emitters — every emitter attached
/// to it fires on each [trigger]. Triggers sent before the emitters are on
/// screen are queued and fire as soon as they appear.
class BurstEmitterController {
  /// Creates a controller. Pass it as the `controller` of one or more
  /// [BurstEmitter]s (or of a `ParticleEffect.confetti`).
  BurstEmitterController();

  final List<BurstEmitter> _emitters = [];

  /// Triggers received while no emitter was attached. They are handed to
  /// emitters as they attach, then dropped on the first frame.
  final List<Offset?> _queued = [];
  bool _stopped = false;

  /// Fires one burst on every attached emitter. Safe to call rapidly — each
  /// call adds one burst.
  ///
  /// [at] overrides the emitters' own position for this burst, in the
  /// coordinate space of the [Particles] widget — pass a tap's
  /// `localPosition` to burst under the finger.
  void trigger({Offset? at}) {
    if (_stopped) return;
    if (_emitters.isEmpty) {
      _queued.add(at);
      return;
    }
    for (final emitter in _emitters) {
      emitter._pendingTriggers.add(at);
    }
  }

  /// Ignores every [trigger] from now on and drops bursts that have not
  /// fired yet. Call [reset] to accept triggers again.
  void stop() {
    _stopped = true;
    _queued.clear();
    for (final emitter in _emitters) {
      emitter._pendingTriggers.clear();
    }
  }

  /// Re-enables the controller after [stop] and drops any pending bursts.
  void reset() {
    _stopped = false;
    _queued.clear();
    for (final emitter in _emitters) {
      emitter._pendingTriggers.clear();
    }
  }

  /// Removes every particle the attached emitters have on screen, at once,
  /// and drops bursts that have not fired yet — for when the celebration
  /// has to end *now* (the user navigated away, a dialog closed).
  ///
  /// The controller keeps working: the next [trigger] fires as usual. An
  /// emptied canvas counts as a finished one, so `onComplete` /
  /// `Particles.onBurstsComplete` is called.
  void clear() {
    _queued.clear();
    for (final emitter in _emitters) {
      emitter.clear();
    }
  }

  /// Whether [stop] has been called (and [reset] has not).
  bool get isStopped => _stopped;

  /// Whether a burst is waiting to fire on the next frame.
  bool get hasPendingTrigger =>
      _queued.isNotEmpty ||
      _emitters.any((emitter) => emitter._pendingTriggers.isNotEmpty);

  /// Removes one burst that was queued before any emitter was attached.
  /// Returns true if there was one.
  ///
  /// Only useful when driving a controller without a [BurstEmitter];
  /// attached emitters consume their triggers themselves.
  bool consumeTrigger() {
    if (_queued.isEmpty) return false;
    _queued.removeAt(0);
    return true;
  }

  void _attach(BurstEmitter emitter) {
    if (_emitters.contains(emitter)) return;
    _emitters.add(emitter);
    emitter._pendingTriggers.addAll(_queued);
  }

  void _detach(BurstEmitter emitter) {
    _emitters.remove(emitter);
  }
}

Offset _centerOf(Size size) => size.center(Offset.zero);

/// Fires a fixed number of particles at once — explosions, confetti,
/// fireworks, tap sparkles, celebration pops.
///
/// Add emitters to `Particles.burstEmitters`. Burst particles are additive:
/// they are simulated and drawn alongside the main particle list without
/// touching it.
///
/// ```dart
/// final pop = BurstEmitterController();
///
/// GestureDetector(
///   // The particle canvas lets pointer events through, so the detector
///   // has to claim the area itself.
///   behavior: HitTestBehavior.opaque,
///   onTapDown: (details) => pop.trigger(at: details.localPosition),
///   child: Particles(
///     particles: const [],
///     burstEmitters: [
///       BurstEmitter(
///         controller: pop,
///         particleCount: 40,
///         pattern: const RadialBurst(minSpeed: 80, maxSpeed: 260),
///         physics: const ParticlePhysics(gravityScale: 300, drag: 1),
///         particleFactory: (index, total) => CircularParticle(
///           radius: 3,
///           color: Colors.amber,
///           velocity: Offset.zero, // set by the pattern
///           lifetime: 1.2,         // burst particles need a lifetime
///           endOpacity: 0,
///         ),
///       ),
///     ],
///   ),
/// )
/// ```
///
/// ## When does it fire?
///
/// * **Without a [controller]** it fires by itself: once after
///   [initialDelay], then [repeatCount] times in total, [repeatInterval]
///   apart. `repeatCount: 0` repeats forever.
/// * **With a [controller]** it fires only when
///   [BurstEmitterController.trigger] is called.
///
/// Give burst particles a `lifetime` so their slots can be reused; the pool
/// never grows beyond [maxPoolSize].
///
/// See also [Emitter.burst], a factory with the same arguments.
class BurstEmitter {
  /// Creates a burst emitter. See the class documentation for an example.
  BurstEmitter({
    Offset Function(Size size)? position,
    this.area,
    required this.particleCount,
    required this.particleFactory,
    this.pattern = const RadialBurst(),
    this.initialDelay = Duration.zero,
    this.repeatCount = 1,
    this.repeatInterval = Duration.zero,
    this.positionRadius = 0.0,
    this.physics,
    this.enableTrails = false,
    this.controller,
    this.maxPoolSize = 500,
    this.onParticleExpired,
  })  : position = position ?? _centerOf,
        assert(maxPoolSize >= particleCount,
            'maxPoolSize must be >= particleCount');

  /// Burst origin as a function of the canvas size, e.g.
  /// `(size) => Offset(size.width / 2, size.height)` for bottom-center.
  /// Evaluated on every burst. Defaults to the center of the canvas.
  ///
  /// A burst fired with `controller.trigger(at: point)` uses `point`
  /// instead.
  final Offset Function(Size size) position;

  /// Spawns every particle of a burst at its own random point inside a
  /// rectangle computed from the canvas size, instead of at [position] — a
  /// line of sparks along an edge, a shower from a band above the canvas.
  /// `null` (the default) uses [position] and [positionRadius].
  ///
  /// ```dart
  /// // Along the whole top edge.
  /// area: (size) => Rect.fromLTWH(0, -10, size.width, 10),
  /// ```
  ///
  /// A burst fired with `trigger(at: point)` still starts at `point`.
  final Rect Function(Size size)? area;

  /// Number of particles emitted per burst. Zero (or less) fires nothing.
  final int particleCount;

  /// Builds the particle for a pool slot. Called once per slot (slots are
  /// reused by later bursts), with the particle's index in the burst and the
  /// burst size.
  ///
  /// The emitter sets position and velocity, so pass `Offset.zero` as the
  /// particle's velocity. Give the particle a `lifetime`.
  final Particle Function(int index, int total) particleFactory;

  /// Velocity spread of the burst. Defaults to a [RadialBurst].
  final BurstPattern pattern;

  /// Delay before the first automatic burst.
  final Duration initialDelay;

  /// How many automatic bursts to fire in total. `0` repeats forever.
  /// Ignored when a [controller] is set.
  final int repeatCount;

  /// Time between automatic bursts.
  final Duration repeatInterval;

  /// Scatter radius around [position] for each particle's spawn point.
  final double positionRadius;

  /// Forces applied to this emitter's particles. `null` = they fly in
  /// straight lines.
  ///
  /// `ParticlePhysics.steering` pulls toward the `velocity` the particle
  /// was built with — normally zero for burst particles — so here it acts
  /// like drag.
  final ParticlePhysics? physics;

  /// Whether particles created with `trailEnabled: true` actually record
  /// and draw trails. Off by default — trails on hundreds of particles are
  /// expensive.
  final bool enableTrails;

  /// Optional controller for firing bursts manually. When set, the emitter
  /// never fires on its own.
  final BurstEmitterController? controller;

  /// Hard ceiling on live + dead particles retained by this emitter.
  ///
  /// Overlapping bursts (e.g. rapid taps) accumulate particles so older ones
  /// keep animating. When the pool would exceed this, the oldest particles are
  /// reclaimed for the new burst. Must be >= [particleCount]. Defaults to 500.
  final int maxPoolSize;

  /// Called when one of this emitter's particles reaches the end of its
  /// lifetime, with the particle as it was in its last moment (position,
  /// velocity, color).
  ///
  /// This is how one burst sets off another — a rocket that climbs and
  /// then explodes where it burnt out:
  ///
  /// ```dart
  /// final shell = BurstEmitterController();
  ///
  /// BurstEmitter(
  ///   particleCount: 1,
  ///   pattern: const ConeBurst(spread: 0.2, minSpeed: 500, maxSpeed: 650),
  ///   particleFactory: (_, __) => rocket(),
  ///   onParticleExpired: (rocket) => shell.trigger(at: rocket.position),
  /// )
  /// ```
  final void Function(Particle particle)? onParticleExpired;

  // --- Internal engine state ---

  Random _rng = Random();
  List<Particle>? _pool;

  /// Particles inherited from the emitter this one replaced on a rebuild.
  /// They finish their lives but are never reused: this emitter may build
  /// different ones.
  List<Particle>? _guests;
  final List<Offset?> _pendingTriggers = [];
  int _attachCount = 0;
  int _completedRepeats = 0;
  double _time = 0;

  /// Seconds until the next automatic burst, or null when none is scheduled.
  double? _nextFireIn;

  /// Particles still alive, as of the last update (an upper bound right
  /// after a burst fires).
  int _alive = 0;

  /// Whether the emitter has nothing left to do: none of its particles is
  /// alive, no burst is waiting to fire and no automatic burst is scheduled.
  ///
  /// Once it is running, an emitter that repeats forever (`repeatCount: 0`)
  /// is never idle, and neither is one whose particles have no `lifetime`.
  /// An emitter that has not been attached to a [Particles] widget yet has
  /// no schedule and reports idle.
  bool get isIdle =>
      _alive == 0 && _pendingTriggers.isEmpty && _nextFireIn == null;

  bool get _isInfinite => repeatCount == 0;
  bool get _autoRepeatDone => !_isInfinite && _completedRepeats >= repeatCount;

  /// Makes the emitter draw its randomness from [random] — a seeded
  /// generator makes bursts reproducible, for tests and goldens. [Particles]
  /// calls this with its own `random`.
  void useRandom(Random random) => _rng = random;

  /// Queues one burst on this emitter, fired on the next frame — the same
  /// as a [BurstEmitterController.trigger], for this emitter only.
  ///
  /// [at] overrides [position] for that burst.
  void trigger({Offset? at}) => _pendingTriggers.add(at);

  /// Forgets every burst that has been asked for and not yet fired, but
  /// the most recent. The engine calls it when a scene that was out of
  /// sight is seen again, so that what piled up meanwhile is one burst.
  @internal
  void keepLastTrigger() {
    final waiting = _pendingTriggers.length;
    if (waiting > 1) _pendingTriggers.removeRange(0, waiting - 1);
  }

  /// Attaches the emitter to an engine. Called by [Particles]; you only need
  /// it when driving an emitter by hand.
  ///
  /// Starts the automatic burst schedule (when there is no [controller]).
  void initialize(Size size) {
    _attachCount++;
    if (_attachCount > 1) return;
    _completedRepeats = 0;
    _time = 0;
    final ctrl = controller;
    if (ctrl != null) {
      ctrl._attach(this);
      _nextFireIn = null;
    } else {
      _nextFireIn =
          initialDelay.inMicroseconds / Duration.microsecondsPerSecond;
    }
  }

  /// Detaches the emitter from an engine. When the last engine detaches,
  /// the automatic schedule stops and the particle pool is released.
  void dispose() {
    if (_attachCount > 0) _attachCount--;
    if (_attachCount > 0) return;
    // The copies of its images and emoji, packed for batching.
    ImageAtlas.release(this);
    final ctrl = controller;
    if (ctrl != null) {
      ctrl._detach(this);
      // A burst that was asked for but has not fired yet is not lost when
      // this emitter is swapped for another one before the next frame: the
      // controller keeps it for whichever emitter attaches next.
      if (ctrl._emitters.isEmpty && !ctrl._stopped) {
        ctrl._queued.addAll(_pendingTriggers);
      }
    }
    _pendingTriggers.clear();
    _nextFireIn = null;
    _pool = null;
    _guests = null;
    _alive = 0;
  }

  /// Attaches this emitter in place of [previous] — the emitter that sat at
  /// the same position of `Particles.burstEmitters` before a rebuild — and
  /// carries on where it was: particles in flight finish their lives, a
  /// burst that was requested still fires, and an automatic schedule keeps
  /// its beat instead of starting over.
  ///
  /// This is what makes it safe to construct emitters inline in `build`.
  @internal
  void replace(BurstEmitter previous, Size size) {
    initialize(size);
    // An emitter shared by several engines keeps its own state.
    if (_attachCount > 1 || previous._attachCount != 1) {
      previous.dispose();
      return;
    }
    List<Particle>? flying;
    void keep(List<Particle>? particles) {
      if (particles == null) return;
      for (final p in particles) {
        if (!p.isExpired) (flying ??= []).add(p);
      }
    }

    keep(previous._guests);
    keep(previous._pool);
    _guests = flying;
    _alive = flying?.length ?? 0;
    _time = previous._time;
    _pendingTriggers.addAll(previous._pendingTriggers);
    previous._pendingTriggers.clear();
    if (controller == null && previous.controller == null) {
      _completedRepeats = previous._completedRepeats;
      _nextFireIn = previous._nextFireIn;
      if (_nextFireIn == null && !_autoRepeatDone) {
        // The old schedule had finished but this one asks for more.
        _nextFireIn =
            repeatInterval.inMicroseconds / Duration.microsecondsPerSecond;
      }
    }
    // The pictures packed for the old emitter's images and emoji serve the
    // new one: an emitter that is rebuilt every frame would otherwise
    // never get to draw them as a batch.
    ImageAtlas.transfer(previous, this);
    previous.dispose();
  }

  /// Removes every particle of this emitter at once and drops bursts that
  /// have not fired yet. An automatic schedule keeps running.
  void clear() {
    _pendingTriggers.clear();
    _pool = null;
    _guests = null;
    _alive = 0;
    // A paused engine would otherwise keep showing what was just removed.
    for (final repaint in List.of(_repaintListeners)) {
      repaint();
    }
  }

  final List<VoidCallback> _repaintListeners = [];

  /// Registers an engine to be told when the emitter's particles change
  /// outside a frame (see [clear]).
  @internal
  void addRepaintListener(VoidCallback listener) =>
      _repaintListeners.add(listener);

  /// Undoes [addRepaintListener].
  @internal
  void removeRepaintListener(VoidCallback listener) =>
      _repaintListeners.remove(listener);

  /// Fires any bursts requested through the [controller] or [trigger].
  void tickController(Size size) {
    final ctrl = controller;
    if (ctrl != null) {
      // An emitter that is driven by hand (or was added to a live list) has
      // not been through [initialize]; make sure it hears its controller.
      if (_attachCount == 0) ctrl._attach(this);
      // Everything queued before the emitters attached has been handed out
      // by now; don't replay it to emitters that attach later.
      ctrl._queued.clear();
    }
    if (_pendingTriggers.isEmpty) return;
    final triggers = List<Offset?>.of(_pendingTriggers);
    _pendingTriggers.clear();
    for (final at in triggers) {
      _fireBurst(size, at);
    }
  }

  /// Fires one burst right now, from [at] or from [position].
  ///
  /// Most code should go through a [BurstEmitterController] instead; this is
  /// for driving an emitter directly.
  void fire(Size size, {Offset? at}) => _fireBurst(size, at);

  void _fireBurst(Size size, [Offset? at]) {
    if (particleCount <= 0) return;
    final origin = at ?? position(size);
    _spawnArea = at == null ? area?.call(size) : null;
    final pool = _pool ??= [];

    // Emit [particleCount] particles while keeping older bursts alive:
    //   1. Reuse dead (expired) slots first.
    //   2. Allocate new slots up to [maxPoolSize].
    //   3. If still short (pool at cap, all alive), reclaim the oldest
    //      particles so memory never exceeds the ceiling.
    var emitted = 0;

    // 1. Reuse dead slots.
    for (int i = 0; i < pool.length && emitted < particleCount; i++) {
      if (pool[i].isExpired) {
        _resetParticle(pool[i], emitted, origin);
        emitted++;
      }
    }

    // 2. Allocate new slots while under the cap.
    while (emitted < particleCount && pool.length < maxPoolSize) {
      final p = particleFactory(emitted, particleCount);
      if (p.rotation != 0) _spawnRotation[p] = p.rotation;
      _resetParticle(p, emitted, origin);
      pool.add(p);
      emitted++;
    }

    // 3. Reclaim oldest live particles to fill the remainder.
    if (emitted < particleCount) {
      final remaining = particleCount - emitted;
      final byAge = List<Particle>.of(pool)
        ..sort((a, b) => b.age.compareTo(a.age));
      for (int i = 0; i < remaining && i < byAge.length; i++) {
        _resetParticle(byAge[i], emitted, origin);
        emitted++;
      }
    }
    // Exact again after the next update; until then, "something is alive".
    _alive += emitted;
  }

  /// The rectangle the burst being fired spawns in, when [area] is set.
  Rect? _spawnArea;

  /// The rotation the factory gave a particle, for those it tilted: what a
  /// reused particle starts from again.
  final Expando<double> _spawnRotation = Expando<double>();

  void _resetParticle(Particle p, int index, Offset origin) {
    final spawnArea = _spawnArea;
    if (spawnArea != null) {
      p.updatePosition = Offset(
        spawnArea.left + _rng.nextDouble() * spawnArea.width,
        spawnArea.top + _rng.nextDouble() * spawnArea.height,
      );
    } else {
      final scatter = positionRadius > 0
          ? Offset(
              (_rng.nextDouble() * 2 - 1) * positionRadius,
              (_rng.nextDouble() * 2 - 1) * positionRadius,
            )
          : Offset.zero;
      p.updatePosition = origin + scatter;
    }
    p.updateVelocity = pattern.resolveVelocity(index, particleCount, _rng);
    p.updateAge = 0.0;
    p.updateRotation = _spawnRotation[p] ?? 0.0;
    // Reset lifetime-driven visual state so reused (expired) slots look fresh.
    p.resetLifetimeState();
  }

  /// The burst particle pool, including expired particles waiting to be
  /// reused. Empty before the first burst.
  List<Particle> get particles {
    final guests = _guests;
    if (guests == null) return _pool ?? const [];
    return [...guests, ...?_pool];
  }

  Duration? _lastUpdateStamp;

  /// Advances the emitter by [deltaTime] seconds: fires due bursts and moves
  /// its particles. Called every frame by the engine.
  ///
  /// [width] and [height] are unused legacy parameters; [size] is the canvas
  /// size.
  void updateParticles(
    double deltaTime,
    double width,
    double height,
    Size size,
  ) {
    if (_attachCount > 1) {
      // Listed in several live engines (for instance both children of an
      // AnimatedSwitcher): advance once per frame, not once per engine.
      final stamp = SchedulerBinding.instance.currentSystemFrameTimeStamp;
      if (stamp == _lastUpdateStamp) return;
      _lastUpdateStamp = stamp;
    }
    _time += deltaTime;

    // Automatic bursts run on the engine clock, so they pause and resume
    // with the animation.
    var next = _nextFireIn;
    if (next != null) {
      next -= deltaTime;
      final interval =
          repeatInterval.inMicroseconds / Duration.microsecondsPerSecond;
      while (next != null && next <= 0) {
        _fireBurst(size);
        _completedRepeats++;
        if (_autoRepeatDone) {
          next = null;
        } else if (interval <= 0) {
          // No interval: at most one burst per frame.
          next = 0;
          break;
        } else {
          next += interval;
        }
      }
      _nextFireIn = next;
    }

    tickController(size);

    // Trail points are recorded on a clock, not once per frame, so a trail
    // is as long on a 120 Hz display as on a 60 Hz one.
    _trailClock += deltaTime;
    _recordTrails = _trailClock >= 1 / 64;
    if (_recordTrails) _trailClock %= 1 / 64;

    var alive = 0;
    final guests = _guests;
    if (guests != null) {
      alive += _advance(guests, deltaTime);
      // Inherited particles are not reused; let go of them once they are
      // all gone.
      if (alive == 0) _guests = null;
    }
    final pool = _pool;
    if (pool != null) alive += _advance(pool, deltaTime);
    _alive = alive;
  }

  double _trailClock = 0;
  bool _recordTrails = false;

  /// Moves and ages [particles]; returns how many are still alive.
  int _advance(List<Particle> particles, double deltaTime) {
    final forces = physics;
    final expired = onParticleExpired;
    final recordTrails = enableTrails && _recordTrails;
    var alive = 0;
    for (int i = 0; i < particles.length; i++) {
      final p = particles[i];
      if (p.isExpired) continue;

      p.updateAge = p.age + deltaTime;
      if (p.lifetime != null) {
        if (p.isExpired) {
          expired?.call(p);
          continue;
        }
        ParticleLifetime.update(p);
      }
      alive++;

      final position = p.position;
      if (recordTrails && p.trailEnabled) p.pushTrailPosition(position);

      final velocity = p.currentVelocity;
      p.updatePosition = Offset(
        position.dx + deltaTime * velocity.dx,
        position.dy + deltaTime * velocity.dy,
      );

      if (forces != null) {
        var pushed = forces.integrate(
          velocity,
          p.position,
          deltaTime,
          time: _time,
          cruiseVelocity: p.velocity,
        );
        final target = p.target;
        if (target != null && forces.spring > 0) {
          pushed = forces.applySpring(pushed, p.position, target, deltaTime);
        }
        p.updateVelocity = pushed;
      }

      if (p.alignToVelocity) {
        final v = p.currentVelocity;
        if (v.dx != 0 || v.dy != 0) p.rotation = atan2(v.dy, v.dx) + pi / 2;
      } else if (p.rotationSpeed != 0) {
        p.updateRotation = p.rotation + deltaTime * p.rotationSpeed;
      }
    }
    return alive;
  }
}

/// Applies lifetime animations to [p].
@Deprecated('Internal helper that was exported by accident; it will be '
    'removed in the next major version.')
// ignore: non_constant_identifier_names
void from_lifetime(Particle p) => ParticleLifetime.update(p);
