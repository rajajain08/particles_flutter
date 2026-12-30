import 'dart:collection';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:particles_flutter/src/component/particle/particle.dart';
import 'package:particles_flutter/src/component/particle_line.dart';
import 'package:particles_flutter/src/component/particle_scope.dart';
import 'package:particles_flutter/src/core/runner.dart';
import 'package:particles_flutter/src/painters/caches.dart';
import 'package:particles_flutter/src/painters/image_atlas.dart';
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
///   different set of particles, give the widget a new [Key]. The list
///   itself stays live, though: replace *elements* of it in place, add to
///   it or remove from it, with or without a [particleEmitter], and the
///   next frame shows the change (see [particles]). Everything else
///   (physics, bounds, emitter position, connection style, …) is read live.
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
    this.restitution = 1,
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
  })  : assert(timeScale >= 0, 'timeScale cannot be negative'),
        assert(restitution >= 0 && restitution <= 1,
            'restitution must be between 0 and 1');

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
  ///
  /// ## Editing the list while the scene runs
  ///
  /// The engine keeps reading the list it was given, so a (growable) list
  /// can be edited in place and the next frame shows the result:
  ///
  /// ```dart
  /// particles[3] = star;       // shown as it is: give it a position
  /// particles.add(another);    // scattered, or released by the emitter
  /// particles.remove(old);     // gone
  /// ```
  ///
  /// * **Replace** an entry and the new particle takes its place where
  ///   *it* is — set its `position` (to the old particle's, say).
  /// * **Add** an entry and the engine places it: at a random point of the
  ///   canvas, or, with a [particleEmitter], at the emitter when its turn
  ///   comes.
  /// * **Remove** an entry and it is gone from the canvas.
  ///
  /// With a [particleEmitter] the particles on the canvas are the front of
  /// this list: the emitter releases it from the first entry on. Entries
  /// behind the last released one are waiting, wherever they came from;
  /// removing an entry in front of them does not release anything early.
  final List<Particle> particles;

  /// What happens when a particle reaches the edge of the canvas:
  ///
  /// * [BoundType.none] — it leaves (and is recycled by a recycling
  ///   [particleEmitter]). The default.
  /// * [BoundType.wrapAround] — it re-enters from the opposite edge.
  /// * [BoundType.bounce] — it bounces back, keeping as much of its speed
  ///   as [restitution] says.
  final BoundType boundType;

  /// How much of its speed a particle keeps when it bounces off an edge
  /// with [BoundType.bounce], from `1` (all of it: a perfect bounce, the
  /// default) down to `0` (none: it stops against the edge).
  ///
  /// Anything below `1` lets a scene with gravity come to rest. Each
  /// bounce is lower than the one before, and an edge that takes speed is
  /// also rough: a particle sliding along an edge it is pressed against
  /// (by gravity, say) is slowed by friction until it lies still, with a
  /// `currentVelocity` of zero. A particle lying still stops turning, too.
  /// (The friction coefficient is a quarter of what the bounce loses,
  /// `(1 - restitution) / 4`; at `1` the edges are perfectly smooth.)
  ///
  /// ```dart
  /// // Balls that drop, bounce lower and lower, and settle on the floor.
  /// Particles(
  ///   boundType: BoundType.bounce,
  ///   restitution: 0.6,
  ///   particlePhysics: const ParticlePhysics(gravityScale: 900),
  ///   particles: balls,
  /// )
  /// ```
  ///
  /// Around `0.8` is a rubber ball, `0.5` a wooden one, `0.2` paper.
  /// Particles fired by [burstEmitters] are not affected: they never meet
  /// the edges.
  final double restitution;

  /// Lets the pointer act on the particles: a tap and (on desktop/web) the
  /// mouse cursor push them away, gather them or stir them, and lines can
  /// join the pointer to the particles around it.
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
  ///
  /// The emitter works through [particles] from the front, and what is on
  /// the canvas is always the released front of that same list — so the
  /// list can be edited while the scene runs, as described at [particles].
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
  /// The list is the one given to [particles]. With a [particleEmitter] it
  /// is the part of that list released so far: replacing an entry of it
  /// replaces the entry of your list, removing one removes it there, and
  /// adding one puts a particle on the canvas at once (add to your own
  /// list instead to have the emitter release it).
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
  /// push frozen particles and the lines to the pointer follow it. The
  /// attract and swirl modes are forces, so they wait for the scene to
  /// run again.)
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
  /// The same goes for 32 or more `ImageParticle`s and `TextParticle`s in
  /// a row, in any mix: they are drawn in one call from a shared atlas (an
  /// image joins it once its outermost pixels are known to be transparent,
  /// as those of a sprite usually are; images larger than 512 px never
  /// do). And for connection lines, from 24 lines up.
  ///
  /// Batched particles are tinted sprites rather than freshly drawn shapes.
  /// They look the same; set this to `false` if you need pixel-identical
  /// output to drawing each particle individually. What a sprite cannot
  /// stand in for is left out of the batch and drawn the ordinary way:
  /// rings, rectangles more than two and a half times as long as wide,
  /// confetti with corners rounder than a fifth of its shorter side, glows
  /// much tighter or much wider than their circle, and everything under a
  /// blend mode that also acts where a particle is transparent
  /// ([BlendMode.src], [BlendMode.srcIn], [BlendMode.modulate] and their
  /// kind).
  ///
  /// With `false`, connection lines are drawn as 3.5 drew them: one by
  /// one, or — when they share a color — in sixteen steps of fading.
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

