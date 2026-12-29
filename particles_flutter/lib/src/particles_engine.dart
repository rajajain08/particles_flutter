import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:particles_flutter/src/component/particle/particle.dart';
import 'package:particles_flutter/src/component/particle_line.dart';
import 'package:particles_flutter/src/component/particle_scope.dart';
import 'package:particles_flutter/src/core/runner.dart';
import 'package:particles_flutter/src/painters/particle_painter.dart';
import 'package:particles_flutter/src/utils/bound_type.dart';
import 'package:particles_flutter/src/utils/burst_emitter.dart';
import 'package:particles_flutter/src/utils/emitter.dart';
import 'package:particles_flutter/src/utils/interactivity.dart';
import 'package:particles_flutter/src/utils/particle_lifetime.dart';
import 'package:particles_flutter/src/utils/particle_physics.dart';

/// A canvas that animates a list of [Particle]s every frame.
///
/// This is the core widget of the package. Give it particles and it moves,
/// ages, fades and paints them; everything else is optional.
///
/// ```dart
/// import 'dart:math';
/// import 'package:flutter/material.dart';
/// import 'package:particles_flutter/particles_flutter.dart';
///
/// class Starfield extends StatelessWidget {
///   const Starfield({super.key});
///
///   @override
///   Widget build(BuildContext context) {
///     final rng = Random();
///     return ColoredBox(
///       color: Colors.black,
///       child: Particles(
///         // No width/height: fills the space its parent gives it.
///         boundType: BoundType.wrapAround,
///         particles: List.generate(
///           120,
///           (_) => CircularParticle(
///             radius: rng.nextDouble() * 2 + 0.5,
///             color: Colors.white70,
///             velocity: Offset(
///               (rng.nextDouble() - 0.5) * 40, // px per second
///               (rng.nextDouble() - 0.5) * 40,
///             ),
///           ),
///         ),
///       ),
///     );
///   }
/// }
/// ```
///
/// For complete effects in one line (snow, confetti, fireworks, …) see
/// `ParticleEffect`.
///
/// ## Things to know
///
/// * **Size.** With [width] and [height] omitted the widget fills its
///   parent. Give it bounded constraints (`Positioned.fill`, `SizedBox`,
///   `Expanded`, …).
/// * **The particle list is read once.** [particles] is captured when the
///   widget is first laid out, so it is safe to build the list inline in
///   `build` — a parent rebuild never restarts the scene. To swap in a
///   different set of particles, give the widget a new [Key]. Replacing
///   *elements* of the same list in place is picked up on the next frame.
///   Everything else (physics, bounds, emitter position, connection style,
///   …) is read live.
/// * **No intrinsic size.** Without an explicit [width] and [height] the
///   widget measures its parent with a `LayoutBuilder`, so it cannot be a
///   child of `IntrinsicWidth`/`IntrinsicHeight`.
/// * **Pointer events pass through.** The canvas never absorbs taps, so it
///   can sit on top of your UI as an overlay. Only [interaction] listens to
///   the pointer. A `GestureDetector` or `Listener` wrapped around the
///   widget therefore needs `behavior: HitTestBehavior.opaque` to hear taps
///   on it.
/// * **It pauses itself** when its route is covered or `TickerMode` disables
///   animations, and on demand with [paused].
class Particles extends StatefulWidget {
  /// Creates a particle canvas.
  const Particles({
    super.key,
    required this.particles,
    this.height,
    this.width,
    this.connectDots = false,
    this.connectionStyle = const ConnectionStyle(),
    this.particleEmitter,
    this.particlePhysics,
    this.boundType = BoundType.None,
    this.interaction,
    this.burstEmitters = const [],
    this.onParticleExpired,
    this.onBurstsComplete,
    this.onTick,
    this.simulateWhenHidden = false,
    this.paused = false,
    this.timeScale = 1.0,
    this.clipBehavior = Clip.none,
    this.random,
    this.batched = true,
    this.blendMode = BlendMode.srcOver,
  }) : assert(timeScale >= 0, 'timeScale cannot be negative');

  /// Height of the canvas in logical pixels. `null` (the default) or
  /// `double.infinity` fills the height offered by the parent.
  final double? height;

  /// Width of the canvas in logical pixels. `null` (the default) or
  /// `double.infinity` fills the width offered by the parent.
  final double? width;