/// Stands in for the pointer as the far end of the lines drawn to it
/// (`ParticleInteraction.connectPointer`), so that they are ordinary
/// [ParticleLine]s. Never part of the particle list, never painted.
class _PointerAnchor extends Particle {
  _PointerAnchor()
      : super(color: const Color(0xFFFFFFFF), velocity: Offset.zero);

  @override
  void drawParticle(Canvas canvas, Size size) {}
}

/// The particles of an emitter scene that are on the canvas: a window on
/// the front of the list given to [Particles.particles], as long as the
/// number of particles the emitter has released.
///
/// It reads straight from that list, so an entry replaced there is the one
/// simulated and painted from the next frame on. Because the caller may
/// also add to the list and remove from it, [sync] checks before the list
/// is used that the boundary between released and waiting particles is
/// still where it belongs, and moves it when entries in front of it came
/// or went.
///
/// Writing through this list writes to the caller's list: replacing an
/// entry replaces it there, removing one removes it there, and adding one
/// inserts it at the boundary, on the canvas at once.
class _ReleasedParticles extends ListBase<Particle> {
  _ReleasedParticles(this._source, this._extras);

  /// The list the caller gave to the engine.
  final List<Particle> _source;

  /// Particles that an [Emitter] subclass put on the canvas by hand while
  /// leaving the releasing to the engine. They follow the released ones.
  /// Normally empty.
  final List<Particle> _extras;

  /// How many entries of [_source] have been released.
  int _count = 0;

  // The boundary as it was when last looked at: the newest released
  // particle, the first one waiting, and the length of the list.
  Particle? _newest;
  Particle? _next;
  int _knownLength = 0;

  /// Tags the particles this window has released, for the one case in
  /// which the two particles above are not enough ([_locate]).
  static final Expando<Object> _releasedBy = Expando<Object>();
  final Object _tag = Object();

  /// How many leading entries of the caller's list are on the canvas.
  int get head {
    final len = _source.length;
    return _count < len ? _count : len;
  }

  @override
  int get length => head + _extras.length;

  @override
  Particle operator [](int index) {
    final live = head;
    return index < live ? _source[index] : _extras[index - live];
  }

  @override
  void operator []=(int index, Particle value) {
    final live = head;
    if (index < live) {
      _source[index] = value;
      _releasedBy[value] = _tag;
      if (index == live - 1) _newest = value;
    } else {
      _extras[index - live] = value;
    }
  }

  @override
  set length(int newLength) {
    final live = head;
    if (newLength > live + _extras.length) {
      throw UnsupportedError(
          'The particles on the canvas cannot be extended by setting the '
          'length of the list; add particles to it instead.');
    }
    if (newLength >= live) {
      _extras.length = newLength - live;
      return;
    }
    _extras.clear();
    _source.removeRange(newLength, live);
    _count = newLength;
    _remember();
  }

  /// Puts [element] on the canvas now, ahead of the particles still
  /// waiting for the emitter.
  @override
  void add(Particle element) {
    if (_extras.isNotEmpty) {
      _extras.add(element);
      return;
    }
    final live = head;
    _source.insert(live, element);
    _releasedBy[element] = _tag;
    _count = live + 1;
    _remember();
  }

  /// Whether a particle is waiting for the emitter.
  bool get hasWaiting => _count < _source.length;

  /// Moves the next waiting particle onto the canvas and returns it.
  Particle release() {
    final particle = _source[_count++];
    _releasedBy[particle] = _tag;
    _remember();
    return particle;
  }

  void _remember() {
    final source = _source;
    final len = source.length;
    final count = _count;
    _newest = count > 0 && count <= len ? source[count - 1] : null;
    _next = count < len ? source[count] : null;
    _knownLength = len;
  }

  /// Puts the boundary back where it belongs if the caller's list was
  /// edited since the last look. Costs two comparisons when it was not.
  void sync() {
    final source = _source;
    final len = source.length;
    final count = _count;
    if (count > 0 && !(count <= len && identical(source[count - 1], _newest))) {
      _count = _locate(count, len);
    }
    _remember();
  }

  /// Where the boundary is now that the newest released particle is no
  /// longer in its slot.
  ///
  /// What the emitter has released carries this window's tag, wherever an
  /// edit has moved it: the boundary is one past the last of those.
  /// Untagged particles in front of it were put in the place of released
  /// ones, and are on the canvas with them; whatever follows is waiting.
  int _locate(int count, int len) {
    final source = _source;
    final tag = _tag;
    final next = _next;
    int boundary;
    if (next != null && count < len && identical(source[count], next)) {
      // The first waiting particle has not moved: the slot in front of it
      // was given another particle, which is on the canvas in its place.
      boundary = count;
    } else {
      boundary = len;
      while (
          boundary > 0 && !identical(_releasedBy[source[boundary - 1]], tag)) {
        boundary--;
      }
      if (boundary == 0 && len >= _knownLength) {
        // Not one released particle is left, and the list is no shorter:
        // every entry was given a new particle (state kept in immutable
        // particles, replaced each time it changes). As many as before
        // are on the canvas.
        boundary = count < len ? count : len;
      }
    }
    for (var index = 0; index < boundary; index++) {
      final particle = source[index];
      if (!identical(_releasedBy[particle], tag)) _releasedBy[particle] = tag;
    }
    return boundary;
  }
}