  /// The particles to animate.
  ///
  /// Size, velocity, color, lifetime and so on are defined per particle, so
  /// randomize them while building the list. Particles without a
  /// `startPosition` are scattered randomly over the canvas (or released by
  /// [particleEmitter] when one is set).
  ///
  /// The list is captured once — see the class documentation. Pass
  /// `const []` when the scene only uses [burstEmitters].
  final List<Particle> particles;

  /// What happens when a particle reaches the edge of the canvas:
  ///
  /// * [BoundType.none] — it leaves (and is recycled by a recycling
  ///   [particleEmitter]). The default.
  /// * [BoundType.wrapAround] — it re-enters from the opposite edge.
  /// * [BoundType.bounce] — it bounces back.
  final BoundType boundType;

  /// Lets taps and (on desktop/web) the mouse cursor push particles away.
  ///
  /// See [ParticleInteraction].
  final ParticleInteraction? interaction;

  /// Draws a line between every pair of particles closer than
  /// [ConnectionStyle.maxDistance] — the "particle network" look.
  ///
  /// The cost grows with how many particles are close to each other; a few
  /// hundred particles is comfortable.
  final bool connectDots;

  /// Styling for [connectDots] lines: connect distance, color, stroke width
  /// and distance fade.
  final ConnectionStyle connectionStyle;

  /// Releases [particles] from a point or region over time instead of
  /// scattering them. See [Emitter].
  ///
  /// Whether the scene has an emitter is decided when the widget is first
  /// laid out; the emitter's settings (position, `recycles`, …) are read
  /// live, so a rebuild can move it.
  final Emitter? particleEmitter;

  /// Forces applied to [particles] every frame: gravity, wind, drag,
  /// turbulence, attractors. See [ParticlePhysics].
  final ParticlePhysics? particlePhysics;

  /// Burst emitters simulated and drawn alongside the main particle list —
  /// explosions, confetti, fireworks. See [BurstEmitter].
  final List<BurstEmitter> burstEmitters;

  /// Called when a particle's lifetime expires, before it is respawned or
  /// recycled. Lets the caller swap out particle state (e.g. replace the
  /// list slot with a particle showing a new image).
  final void Function(Particle particle)? onParticleExpired;

  /// Called when the [burstEmitters] have finished: their last particle has
  /// expired and no further burst is queued or scheduled.
  ///
  /// Fires once every time the canvas goes from busy to empty — after each
  /// confetti volley, for example — so it is the place to remove a
  /// celebration overlay or move on to the next screen. Never called while
  /// an emitter repeats forever (`repeatCount: 0`).
  final VoidCallback? onBurstsComplete;

  /// Called once per frame, after the particles have moved and before they
  /// are painted, with the particles on the canvas and the (scaled) time
  /// that just passed, in seconds.
  ///
  /// This is the place for behaviour the built-in forces do not cover:
  /// read and write `position`, `currentVelocity`, `target`, `rotation` of
  /// any particle.
  ///
  /// ```dart
  /// Particles(
  ///   particles: dots,
  ///   // Everything drifts toward the centre of the canvas.
  ///   onTick: (particles, dt) {
  ///     for (final p in particles) {
  ///       p.currentVelocity += (center - p.position) * 0.5 * dt;
  ///     }
  ///   },
  /// )
  /// ```
  final void Function(List<Particle> particles, double deltaTime)? onTick;

  /// Whether the simulation keeps running while the widget is not being
  /// painted — scrolled out of view in a list, behind an `Offstage`, at
  /// zero opacity. By default it stops (and costs nothing) until it is
  /// painted again, then carries on where it was.
  final bool simulateWhenHidden;

  /// Freezes the simulation. While paused the widget schedules no frames at
  /// all, so it costs nothing. ([interaction] still responds: a tap can
  /// push frozen particles.)
  ///
  /// To respect the platform's reduced-motion setting:
  ///
  /// ```dart
  /// Particles(
  ///   paused: MediaQuery.disableAnimationsOf(context),
  ///   particles: particles,
  /// )
  /// ```
  final bool paused;

  /// Speed multiplier for the whole simulation. `0.5` is slow motion, `2`
  /// is double speed. Defaults to `1`.
  final double timeScale;

  /// Whether to clip particles to the canvas bounds. Defaults to
  /// [Clip.none]: particles (and their glow) may draw outside the widget.
  final Clip clipBehavior;

  /// Source of randomness for spawn positions and bursts. Pass a seeded
  /// `Random(42)` to make a scene reproducible (tests, goldens). Captured
  /// once at init.
  final Random? random;

  /// Whether large groups of simple particles — 32 or more plain circles
  /// (with or without a glow), rectangles and confetti pieces in a row —
  /// are drawn in a single batch from a pre-rendered sprite sheet. This is
  /// what lets a scene hold tens of thousands of particles; it is on by
  /// default.
  ///
  /// Batched particles are tinted sprites rather than freshly drawn shapes.
  /// They look the same; set this to `false` if you need pixel-identical
  /// output to drawing each particle individually.
  ///
  /// [batchingEnabled] switches it off for the whole app at once.
  final bool batched;

  /// Master switch for [batched] drawing in every [Particles] widget and
  /// every `ParticleEffect` of the app. `true` by default.
  ///
  /// Set it to `false` (before `runApp`, say) to draw every particle
  /// individually everywhere — for instance to rule batching out while
  /// chasing a rendering problem on one device.
  static bool get batchingEnabled => ParticlePainter.batchingEnabled;
  static set batchingEnabled(bool value) =>
      ParticlePainter.batchingEnabled = value;

  /// How the particles (and their trails and connecting lines) are blended
  /// with each other. The default paints each over what is there.
  ///
  /// [BlendMode.plus] is *additive* blending: where particles overlap their
  /// light adds up, toward white. It is what makes fire, sparks, magic and
  /// neon look hot on a dark background.
  ///
  /// ```dart
  /// Particles(
  ///   blendMode: BlendMode.plus,
  ///   particles: sparks,
  /// )
  /// ```
  ///
  /// The built-in shapes follow this setting, and so does a custom shape
  /// that draws with `fillPaint`. A custom shape that creates its own
  /// `Paint` blends however that paint says.
  final BlendMode blendMode;

  @override
  State<Particles> createState() => _ParticlesState();
}

/// Notifier the engine pings once per tick to drive the painter, so no
/// per-frame setState/rebuild is needed.
class _FramePulse extends ChangeNotifier {
  void ping() => notifyListeners();
}

class _ParticlesState extends State<Particles> with TickerProviderStateMixin {
  /// A single frame never advances the simulation by more than this, so a
  /// dropped frame — or coming back from a covered route or a background
  /// tab — cannot fling particles across the screen.
  static const double _maxDeltaTime = 0.1;

  /// Below this many particles a brute-force pair search beats building a
  /// grid for [Particles.connectDots].
  static const int _gridThreshold = 64;

  /// Render list for the emitter path — filled cluster by cluster.
  final List<Particle> _emitted = [];

  /// The list handed to [Particles.particles] at init. With an emitter the
  /// particles are released from here into [_emitted].
  List<Particle> _source = const [];

  /// Live render list, captured ONCE at initialization (old-engine contract):
  /// without an emitter it is the `widget.particles` instance from init time
  /// (by reference — in-place slot swaps, pool-cycling pattern, are picked up
  /// next frame); with an emitter it is the internal [_emitted] list.
  ///
  /// Rebuilding [Particles] with a fresh list/emitter instance is deliberately
  /// ignored so parents may construct them inline in build; pass a new [Key]
  /// to re-initialize with a different particle set.
  List<Particle> _particles = const [];

  /// Whether the scene was initialized with an emitter (decides which list
  /// is rendered). The emitter itself is read live from the widget.
  bool _hasEmitter = false;
  Emitter? _initialEmitter;

  /// The emitter to use right now: the widget's current one, falling back
  /// to the one captured at init if a rebuild dropped it.
  Emitter? get _emitter =>
      _hasEmitter ? (widget.particleEmitter ?? _initialEmitter) : null;

  /// Explicit dimensions, with "infinite" meaning "fill the parent".
  double? get _explicitWidth {
    final width = widget.width;
    return width != null && width.isFinite ? width : null;
  }

  double? get _explicitHeight {
    final height = widget.height;
    return height != null && height.isFinite ? height : null;
  }

  late final Random _rng = widget.random ?? Random();