class _ParticlesState extends State<Particles> with TickerProviderStateMixin {
  /// A single frame never advances the simulation by more than this, so a
  /// dropped frame — or coming back from a covered route or a background
  /// tab — cannot fling particles across the screen.
  static const double _maxDeltaTime = 0.1;

  /// Below this many particles a brute-force pair search beats building a
  /// grid for [Particles.connectDots].
  static const int _gridThreshold = 64;

  /// The list an [Emitter] subclass with its own `emit` fills, cluster by
  /// cluster: the render list of such a scene.
  final List<Particle> _emitted = [];

  /// The list handed to [Particles.particles] at init. With an emitter the
  /// particles are released from its front, in order.
  List<Particle> _source = const [];

  /// The released part of [_source] when the engine itself releases the
  /// emitter's particles; null without an emitter, and when an [Emitter]
  /// subclass does the releasing in its own `emit`.
  _ReleasedParticles? _released;

  /// Live render list, captured ONCE at initialization (old-engine contract):
  /// without an emitter it is the `widget.particles` instance from init time
  /// (by reference — in-place slot swaps, pool-cycling pattern, are picked up
  /// next frame); with an emitter it is [_released], a window on the released
  /// front of that same list, or [_emitted] when an [Emitter] subclass
  /// releases the particles itself.
  ///
  /// Rebuilding [Particles] with a fresh list/emitter instance is deliberately
  /// ignored so parents may construct them inline in build; pass a new [Key]
  /// to re-initialize with a different particle set.
  List<Particle> _particles = const [];

  /// Where the engine's own loops read the particles on the canvas from:
  /// the leading [_liveCount] entries of this list. Always a plain list.
  ///
  /// It is [_particles], except in an emitter scene, where reading through
  /// the window on the released particles would cost a call per particle:
  /// there it is the caller's list itself, [_source], read up to
  /// [_ReleasedParticles.head] (or [_mixed]). It is kept in a field of its
  /// own, set when the scene starts, rather than chosen frame by frame: a
  /// loop over "one list or the other" is one the compiler cannot make
  /// tight.
  List<Particle> _storage = const [];

  /// The window whose [_ReleasedParticles.head] bounds [_storage], or null
  /// when the whole of [_storage] is on the canvas.
  _ReleasedParticles? get _window =>
      identical(_storage, _source) ? _released : null;

  int get _liveCount {
    final window = _window;
    return window == null ? _storage.length : window.head;
  }

  /// [_storage] for the rare scene whose [Emitter] subclass both leaves the
  /// releasing to the engine and puts particles of its own on the canvas:
  /// the released particles followed by those, copied afresh every tick.
  List<Particle>? _mixed;

  /// Keeps [_storage] in step with what an [Emitter] subclass has put on
  /// the canvas by hand. Nothing to do in any other scene.
  void _refreshStorage() {
    final released = _released;
    if (released == null) return;
    if (_emitted.isEmpty) {
      if (!identical(_storage, _source)) _storage = _source;
      return;
    }
    final mixed = _mixed ??= [];
    mixed
      ..clear()
      ..addAll(_source.getRange(0, released.head))
      ..addAll(_emitted);
    _storage = mixed;
  }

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

  /// Seconds until [_emitter] releases its next cluster.
  double _emitCountdown = 0;

  /// The pointer as [ParticleInteraction] reports it.
  late final ParticlePointer _pointer =
      ParticlePointer(onChanged: _pointerChanged);

  /// The far end of the lines to the pointer.
  final _PointerAnchor _pointerAnchor = _PointerAnchor();

  /// Particles the pointer has attracted or stirred, with the engine time
  /// at which it last had hold of them. Once it lets go they are eased back
  /// to their own velocity; see [_settleStirred].
  final Map<Particle, double> _stirred = Map<Particle, double>.identity();

  /// Whether a burst emitter had work to do on the previous tick; used to
  /// report the busy → idle edge through [Particles.onBurstsComplete].
  bool _burstsBusy = false;

  /// Ticks since the painter last ran. More than a couple means nobody is
  /// looking: the widget is scrolled away, offstage or fully transparent.
  int _ticksSincePaint = 0;

  /// Whether the clock is stopped because the scene is out of sight.
  bool _asleep = false;

  /// Trail points are recorded on this clock, not once per frame, so a
  /// trail is as long on a 120 Hz display as on a 60 Hz one.
  double _trailClock = 0;
  static const double _trailInterval = 1 / 64;

  @override
  void initState() {
    super.initState();
    _runner.run(this, _tick);
    if (widget.paused) _runner.pause();
    final width = _explicitWidth, height = _explicitHeight;
    if (width != null && height != null) _layout(Size(width, height));
    PaintingBinding.instance.systemFonts.addListener(_repaint);
    _CacheWarden.engineStarted();
  }

  void _sawPaint() {
    _ticksSincePaint = 0;
    if (_asleep) _wake();
    // The painter is about to read the list: make sure an edit made since
    // the last tick does not put a waiting particle on the canvas.
    _released?.sync();
  }