  final Runner _runner = Runner();
  final _FramePulse _pulse = _FramePulse();

  final List<ParticleLine> _linePool = [];
  int _activeLineCount = 0;

  // Reused buffers for the connectDots spatial grid.
  Int32List _cellOf = Int32List(0);
  Int32List _sorted = Int32List(0);
  Int32List _cellStart = Int32List(0);

  Size _size = Size.zero;
  bool _initialized = false;

  /// Engine clock in (scaled) seconds since init.
  double _time = 0;

  // Emission state for [_emitter].
  int _emitCursor = 0;
  double _emitCountdown = 0;

  /// Whether the engine releases the emitter's particles itself (false
  /// when an [Emitter] subclass does it in its own `emit`).
  bool _engineEmits = false;

  /// Whether a burst emitter had work to do on the previous tick; used to
  /// report the busy → idle edge through [Particles.onBurstsComplete].
  bool _burstsBusy = false;

  /// Ticks since the painter last ran. More than a couple means nobody is
  /// looking: the widget is scrolled away, offstage or fully transparent.
  int _ticksSincePaint = 0;

  /// Trail points are recorded on this clock, not once per frame, so a
  /// trail is as long on a 120 Hz display as on a 60 Hz one.
  double _trailClock = 0;
  static const double _trailInterval = 1 / 64;

  /// How many entries of the particle list the engine has already placed;
  /// particles added to the list later are scattered when they turn up.
  int _placed = 0;

  @override
  void initState() {
    super.initState();
    _runner.run(this, _tick);
    if (widget.paused) _runner.pause();
    final width = _explicitWidth, height = _explicitHeight;
    if (width != null && height != null) _layout(Size(width, height));
    PaintingBinding.instance.systemFonts.addListener(_repaint);
  }

  void _sawPaint() => _ticksSincePaint = 0;

  /// Repaints without advancing the simulation: text particles redo their
  /// layout when a font arrives (on the web, emoji fonts load late), and a
  /// paused scene would otherwise keep showing the placeholder glyphs.
  void _repaint() {
    if (mounted) _pulse.ping();
  }

  @override
  void reassemble() {
    super.reassemble();
    // Hot reload: start the scene again so edited particle code shows up
    // without a hot restart.
    if (_initialized) {
      widget.burstEmitters.forEach(_detach);
      _initialized = false;
    }
  }

  /// Records the canvas size, initializing the scene the first time a
  /// non-empty size is known.
  ///
  /// A size the simulation cannot run in (empty, or not finite) is ignored:
  /// before init the scene simply waits; after it, the last good size stays
  /// in force so a parent animating through zero width cannot squash every
  /// particle against one edge.
  void _layout(Size size) {
    if (size.isEmpty || !size.isFinite) return;
    _size = size;
    if (!_initialized) _initialize();
  }

  void _initialize() {
    _initialized = true;
    final width = _size.width, height = _size.height;
    final emitter = _initialEmitter = widget.particleEmitter;
    _hasEmitter = emitter != null;
    _source = widget.particles;
    _emitted.clear();
    _particles = emitter == null ? _source : _emitted;

    for (int index = 0; index < _source.length; index++) {
      final p = _source[index];
      p.updateVelocity = p.velocity;
      // The same particles may have run in another engine before (a
      // re-keyed widget); their old trail does not belong here.
      p.clearTrail();
      if (emitter != null) continue;
      if (!p.hasExplicitStartPosition) {
        p.updatePosition = Offset(
          _rng.nextDouble() * width,
          _rng.nextDouble() * height,
        );
      }
      // Stagger initial age so particles don't all expire simultaneously
      final lifetime = p.lifetime;
      if (lifetime != null) {
        p.updateAge = _rng.nextDouble() * lifetime;
        ParticleLifetime.update(p);
      }
    }

    _placed = _source.length;
    _emitCursor = 0;
    _emitCountdown = 0;
    _engineEmits = false;
    if (emitter != null) {
      // An Emitter subclass with its own emit() releases the particles
      // itself; otherwise the engine does it on its clock.
      _engineEmits = emitter.beginEmission(_source, _emitted);
      if (_engineEmits) _emit(0);
    }

    for (final burst in widget.burstEmitters) {
      _attach(burst);
    }
  }

  void _attach(BurstEmitter burst, {BurstEmitter? replacing}) {
    final random = widget.random;
    if (random != null) burst.useRandom(random);
    if (replacing != null) {
      replacing.removeRepaintListener(_repaint);
      burst.replace(replacing, _size);
    } else {
      burst.initialize(_size);
    }
    burst.addRepaintListener(_repaint);
  }

  void _detach(BurstEmitter burst) {
    burst.removeRepaintListener(_repaint);
    burst.dispose();
  }

  /// Releases the next clusters of an emitter-driven scene on the engine
  /// clock, so emission pauses and resumes with the animation.
  void _emit(double deltaTime) {
    final emitter = _emitter;
    if (!_engineEmits || emitter == null || _emitCursor >= _source.length) {
      return;
    }
    _emitCountdown -= deltaTime;
    final delay = emitter.delay.inMicroseconds / Duration.microsecondsPerSecond;
    final clusterSize = emitter.clusterSize < 1 ? 1 : emitter.clusterSize;
    while (_emitCountdown <= 0 && _emitCursor < _source.length) {
      for (int cluster = 0;
          cluster < clusterSize && _emitCursor < _source.length;
          cluster++) {
        final p = _source[_emitCursor++];
        p.updatePosition = emitter.spawnPosition(_size, _rng);
        _emitted.add(p);
      }
      // No delay: release everything at once.
      if (delay > 0) _emitCountdown += delay;
    }
  }

  /// Executes every frame.
  void _tick(double rawDeltaTime, double _) {
    if (!mounted || !_initialized) return;
    if (++_ticksSincePaint > 3 && !widget.simulateWhenHidden) {
      // Not painted for a few frames: out of sight. Keep asking for a
      // repaint (that is how we find out we are visible again) and leave
      // the scene as it is.
      _ticksSincePaint = 4;
      _pulse.ping();
      return;
    }
    var deltaTime = rawDeltaTime;
    if (deltaTime > _maxDeltaTime) deltaTime = _maxDeltaTime;
    deltaTime *= widget.timeScale;
    _time += deltaTime;
    _trailClock += deltaTime;
    final bool recordTrails = _trailClock >= _trailInterval;
    if (recordTrails) _trailClock %= _trailInterval;

    final width = _size.width, height = _size.height;
    final boundType = widget.boundType;
    final physics = widget.particlePhysics;
    final emitter = _emitter;
    final recycles = emitter != null && emitter.recycles;
    final onExpired = widget.onParticleExpired;

    _emit(deltaTime);

    final particles = _particles;
    if (emitter == null) {
      // Particles added to the list after the scene started have not been
      // given a place yet.
      if (particles.length > _placed) {
        for (int index = _placed; index < particles.length; index++) {
          final p = particles[index];
          if (!p.hasExplicitStartPosition && p.position == Offset.zero) {
            p.position = Offset(
              _rng.nextDouble() * width,
              _rng.nextDouble() * height,
            );
          }
        }
      }
      _placed = particles.length;
    }
    for (int index = 0; index < particles.length; index++) {
      final p = particles[index];

      // Age + lifetime features
      p.updateAge = p.age + deltaTime;
      final lifetime = p.lifetime;
      if (lifetime != null) {
        if (p.isExpired) {
          onExpired?.call(p);
          if (recycles) {
            emitter.respawn(p, _size, _rng);
          } else {
            // No emitter: respawn at random position so pool never drains
            p.updatePosition = Offset(
              _rng.nextDouble() * width,
              _rng.nextDouble() * height,
            );
            p.updateVelocity = p.velocity;
          }
          // Small random offset so respawned particles don't all expire together again
          p.updateAge = _rng.nextDouble() * (lifetime * 0.15);
          // It is somewhere else now; its old trail does not follow.
          p.clearTrail();
        }
        ParticleLifetime.update(p);
      }

      // Trail: record position before moving
      if (recordTrails && p.trailEnabled) p.pushTrailPosition(p.position);

      // Update particle position
      final velocity = p.currentVelocity;
      final double dx = p.position.dx + deltaTime * velocity.dx;
      final double dy = p.position.dy + deltaTime * velocity.dy;

      if (boundType == BoundType.WrapAround) {
        p.updatePosition = getWrapPosition(dx, dy, width, height);
      } else if (boundType == BoundType.Bounce) {
        p.updatePosition = checkForBounce(dx, dy, width, height, p);
      } else if (outOfBound(dx, dy, width, height)) {
        if (recycles) {
          emitter.respawn(p, _size, _rng);
          p.clearTrail();
        } else {
          p.updatePosition = Offset(dx, dy);
        }
      } else {
        p.updatePosition = Offset(dx, dy);
      }

      if (physics != null) {
        p.updateVelocity = physics.integrate(
          p.currentVelocity,
          p.position,
          deltaTime,
          time: _time,
          cruiseVelocity: p.velocity,
          target: p.target,
        );
      }

      // Update particle rotation
      if (p.alignToVelocity) {
        final v = p.currentVelocity;
        if (v.dx != 0 || v.dy != 0) p.rotation = atan2(v.dy, v.dx) + pi / 2;
      } else if (p.rotationSpeed != 0) {
        p.updateRotation = p.rotation + deltaTime * p.rotationSpeed;
      }
    }
    widget.onTick?.call(particles, deltaTime);
    if (widget.connectDots) {
      connectLines();
    } else {
      _activeLineCount = 0;
    }

    var burstsBusy = false;
    for (final burst in widget.burstEmitters) {
      // A burst waiting to fire counts as work, even if its particles are
      // all gone again by the end of this tick.
      if (!burstsBusy && !burst.isIdle) burstsBusy = true;
      burst.updateParticles(deltaTime, width, height, _size);
      if (!burstsBusy && !burst.isIdle) burstsBusy = true;
    }

    // Single repaint signal per tick — drives the CustomPaint via its
    // repaint listenable instead of rebuilding the widget tree.
    _pulse.ping();

    if (burstsBusy) {
      _burstsBusy = true;
    } else if (_burstsBusy) {
      _burstsBusy = false;
      widget.onBurstsComplete?.call();
    }
  }