  /// Starts the clock again after the scene was out of sight.
  void _wake() {
    _asleep = false;
    // Bursts asked for while nobody was looking do not all go off at once
    // now: the latest one stands for them.
    for (final burst in widget.burstEmitters) {
      burst.keepLastTrigger();
    }
    if (!widget.paused) _runner.resume();
  }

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
    _released = null;
    _stirred.clear();
    _particles = _storage = _source;

    for (int index = 0; index < _source.length; index++) {
      final p = _source[index];
      p.updateVelocity = p.velocity;
      // The same particles may have run in another engine before (a
      // re-keyed widget); their old trail does not belong here.
      p.clearTrail();
      p.hasBeenPlaced = true;
      if (emitter != null) continue;
      if (!p.hasExplicitStartPosition) {
        p.updatePosition = _randomPlace(p, width, height);
      }
      // Stagger initial age so particles don't all expire simultaneously
      final lifetime = p.lifetime;
      if (lifetime != null) {
        p.updateAge = _rng.nextDouble() * lifetime;
        ParticleLifetime.update(p);
      }
    }

    _emitCountdown = 0;
    if (emitter != null) {
      // An Emitter subclass with its own emit() releases the particles
      // itself, into a list of its own; otherwise the engine does it on
      // its clock, and the canvas shows the released front of the list
      // the caller passed in.
      if (emitter.beginEmission(_source, _emitted)) {
        _particles = _released = _ReleasedParticles(_source, _emitted);
        _emit(0);
      } else {
        _particles = _storage = _emitted;
      }
    }