  @override
  void didUpdateWidget(Particles oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Keep the canvas size in sync with explicit dimensions. This may be
    // the moment the scene initializes (first non-empty size), in which case
    // the current emitters have just been attached and must not be diffed
    // against the previous widget below.
    final wasInitialized = _initialized;
    final width = _explicitWidth, height = _explicitHeight;
    if (width != null && height != null) _layout(Size(width, height));

    if (oldWidget.paused != widget.paused) {
      if (widget.paused) {
        _runner.pause();
      } else {
        _runner.resume();
      }
    }

    // If the burst emitter list changed, detach emitters that are gone
    // (stops their schedule + frees pools) and attach the new ones.
    if (wasInitialized &&
        !identical(oldWidget.burstEmitters, widget.burstEmitters)) {
      final before = oldWidget.burstEmitters;
      final after = widget.burstEmitters;
      // Emitters are often constructed inline in build, so a rebuild hands
      // over a list of new instances that mean the same thing. When the
      // list keeps its length, a newcomer takes over from the emitter that
      // sat in its place: particles in flight, pending bursts and the
      // schedule all carry on.
      final samePlaces = before.length == after.length;
      final replaced = <BurstEmitter>{};
      for (int i = 0; i < before.length; i++) {
        final burst = before[i];
        if (after.contains(burst)) continue;
        if (samePlaces && !before.contains(after[i])) {
          _attach(after[i], replacing: burst);
          replaced.add(after[i]);
        } else {
          _detach(burst);
        }
      }
      for (final burst in after) {
        if (!before.contains(burst) && !replaced.contains(burst)) {
          _attach(burst);
        }
      }
    }
    // NOTE: a changed `particles` list or `particleEmitter` instance is
    // deliberately NOT re-initialized here — parents commonly construct both
    // inline in build, and re-initializing would reset the whole scene on
    // every parent rebuild (e.g. a confetti tap's setState). Pass a new Key
    // to swap the particle set.
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_repaint);
    _runner.stop();
    if (_initialized) widget.burstEmitters.forEach(_detach);
    _pulse.dispose();
    super.dispose();
  }

  void _addLine(Particle a, Particle b, double distance) {
    final style = widget.connectionStyle;
    if (_activeLineCount < _linePool.length) {
      _linePool[_activeLineCount]
        ..reset(a, b, distance)
        ..style = style;
    } else {
      _linePool.add(ParticleLine(a, b, distance, style));
    }
    _activeLineCount++;
  }

  /// Finds every pair of particles closer than the connect distance and
  /// stores them in the line pool for the painter.
  void connectLines() {
    _activeLineCount = 0;
    final particles = _particles;
    final int count = particles.length;
    final double threshold = widget.connectionStyle.maxDistance;
    // `!(x > 0)` also rejects NaN.
    if (count < 2 || !(threshold > 0) || !threshold.isFinite) return;
    final double thresholdSquared = threshold * threshold;

    if (count >= _gridThreshold &&
        _connectLinesWithGrid(particles, threshold, thresholdSquared)) {
      return;
    }

    for (int point1 = 0; point1 < count; point1++) {
      final a = particles[point1];
      final ax = a.position.dx, ay = a.position.dy;
      for (int point2 = point1 + 1; point2 < count; point2++) {
        final b = particles[point2];
        final double dx = b.position.dx - ax;
        final double dy = b.position.dy - ay;
        final double distSquared = dx * dx + dy * dy;
        if (distSquared < thresholdSquared) {
          _addLine(a, b, sqrt(distSquared));
        }
      }
    }
  }

  /// Pair search over a uniform grid whose cells are at least [threshold]
  /// wide, so only neighbouring cells need comparing: roughly linear in the
  /// particle count instead of quadratic. Returns false (having added no
  /// lines) when the positions can't be bucketed, so the caller can fall
  /// back to brute force.
  bool _connectLinesWithGrid(
    List<Particle> particles,
    double threshold,
    double thresholdSquared,
  ) {
    final int count = particles.length;
    double minX = double.infinity, minY = double.infinity;
    double maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    for (int i = 0; i < count; i++) {
      final pos = particles[i].position;
      // NaN never compares, so it would slip through the min/max below.
      if (pos.dx != pos.dx || pos.dy != pos.dy) return false;
      if (pos.dx < minX) minX = pos.dx;
      if (pos.dx > maxX) maxX = pos.dx;
      if (pos.dy < minY) minY = pos.dy;
      if (pos.dy > maxY) maxY = pos.dy;
    }
    final double spanX = maxX - minX, spanY = maxY - minY;
    if (!spanX.isFinite || !spanY.isFinite) return false;
    // A particle absurdly far away would need more cells than an int can
    // count; leave such scenes to brute force.
    if (spanX / threshold > 1e6 || spanY / threshold > 1e6) return false;

    // Grow the cells until the grid is a manageable size (stray particles
    // far outside the canvas would otherwise blow it up).
    double cell = threshold;
    int cols = (spanX / cell).floor() + 1;
    int rows = (spanY / cell).floor() + 1;
    while (cols * rows > 4096) {
      cell *= 2;
      cols = (spanX / cell).floor() + 1;
      rows = (spanY / cell).floor() + 1;
    }
    final int cellCount = cols * rows;

    if (_cellOf.length < count) {
      _cellOf = Int32List(count);
      _sorted = Int32List(count);
    }
    if (_cellStart.length < cellCount + 1) {
      _cellStart = Int32List(cellCount + 1);
    } else {
      _cellStart.fillRange(0, cellCount + 1, 0);
    }

    // Counting sort of particle indices by cell.
    for (int i = 0; i < count; i++) {
      final pos = particles[i].position;
      final int cx = ((pos.dx - minX) / cell).floor();
      final int cy = ((pos.dy - minY) / cell).floor();
      final int c = cy * cols + cx;
      _cellOf[i] = c;
      _cellStart[c + 1]++;
    }
    for (int c = 0; c < cellCount; c++) {
      _cellStart[c + 1] += _cellStart[c];
    }
    // _cellStart[c] is now the first slot of cell c; fill back to front so
    // each cell keeps its particles in index order.
    for (int i = count - 1; i >= 0; i--) {
      final int c = _cellOf[i];
      // Slots are handed out from the end of each cell's range.
      final int slot = _cellStart[c + 1] - 1;
      _sorted[slot] = i;
      _cellStart[c + 1] = slot;
    }
    // After the fill, _cellStart[c + 1] holds the START of cell c, i.e. the
    // array is shifted by one: cell c spans [_cellStart[c + 1], end(c)) where
    // end(c) is the start of the next cell (or `count` for the last one).

    for (int cy = 0; cy < rows; cy++) {
      for (int cx = 0; cx < cols; cx++) {
        final int c = cy * cols + cx;
        final int start = _cellStart[c + 1];
        final int end = c + 1 < cellCount ? _cellStart[c + 2] : count;
        if (start == end) continue;

        for (int s = start; s < end; s++) {
          final int i = _sorted[s];
          final a = particles[i];
          final ax = a.position.dx, ay = a.position.dy;

          // Same cell: each pair once.
          for (int t = s + 1; t < end; t++) {
            _testPair(particles, i, _sorted[t], a, ax, ay, thresholdSquared);
          }
          // Forward neighbours: right, down-left, down, down-right.
          if (cx + 1 < cols) {
            _testCell(particles, c + 1, cellCount, count, i, a, ax, ay,
                thresholdSquared);
          }
          if (cy + 1 < rows) {
            if (cx > 0) {
              _testCell(particles, c + cols - 1, cellCount, count, i, a, ax, ay,
                  thresholdSquared);
            }
            _testCell(particles, c + cols, cellCount, count, i, a, ax, ay,
                thresholdSquared);
            if (cx + 1 < cols) {
              _testCell(particles, c + cols + 1, cellCount, count, i, a, ax, ay,
                  thresholdSquared);
            }
          }
        }
      }
    }
    return true;
  }

  void _testCell(
    List<Particle> particles,
    int cell,
    int cellCount,
    int count,
    int i,
    Particle a,
    double ax,
    double ay,
    double thresholdSquared,
  ) {
    final int start = _cellStart[cell + 1];
    final int end = cell + 1 < cellCount ? _cellStart[cell + 2] : count;
    for (int t = start; t < end; t++) {
      _testPair(particles, i, _sorted[t], a, ax, ay, thresholdSquared);
    }
  }

  void _testPair(
    List<Particle> particles,
    int i,
    int j,
    Particle a,
    double ax,
    double ay,
    double thresholdSquared,
  ) {
    final b = particles[j];
    final double dx = b.position.dx - ax;
    final double dy = b.position.dy - ay;
    final double distSquared = dx * dx + dy * dy;
    if (distSquared < thresholdSquared) {
      // The lower-index particle is the line's origin (it lends its color),
      // matching the brute-force order.
      if (i < j) {
        _addLine(a, b, sqrt(distSquared));
      } else {
        _addLine(b, a, sqrt(distSquared));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = _explicitWidth, height = _explicitHeight;
    if (width != null && height != null) {
      // Normally a no-op; after a hot reload it starts the scene again.
      _layout(Size(width, height));
      return _buildCanvas(Size(width, height));
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        // Fill what the parent offers; fall back to the screen on an axis
        // where the parent sets no limit.
        final size = Size(
          width ??
              (constraints.hasBoundedWidth
                  ? constraints.maxWidth
                  : MediaQuery.maybeSizeOf(context)?.width ?? 0),
          height ??
              (constraints.hasBoundedHeight
                  ? constraints.maxHeight
                  : MediaQuery.maybeSizeOf(context)?.height ?? 0),
        );
        _layout(size);
        return _buildCanvas(size);
      },
    );
  }

  Widget _buildCanvas(Size size) {
    Widget canvas = RepaintBoundary(
      child: CustomPaint(
        size: size,
        willChange: true,
        painter: ParticlePainter(
          particles: _particles,
          lines: _linePool,
          activeLineCount: () => _activeLineCount,
          burstEmitters: widget.burstEmitters,
          batched: widget.batched,
          blendMode: widget.blendMode,
          onPaint: _sawPaint,
          devicePixelRatio: MediaQuery.maybeDevicePixelRatioOf(context) ??
              View.maybeOf(context)?.devicePixelRatio ??
              1,
          repaint: _pulse,
        ),
      ),
    );
    if (widget.clipBehavior != Clip.none) {
      canvas = ClipRect(clipBehavior: widget.clipBehavior, child: canvas);
    }
    final interaction = widget.interaction;
    return SizedBox(
      height: size.height,
      width: size.width,
      child: interaction == null
          ? canvas
          : Stack(
              children: [
                canvas,
                ParticleScope(
                  particles: _particles,
                  onParticlesMoved: _pulse.ping,
                  child: interaction,
                ),
              ],
            ),
    );
  }
}