    for (final burst in widget.burstEmitters) {
      _attach(burst);
    }
    // The first frame is painted before the first tick, and a scene that
    // starts out paused has no tick at all: connect the dots now.
    _updateLines();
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
    final released = _released;
    if (released == null || emitter == null) return;
    // The caller may have edited the list since the last frame.
    released.sync();
    if (!released.hasWaiting) return;
    _emitCountdown -= deltaTime;
    final delay = emitter.delay.inMicroseconds / Duration.microsecondsPerSecond;
    final clusterSize = emitter.clusterSize < 1 ? 1 : emitter.clusterSize;
    while (_emitCountdown <= 0 && released.hasWaiting) {
      for (int cluster = 0;
          cluster < clusterSize && released.hasWaiting;
          cluster++) {
        released.release()
          ..hasBeenPlaced = true
          ..updatePosition = emitter.spawnPosition(_size, _rng);
      }
      // No delay: release everything at once.
      if (delay > 0) _emitCountdown += delay;
    }
  }

  /// Executes every frame.
  void _tick(double rawDeltaTime, double _) {
    if (!mounted || !_initialized) return;
    if (++_ticksSincePaint > 3 && !widget.simulateWhenHidden) {
      // Not painted for a few frames: out of sight. Leave the scene as it
      // is and stop the clock, so that nothing is scheduled on its account.
      // One last request to be repainted stays with the render object; it
      // is honoured the moment the widget is seen again, and the painter
      // starts the clock ([_sawPaint]).
      _ticksSincePaint = 4;
      _asleep = true;
      _pulse.ping();
      _runner.pause();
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

    _emit(deltaTime);
    _refreshStorage();

    final particles = _particles;
    // The pointer's pull comes first, so that this frame's physics (a
    // speed cap, say) and edges get the last word.
    _applyPointer(deltaTime);
    _advance(deltaTime, recordTrails);
    final onTick = widget.onTick;
    if (onTick != null) {
      // Callbacks above may have edited the list; so may this one.
      _released?.sync();
      onTick(particles, deltaTime);
      _released?.sync();
      // What it put into the scene is given a place before it is painted.
      _placeNewcomers();
    }
    _released?.sync();
    _updateLines();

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

  /// Gives the particles that have just been put into the scene, and have
  /// no place of their own, somewhere to be. ([_advance] does the same for
  /// what it comes across; this is for particles added after it ran.)
  void _placeNewcomers() {
    final list = _storage;
    final window = _window;
    final emitter = _emitter;
    final count = window == null ? list.length : window.head;
    for (int index = 0; index < count && index < list.length; index++) {
      final p = list[index];
      if (p.hasBeenPlaced) continue;
      p.hasBeenPlaced = true;
      if (!p.hasExplicitStartPosition && p.position == Offset.zero) {
        p.position = emitter == null
            ? _randomPlace(p, _size.width, _size.height)
            : emitter.spawnPosition(_size, _rng);
      }
    }
  }

  /// Ages, moves and turns every particle on the canvas by [deltaTime].
  ///
  /// The loop is a method of its own to keep it tight: what the rest of the
  /// tick does, and when it first does it, has no bearing on how this is
  /// compiled.
  void _advance(double deltaTime, bool recordTrails) {
    final width = _size.width, height = _size.height;
    final boundType = widget.boundType;
    final physics = widget.particlePhysics;
    final emitter = _emitter;
    final recycles = emitter != null && emitter.recycles;
    final onExpired = widget.onParticleExpired;
    // Whether the edges take speed, and hold what comes to rest on them.
    final bool lossy = boundType == BoundType.Bounce && widget.restitution < 1;
    // An emitter scene is read from the caller's own list, up to the last
    // released entry, rather than through the window on it.
    final list = _storage;
    final window = _window;
    for (int index = 0; index < list.length; index++) {
      // Past the last released entry, the rest are waiting. (Looked up
      // every time round: a callback may have edited the list.)
      if (window != null && index >= window.head) break;
      final p = list[index];
      if (!p.hasBeenPlaced) {
        // New to the scene — added to the list, or put in the place of
        // another — and not yet given somewhere to be.
        p.hasBeenPlaced = true;
        if (!p.hasExplicitStartPosition && p.position == Offset.zero) {
          // Without an emitter it is scattered like the rest; with one it
          // comes out of the emitter.
          p.position = emitter == null
              ? _randomPlace(p, width, height)
              : emitter.spawnPosition(_size, _rng);
        }
      }
      // How far the edges are moved in for this particle when it bounces.
      double insetX = 0, insetY = 0;

      // Age + lifetime features
      p.updateAge = p.age + deltaTime;
      final lifetime = p.lifetime;
      if (lifetime != null) {
        if (p.isExpired) {
          if (onExpired != null) {
            onExpired(p);
            // The callback may have edited the list.
            window?.sync();
          }
          if (recycles) {
            emitter.respawn(p, _size, _rng);
          } else {
            // No emitter: respawn at random position so pool never drains
            p.updatePosition = _randomPlace(p, width, height);
            p.updateVelocity = p.velocity;
          }
          // A short, random wait at its start-of-life look, so particles
          // that began together drift apart instead of expiring together
          // for ever. (A head start would do the same but skip the start
          // of a fade-in: the particle would pop into view.)
          p.updateAge = -_rng.nextDouble() * (lifetime * 0.15);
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
        // It turns around where its side meets the edge, not its middle:
        // the edges are moved in by half its size, for it alone.
        final body = p.bodySize;
        final scale = p.currentScale;
        insetX = body.width * scale * 0.5;
        insetY = body.height * scale * 0.5;
        if (insetX > width * 0.5) insetX = width * 0.5;
        if (insetY > height * 0.5) insetY = height * 0.5;
        final maxX = width - insetX, maxY = height - insetY;
        p.updatePosition =
            dx >= insetX && dx <= maxX && dy >= insetY && dy <= maxY
                // Nowhere near an edge: the usual case.
                ? Offset(dx, dy)
                : _bounce(
                    dx, dy, insetX, insetY, maxX, maxY, p, widget.restitution);
      } else if (outOfBound(dx, dy, width, height)) {
        if (!recycles) {
          p.updatePosition = Offset(dx, dy);
        } else if (_isLeaving(dx, dy, velocity, width, height)) {
          emitter.respawn(p, _size, _rng);
          p.clearTrail();
          // Its age is back to zero: so are the color, size and opacity
          // it had grown into, from this frame on.
          if (lifetime != null) ParticleLifetime.update(p);
        } else {
          // Outside, but on its way in: it has not left. An emitter may
          // sit beyond the edge and send its particles onto the canvas.
          p.updatePosition = Offset(dx, dy);
        }
      } else {
        p.updatePosition = Offset(dx, dy);
      }

      if (physics != null) {
        final rebound = p.currentVelocity;
        var pushed = physics.integrate(
          rebound,
          p.position,
          deltaTime,
          time: _time,
          cruiseVelocity: p.velocity,
        );
        final target = p.target;
        if (target != null && physics.spring > 0) {
          pushed = physics.applySpring(pushed, p.position, target, deltaTime);
        }
        p.updateVelocity = pushed;
        if (lossy) {
          _restOnEdge(p, rebound, insetX, insetY, width - insetX,
              height - insetY, widget.restitution);
        }
      }

      // Update particle rotation
      if (p.alignToVelocity) {
        final v = p.currentVelocity;
        if (v.dx != 0 || v.dy != 0) p.rotation = atan2(v.dy, v.dx) + pi / 2;
      } else if (p.rotationSpeed != 0) {
        // (What has come to rest against an edge no longer turns.)
        if (!lossy ||
            !_liesStill(p, insetX, insetY, width - insetX, height - insetY)) {
          p.updateRotation = p.rotation + deltaTime * p.rotationSpeed;
        }
      }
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
      } else if (!_asleep) {
        _runner.resume();
      }
    }
    // Asked to keep going out of sight, while asleep out of sight.
    if (_asleep && widget.simulateWhenHidden) _wake();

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
    // A paused scene has no tick to pick up a change of `connectDots`, of
    // the connection style or of the interaction.
    if (wasInitialized && widget.paused) _updateLines();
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
    // The copies of this scene's images and emoji, packed for batching.
    ImageAtlas.release(_particles);
    _pulse.dispose();
    super.dispose();
  }

  /// A random place on the canvas for [p]. Between bouncing edges it is one
  /// where the particle fits whole, so that it is not pushed in on its
  /// first frame.
  Offset _randomPlace(Particle p, double width, double height) {
    final x = _rng.nextDouble(), y = _rng.nextDouble();
    if (widget.boundType != BoundType.Bounce) {
      return Offset(x * width, y * height);
    }
    final body = p.bodySize;
    // The size it has at the start of a life, which is when it is placed.
    final scale = p.startScale;
    double insetX = body.width * scale * 0.5;
    double insetY = body.height * scale * 0.5;
    if (insetX > width * 0.5) insetX = width * 0.5;
    if (insetY > height * 0.5) insetY = height * 0.5;
    return Offset(
      insetX + x * (width - 2 * insetX),
      insetY + y * (height - 2 * insetY),
    );
  }

  /// Whether a particle at ([x], [y]), outside the canvas, is going away
  /// from it: beyond an edge and not moving back toward that edge. (The
  /// margin is the one [outOfBound] allows.)
  static bool _isLeaving(
    double x,
    double y,
    Offset velocity,
    double maxX,
    double maxY,
  ) {
    const margin = 5.0;
    return (x > maxX + margin && velocity.dx >= 0) ||
        (x < -margin && velocity.dx <= 0) ||
        (y > maxY + margin && velocity.dy >= 0) ||
        (y < -margin && velocity.dy <= 0);
  }

  // --- Edges that take speed ----------------------------------------------

  /// How rough the edges are for a given restitution: the friction
  /// coefficient between an edge and a particle. A perfectly bouncy edge is
  /// perfectly smooth; the deader the bounce, the more the edge grips.
  static double _edgeGrip(double restitution) => (1 - restitution) * 0.25;

  /// [speed] after an edge has rubbed [loss] off it.
  static double _rubbed(double speed, double loss) =>
      speed > loss ? speed - loss : (speed < -loss ? speed + loss : 0);

  /// Brings a particle that has crossed an edge of the box [minX]..[maxX]
  /// by [minY]..[maxY] back onto that edge and turns it around, returning
  /// [keep] of the speed it hit the edge with (`1`: all of it).
  ///
  /// Only a particle on its way into an edge bounces off it; one that is
  /// outside but already heading back — after a resize, or because it grew
  /// — is just brought in. Friction takes speed along the edge in
  /// proportion to how hard the particle hit it, which is what makes the
  /// loss the same however many frames a landing is spread over.
  static Offset _bounce(
    double x,
    double y,
    double minX,
    double minY,
    double maxX,
    double maxY,
    Particle p,
    double keep,
  ) {
    final grip = _edgeGrip(keep);
    final velocity = p.currentVelocity;
    double vx = velocity.dx, vy = velocity.dy;
    if (x > maxX) {
      x = maxX;
      if (vx > 0) {
        if (grip != 0) vy = _rubbed(vy, grip * vx * (1 + keep));
        vx = -vx * keep;
      }
    } else if (x < minX) {
      x = minX;
      if (vx < 0) {
        if (grip != 0) vy = _rubbed(vy, grip * -vx * (1 + keep));
        vx = -vx * keep;
      }
    }
    if (y > maxY) {
      y = maxY;
      if (vy > 0) {
        if (grip != 0) vx = _rubbed(vx, grip * vy * (1 + keep));
        vy = -vy * keep;
      }
    } else if (y < minY) {
      y = minY;
      if (vy < 0) {
        if (grip != 0) vx = _rubbed(vx, grip * -vy * (1 + keep));
        vy = -vy * keep;
      }
    }
    if (vx != velocity.dx || vy != velocity.dy) {
      p.currentVelocity = Offset(vx, vy);
    }
    return Offset(x, y);
  }

  /// Lets a particle lie against an edge instead of bouncing on it forever.
  ///
  /// [p] has just been given this frame's forces. If it sits on an edge and
  /// they push it into that edge harder than its [rebound] carries it away,
  /// the bounce would not last a frame: the edge takes the push, and rubs
  /// against whatever speed the particle has along it.
  static void _restOnEdge(
    Particle p,
    Offset rebound,
    double minX,
    double minY,
    double maxX,
    double maxY,
    double keep,
  ) {
    final position = p.position;
    final x = position.dx, y = position.dy;
    if (x > minX && x < maxX && y > minY && y < maxY) return;
    final grip = _edgeGrip(keep);
    final velocity = p.currentVelocity;
    double vx = velocity.dx, vy = velocity.dy;
    var held = false;
    if (y >= maxY) {
      if (vy > 0 && rebound.dy <= 0) {
        vx = _rubbed(vx, grip * vy);
        vy = 0;
        held = true;
      }
    } else if (y <= minY) {
      if (vy < 0 && rebound.dy >= 0) {
        vx = _rubbed(vx, grip * -vy);
        vy = 0;
        held = true;
      }
    }
    if (x >= maxX) {
      if (vx > 0 && rebound.dx <= 0) {
        vy = _rubbed(vy, grip * vx);
        vx = 0;
        held = true;
      }
    } else if (x <= minX) {
      if (vx < 0 && rebound.dx >= 0) {
        vy = _rubbed(vy, grip * -vx);
        vx = 0;
        held = true;
      }
    }
    if (held) p.currentVelocity = Offset(vx, vy);
  }

  /// Whether [p] has stopped against an edge.
  static bool _liesStill(
    Particle p,
    double minX,
    double minY,
    double maxX,
    double maxY,
  ) {
    final velocity = p.currentVelocity;
    if (velocity.dx != 0 || velocity.dy != 0) return false;
    final position = p.position;
    return position.dx <= minX ||
        position.dx >= maxX ||
        position.dy <= minY ||
        position.dy >= maxY;
  }

  // --- The pointer ---------------------------------------------------------

  /// How quickly (per second) the pointer brings a particle in its grasp to
  /// the speed it wants it to have.
  static const double _pointerGrip = 4;

  /// The middle of an attracting pointer's reach, as a fraction of it, in
  /// which particles are left to mill about: the pull starts outside it.
  static const double _attractCore = 0.4;

  /// The middle of a stirring pointer's reach, as a fraction of it, that
  /// turns as one piece; outside it everything moves at the same speed.
  static const double _swirlCore = 0.3;

  /// How quickly (per second) a particle the pointer has let go of returns
  /// to its own velocity, and for how long the engine keeps at it.
  static const double _settleRate = 2.5;
  static const double _settleTime = 3;

  void _pointerChanged() {
    if (!mounted || !_initialized) return;
    // A running scene picks the pointer up on its next tick. A paused one
    // has no tick: redo the lines to the pointer here.
    if (widget.paused) {
      _updateLines();
      _pulse.ping();
    }
  }

  /// Called by the interaction layer after it has moved particles by hand.
  void _particlesMoved() {
    // A paused scene has no tick to redo the lines between the particles
    // that were just moved.
    if (widget.paused && _initialized) _updateLines();
    _pulse.ping();
  }

  /// Applies the force of [PointerMode.attract] or [PointerMode.swirl] to
  /// the particles within the pointer's reach, as a change of velocity over
  /// [deltaTime], and eases the ones it has let go of back to their own.
  void _applyPointer(double deltaTime) {
    final interaction = widget.interaction;
    final at = interaction == null ? null : _pointer.position;
    if (at != null && interaction!.mode != PointerMode.repel && deltaTime > 0) {
      final radius =
          _pointer.pressed ? interaction.awayRadius : interaction.hoverRadius;
      final strength = interaction.strength;
      if (radius > 0 && radius.isFinite && strength != 0 && strength.isFinite) {
        _pullOrStir(
          at,
          radius,
          strength,
          deltaTime,
          attract: interaction.mode == PointerMode.attract,
        );
      }
    }
    if (_stirred.isNotEmpty) _settleStirred(deltaTime);
  }

  void _pullOrStir(
    Offset at,
    double radius,
    double strength,
    double deltaTime, {
    required bool attract,
  }) {
    final double px = at.dx, py = at.dy;
    final double radiusSquared = radius * radius;
    final double pull = strength.abs();
    final double orbitSpeed = strength / _pointerGrip;
    // Nothing else would ever slow down a particle the pointer has sped
    // up, unless the scene has forces (or edges) of its own that do.
    final bool remember = widget.particlePhysics == null &&
        !(widget.boundType == BoundType.Bounce && widget.restitution < 1);
    final double now = _time;
    final particles = _storage;
    final int count = _liveCount;
    for (int i = 0; i < count; i++) {
      final p = particles[i];
      final position = p.position;
      final double rx = position.dx - px, ry = position.dy - py;
      final double distanceSquared = rx * rx + ry * ry;
      // Written this way round so that a NaN position is skipped too.
      if (!(distanceSquared < radiusSquared)) continue;
      final double distance = sqrt(distanceSquared);
      // 0 at the pointer, 1 at the edge of its reach.
      final double s = distance / radius;
      final velocity = p.currentVelocity;
      double vx = velocity.dx, vy = velocity.dy;

      if (attract) {
        // The pull: nothing in the middle, strongest half-way out, fading
        // to nothing at the edge so that a particle drifting in or out
        // feels no jolt.
        if (s > _attractCore) {
          final q = (s - _attractCore) / (1 - _attractCore);
          final a = pull * 4 * q * (1 - q) * deltaTime / distance;
          vx -= rx * a;
          vy -= ry * a;
        }
        // The hold: the pointer changes where a particle is heading, not
        // how fast it likes to go. Without it particles would fall in,
        // shoot out the far side and never gather.
        final hold = 1 - exp(-_pointerGrip * (1 - s * s) * deltaTime);
        final own = p.velocity;
        final speed = sqrt(vx * vx + vy * vy);
        if (speed > 1e-6) {
          final scale = 1 + (own.distance / speed - 1) * hold;
          vx *= scale;
          vy *= scale;
        } else {
          vx = own.dx * hold;
          vy = own.dy * hold;
        }
      } else if (distance > 1e-6) {
        // In the frame of the pointer: outward, and along the circle
        // (clockwise on screen, where y points down).
        final nx = rx / distance, ny = ry / distance;
        final tx = -ny, ty = nx;
        double outward = vx * nx + vy * ny;
        double around = vx * tx + vy * ty;
        // The middle turns as one piece, the rest at one speed.
        final orbit = s < _swirlCore ? orbitSpeed * s / _swirlCore : orbitSpeed;
        // Going round means turning: over this frame the particle's
        // heading swings by the angle it travels around the pointer. Half
        // of the turn is made before steering and half after, which keeps
        // a particle on its circle at any frame rate instead of letting it
        // creep in or out.
        final limit = orbit.abs();
        final turning =
            around > limit ? limit : (around < -limit ? -limit : around);
        final half = turning * deltaTime / (2 * distance);
        final cosHalf = cos(half), sinHalf = sin(half);
        var swung = outward * cosHalf - around * sinHalf;
        around = around * cosHalf + outward * sinHalf;
        outward = swung;
        // Steer toward the circle; the grip fades to nothing at the edge
        // of the reach.
        final grip = (1 - s) * (1 - s);
        final blend = 1 - exp(-_pointerGrip * grip * deltaTime);
        around += (orbit - around) * blend;
        outward -= outward * blend;
        swung = outward * cosHalf - around * sinHalf;
        around = around * cosHalf + outward * sinHalf;
        outward = swung;
        vx = outward * nx + around * tx;
        vy = outward * ny + around * ty;
      }
      p.currentVelocity = Offset(vx, vy);
      if (remember) _stirred[p] = now;
    }
  }

  /// Eases particles the pointer has let go of back to the velocity they
  /// were created with.
  ///
  /// Only scenes without physics get here: with physics the scene's own
  /// forces decide what a released particle does.
  void _settleStirred(double deltaTime) {
    if (widget.particlePhysics != null) {
      // Physics was switched on while particles were settling.
      _stirred.clear();
      return;
    }
    final double now = _time;
    final double blend = 1 - exp(-_settleRate * deltaTime);
    // In a bouncing scene a particle's own velocity is its initial one
    // reflected by however many edges it has met: head for the reflection
    // that points the way it is going.
    final bool reflects = widget.boundType == BoundType.Bounce;
    _stirred.removeWhere((p, heldAt) {
      // The pointer still has it.
      if (heldAt == now) return false;
      // Something else is driving it (or it left the scene): let go.
      if (now - heldAt > _settleTime) return true;
      final own = p.velocity;
      final v = p.currentVelocity;
      double homeX = own.dx, homeY = own.dy;
      if (reflects) {
        if (v.dx * homeX < 0) homeX = -homeX;
        if (v.dy * homeY < 0) homeY = -homeY;
      }
      final dx = homeX - v.dx, dy = homeY - v.dy;
      if (dx * dx + dy * dy < 0.25) {
        p.currentVelocity = Offset(homeX, homeY);
        return true;
      }
      p.currentVelocity = Offset(v.dx + dx * blend, v.dy + dy * blend);
      return false;
    });
  }

  // --- Lines ---------------------------------------------------------------

  /// Fills the line pool for the painter: the lines between particles
  /// ([Particles.connectDots]) and the lines from the pointer to the
  /// particles around it (`ParticleInteraction.connectPointer`).
  void _updateLines() {
    if (widget.connectDots) {
      connectLines();
    } else {
      _activeLineCount = 0;
    }
    final interaction = widget.interaction;
    if (interaction == null || !interaction.connectPointer) return;
    final at = _pointer.position;
    if (at != null) _connectPointer(at);
  }

  /// Adds a line from every particle within the connect distance of the
  /// pointer to the pointer. They are ordinary lines, between an ordinary
  /// particle and [_pointerAnchor], so the painter styles, fades and
  /// batches them with the rest.
  void _connectPointer(Offset at) {
    final double reach = widget.connectionStyle.maxDistance;
    if (!(reach > 0) || !reach.isFinite) return;
    final double reachSquared = reach * reach;
    final anchor = _pointerAnchor..position = at;
    final particles = _storage;
    final int count = _liveCount;
    final double px = at.dx, py = at.dy;
    for (int i = 0; i < count; i++) {
      final p = particles[i];
      final double dx = p.position.dx - px, dy = p.position.dy - py;
      final double distanceSquared = dx * dx + dy * dy;
      // The particle is the origin: it lends the line its color.
      if (distanceSquared < reachSquared) {
        _addLine(p, anchor, sqrt(distanceSquared));
      }
    }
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
    final particles = _storage;
    final int count = _liveCount;
    final double threshold = widget.connectionStyle.maxDistance;
    // `!(x > 0)` also rejects NaN.
    if (count < 2 || !(threshold > 0) || !threshold.isFinite) return;
    final double thresholdSquared = threshold * threshold;

    if (count >= _gridThreshold &&
        _connectLinesWithGrid(particles, count, threshold, thresholdSquared)) {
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
    int count,
    double threshold,
    double thresholdSquared,
  ) {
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
          // Clipped to the canvas, what lies wholly outside it is never
          // seen and need not be drawn. (Unclipped, it is seen.)
          clipped: widget.clipBehavior != Clip.none,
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
                  onParticlesMoved: _particlesMoved,
                  pointer: _pointer,
                  child: interaction,
                ),
              ],
            ),
    );
  }
}

/// Gives back the images shared by every engine — the sprite sheet, the
/// pictures of text — when the platform runs short of memory. They are
/// built again when next needed.
///
/// It starts listening with the first engine and keeps listening for the
/// life of the app: the images outlive the widgets that used them, and
/// memory pressure has to reach them then too.
class _CacheWarden with WidgetsBindingObserver {
  _CacheWarden._();

  static final _CacheWarden _instance = _CacheWarden._();
  static bool _listening = false;

  static void engineStarted() {
    if (_listening) return;
    _listening = true;
    WidgetsBinding.instance.addObserver(_instance);
  }

  @override
  void didHaveMemoryPressure() => releaseParticleCaches();
}
