import 'dart:ui';

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart' show protected;
import 'package:meta/meta.dart' show internal;

/// Fixed-size ring buffer of a particle's most recent positions.
class _TrailBuffer {
  _TrailBuffer(int length) : _positions = List.filled(length, Offset.zero);

  final List<Offset> _positions;
  int _head = 0;
  int _count = 0;

  void push(Offset pos) {
    _positions[_head] = pos;
    _head = (_head + 1) % _positions.length;
    if (_count < _positions.length) _count++;
  }

  Offset operator [](int i) =>
      _positions[(_head - _count + i) % _positions.length];

  int get count => _count;

  void clear() {
    _head = 0;
    _count = 0;
  }
}

/// A single particle animated by the [Particles] engine.
///
/// `Particle` is abstract: use one of the built-in shapes
/// ([CircularParticle], [RectangularParticle], [RoundRectangularParticle],
/// [TriangularParticle], [OvoidalParticle], [ImageParticle], [PathParticle],
/// [TextParticle], [ConfettiParticle]) or subclass it and implement
/// [drawParticle] to draw anything you like.
///
/// Every particle has a [color] and an initial [velocity] (pixels per
/// second). Everything else is optional:
///
/// * [startPosition] pins the spawn point (otherwise the engine picks a
///   random one).
/// * [rotationSpeed] spins the particle (radians per second).
/// * [lifetime] gives the particle a finite life in seconds. Once it has a
///   lifetime it can animate over it: [endColor] / [colorGradient],
///   [startScale] → [endScale], [startOpacity] → [endOpacity], each with
///   its own [Curve].
/// * [trailEnabled] draws a motion trail of the last [trailLength] positions.
///
/// ```dart
/// CircularParticle(
///   radius: 4,
///   color: Colors.amber,
///   velocity: const Offset(0, -60),   // px per second, up
///   lifetime: 2,                      // seconds
///   endScale: 0,                      // shrink away
///   endOpacity: 0,                    // and fade out
/// )
/// ```
///
/// ## Custom shapes
///
/// The canvas is already translated to the particle's [position], rotated by
/// [rotation] and scaled by [currentScale] when [drawParticle] runs, so draw
/// around the origin:
///
/// ```dart
/// class RingParticle extends Particle {
///   RingParticle({required super.color, required super.velocity});
///
///   @override
///   void drawParticle(Canvas canvas, Size size) {
///     canvas.drawCircle(
///       Offset.zero,
///       10,
///       Paint()
///         ..color = paintColor
///         ..style = PaintingStyle.stroke,
///     );
///   }
/// }
/// ```
abstract class Particle {
  /// Creates a particle. See the class documentation for what each group of
  /// parameters does.
  Particle({
    required this.color,
    required this.velocity,
    this.rotationSpeed = 0,
    this.alignToVelocity = false,
    this.target,
    Offset? startPosition,
    // Lifetime
    this.lifetime,
    // Color over lifetime
    this.endColor,
    this.colorGradient,
    this.colorCurve = Curves.linear,
    // Scale over lifetime
    this.startScale = 1.0,
    this.endScale,
    this.scaleCurve = Curves.linear,
    // Opacity over lifetime
    this.startOpacity = 1.0,
    this.endOpacity,
    this.opacityCurve = Curves.linear,
    // Trails
    this.trailEnabled = false,
    this.trailLength = 10,
    this.trailFade = true,
    this.trailWidth = 3.0,
  })  : assert(!trailEnabled || trailLength > 0,
            'trailLength must be at least 1 when trails are enabled'),
        _currentColor = color,
        _currentScale = startScale,
        _currentOpacity = startOpacity,
        _trail = trailEnabled ? _TrailBuffer(trailLength) : null,
        position = startPosition ?? Offset.zero,
        currentVelocity = velocity,
        hasExplicitStartPosition = startPosition != null;

  /// Whether a `startPosition` was explicitly provided at construction.
  ///
  /// The engine uses this to decide whether it may randomize this
  /// particle's initial position (no explicit start) or must leave it where
  /// the caller placed it (explicit start, e.g. text/image particle shapes).
  final bool hasExplicitStartPosition;

  /// Whether an engine has taken this particle in: given it a place, or
  /// found it with one. What tells a particle that has just been put into
  /// a running list from the ones that were there.
  @internal
  bool hasBeenPlaced = false;

  /// Base color of the particle.
  ///
  /// With a [lifetime], [endColor] or [colorGradient] animate away from this
  /// color and [startOpacity]/[endOpacity] multiply its alpha.
  final Color color;

  /// Initial velocity in logical pixels per second.
  ///
  /// Positive `dx` moves right, positive `dy` moves down. The live velocity
  /// (after physics, bounces, …) is [currentVelocity].
  final Offset velocity;

  /// Rotation speed in radians per second. Negative spins counter-clockwise.
  final double rotationSpeed;

  /// Width and height of the particle's body at scale 1, in logical pixels,
  /// centered on [position]; [Size.zero] when it is not known.
  ///
  /// With `BoundType.bounce` a particle turns around when its side, not its
  /// middle, reaches an edge of the canvas, and this is how the engine
  /// knows where the side is (rotation is not taken into account). The
  /// built-in shapes report their size. Override it in a shape of your own
  /// that should bounce on its edge; without it, it bounces on its middle.
  Size get bodySize => Size.zero;

  /// The size of the smallest box centered on the origin that holds
  /// [path]: the [bodySize] of a shape drawn from a path.
  @internal
  static Size sizeAround(Path path) {
    final box = path.getBounds();
    final halfWidth = box.left.abs() > box.right.abs() ? box.left : box.right;
    final halfHeight = box.top.abs() > box.bottom.abs() ? box.top : box.bottom;
    return Size(halfWidth.abs() * 2, halfHeight.abs() * 2);
  }

  /// Whether the particle keeps turning to face the way it is moving: its
  /// top (the tip of a triangle, the short end of a tall rectangle) points
  /// along its velocity. Rain streaks, comets, arrows, birds and fish want
  /// this. It takes the place of [rotationSpeed], which such a particle
  /// ignores; standing still, it keeps the heading it had.
  final bool alignToVelocity;

  /// A point this particle is drawn to, or `null` (the default) for none.
  ///
  /// It only has an effect together with `ParticlePhysics.spring`, which
  /// pulls every particle that has a target toward it like a damped spring
  /// — the particle settles there and returns when something knocks it
  /// away. Give each particle a point of a letter, a logo or a grid, and
  /// the particles assemble into it; assign new targets and they morph.
  ///
  /// ```dart
  /// for (var i = 0; i < particles.length; i++) {
  ///   particles[i].target = points[i]; // e.g. from ParticleShapeSampler
  /// }
  /// ```
  Offset? target;

  // --- Lifetime ---

  /// Seconds the particle lives before it expires. `null` means it lives
  /// forever.
  ///
  /// When a particle expires the engine calls `Particles.onParticleExpired`,
  /// then respawns it (at its emitter, or at a random position) so the scene
  /// keeps its particle count. Particles fired by a [BurstEmitter] are not
  /// respawned — they simply disappear.
  final double? lifetime;

  // --- Color over lifetime ---

  /// Color the particle fades to by the end of its [lifetime].
  ///
  /// Ignored when [colorGradient] has two or more colors.
  final Color? endColor;

  /// Colors the particle moves through, evenly spaced, over its [lifetime].
  ///
  /// Takes precedence over [endColor]. Needs at least two colors.
  final List<Color>? colorGradient;

  /// Easing applied to the color animation. Defaults to [Curves.linear].
  final Curve colorCurve;

  // --- Scale over lifetime ---

  /// Scale factor at birth. `1.0` is the shape's natural size.
  final double startScale;

  /// Scale factor at the end of the [lifetime]. `null` keeps [startScale].
  final double? endScale;

  /// Easing applied to the scale animation. Defaults to [Curves.linear].
  final Curve scaleCurve;

  // --- Opacity over lifetime ---

  /// Opacity at birth, from `0.0` (invisible) to `1.0` (the color's own
  /// alpha).
  final double startOpacity;

  /// Opacity at the end of the [lifetime]. `null` keeps [startOpacity].
  ///
  /// Setting both [startOpacity] and [endOpacity] to `0.0` gives a
  /// "triangle" fade: the particle fades in, peaks at mid-life and fades
  /// back out, so it never pops in or out.
  final double? endOpacity;

  /// Easing applied to the opacity animation. Defaults to [Curves.linear].
  final Curve opacityCurve;

  // --- Trails ---

  /// Whether to draw a motion trail behind the particle.
  final bool trailEnabled;

  /// Number of past positions kept for the trail. Longer is smoother and
  /// costs more to draw.
  final int trailLength;

  /// Whether older trail segments fade out and thin down.
  final bool trailFade;

  /// Width of the trail at the particle, in logical pixels. With
  /// [trailFade] the trail tapers from this width down to a hairline;
  /// without it the whole trail is drawn at two thirds of this width.
  final double trailWidth;

  // --- Runtime state ---

  Color _currentColor;
  double _currentScale;
  double _currentOpacity;
  final _TrailBuffer? _trail;

  /// Seconds since the particle was (re)spawned.
  double age = 0.0;

  /// Sets [age]. Same as assigning [age]; kept for backwards compatibility.
  set updateAge(double value) => age = value;

  /// Current color after color-over-lifetime, before opacity is applied.
  Color get currentColor => _currentColor;

  /// Sets [currentColor]. The engine overwrites it every frame while the
  /// particle has a [lifetime] and an [endColor] or [colorGradient].
  set updateCurrentColor(Color value) => _currentColor = value;

  /// Current scale factor after scale-over-lifetime.
  double get currentScale => _currentScale;

  /// Sets [currentScale]. The engine overwrites it every frame while the
  /// particle has a [lifetime] and an [endScale].
  set updateCurrentScale(double value) => _currentScale = value;

  /// Current opacity (0–1) after opacity-over-lifetime.
  double get currentOpacity => _currentOpacity;

  /// Sets [currentOpacity]. The engine overwrites it every frame while the
  /// particle has a [lifetime] and an [endOpacity].
  set updateCurrentOpacity(double value) => _currentOpacity = value;

  /// Records [pos] in the trail buffer. No-op unless [trailEnabled].
  void pushTrailPosition(Offset pos) => _trail?.push(pos);

  /// Number of positions currently stored in the trail.
  int get trailCount => _trail?.count ?? 0;

  /// Trail position [i], oldest first. Only valid for `i < trailCount`.
  Offset trailPositionAt(int i) => _trail![i];

  /// Forgets the recorded trail. The engine calls this when it moves the
  /// particle somewhere unrelated (a respawn), so the trail does not draw a
  /// line across the canvas.
  void clearTrail() => _trail?.clear();

  /// Resets lifetime-driven runtime state (color/scale/opacity/trail) back to
  /// start values. Used when a pooled particle slot is reused for a new burst.
  void resetLifetimeState() {
    _currentColor = color;
    _currentScale = startScale;
    _currentOpacity = startOpacity;
    _trail?.clear();
  }

  /// The color to paint with right now: [currentColor] with its alpha
  /// multiplied by [currentOpacity].
  Color get paintColor => _currentOpacity >= 1.0
      ? _currentColor
      : _currentColor.withValues(
          alpha: _currentColor.a * (_currentOpacity < 0 ? 0 : _currentOpacity));

  /// [paintColor] packed as 32-bit ARGB, for the engine's batched drawing.
  /// The packed color is sRGB, whatever color space [currentColor] is in.
  ///
  /// It is asked for every frame and most particles never change color, so
  /// the last answer is kept with what it was computed from.
  @internal
  int get paintArgb {
    final c = _currentColor;
    final o = _currentOpacity;
    if (identical(c, _packedColor) && o == _packedOpacity) return _packed;
    final a = o >= 1.0 ? c.a : (o <= 0 ? 0.0 : c.a * o);
    final argb = (_channel(a) << 24) | rgbOf(c);
    _packedColor = c;
    _packedOpacity = o;
    return _packed = argb;
  }

  Color? _packedColor;
  double _packedOpacity = 0;
  int _packed = 0;

  /// The alpha of [paintColor], from `0.0` to `1.0`, without building the
  /// color.
  @internal
  double get paintAlpha {
    final o = _currentOpacity;
    final a = _currentColor.a;
    return o >= 1.0 ? a : (o <= 0 ? 0.0 : a * o);
  }

  // `!(x > 0)` is also true for NaN, which has no integer to turn into.
  static int _channel(double value) =>
      !(value > 0) ? 0 : (value >= 1 ? 255 : (value * 255.0 + 0.5).toInt());

  /// The red, green and blue of [color] as `0xRRGGBB`, in sRGB.
  ///
  /// A batch has no color space to give its colors: they are taken for
  /// sRGB. A color in another space (Display P3) is therefore converted
  /// the way the canvas converts the color of a paint, and what sRGB
  /// cannot show is clamped. (To extended sRGB, which keeps what lies
  /// outside the gamut for [_channel] to clamp; converting straight to
  /// sRGB clamps the components without converting them.)
  @internal
  static int rgbOf(Color color) {
    final c = color.colorSpace == ColorSpace.sRGB
        ? color
        : color.withValues(colorSpace: ColorSpace.extendedSRGB);
    return (_channel(c.r) << 16) | (_channel(c.g) << 8) | _channel(c.b);
  }

  /// How far through its [lifetime] the particle is, from `0.0` to `1.0`.
  /// Always `0.0` for particles without a lifetime.
  double get lifetimeProgress => (lifetime == null || lifetime! <= 0)
      ? 0.0
      : (age / lifetime!).clamp(0.0, 1.0);

  /// Whether the particle has outlived its [lifetime].
  bool get isExpired => lifetime != null && age >= lifetime!;

  /// Current position in the engine's coordinate space (logical pixels,
  /// origin at the top-left of the [Particles] widget).
  Offset position;

  /// Sets [position]. Same as assigning [position]; kept for backwards
  /// compatibility.
  set updatePosition(Offset newPosition) => position = newPosition;

  /// Current velocity in pixels per second, after physics and bounces.
  /// Starts out equal to [velocity].
  Offset currentVelocity;

  /// Sets [currentVelocity]. Same as assigning [currentVelocity]; kept for
  /// backwards compatibility.
  set updateVelocity(Offset newVelocity) => currentVelocity = newVelocity;

  /// Current rotation in radians.
  double rotation = 0;

  /// Sets [rotation]. Same as assigning [rotation]; kept for backwards
  /// compatibility.
  set updateRotation(double newRotation) => rotation = newRotation;

  static final Paint _sharedFillPaint = sharedPaint();

  static final List<Paint> _sharedPaints = [];
  static BlendMode _blendMode = BlendMode.srcOver;

  /// Creates (or adopts) a paint that the engine keeps in step with
  /// `Particles.blendMode`. The built-in shapes draw with paints made here.
  @internal
  static Paint sharedPaint([Paint? paint]) {
    final shared = paint ?? Paint();
    shared.blendMode = _blendMode;
    _sharedPaints.add(shared);
    return shared;
  }

  /// Makes every shared paint blend with [mode]. The painter calls this
  /// before it draws a frame.
  @internal
  static void useBlendMode(BlendMode mode) {
    if (mode == _blendMode) return;
    _blendMode = mode;
    for (final paint in _sharedPaints) {
      paint.blendMode = mode;
    }
  }

  /// A fill [Paint] already set to [paintColor].
  ///
  /// The instance is shared by every particle to avoid allocating a paint
  /// per particle per frame, so use it immediately and do not change
  /// anything but its color.
  @protected
  Paint get fillPaint => _sharedFillPaint..color = paintColor;

  /// Paints the particle: positions, rotates and scales the canvas, then
  /// calls [drawParticle].
  ///
  /// [size] is a legacy parameter and is always [Size.zero].
  void paint(Canvas canvas, Size size) {
    if (_currentOpacity <= 0 || _currentScale == 0) return;
    canvas.save();
    rotate(canvas, size.width / 2, size.height / 2);
    if (_currentScale != 1.0) {
      canvas.scale(_currentScale);
    }
    drawParticle(canvas, size);
    canvas.restore();
  }

  /// Moves the canvas origin to [position] and applies [rotation].
  ///
  /// [cx] and [cy] are unused legacy parameters.
  void rotate(Canvas canvas, double cx, double cy) {
    canvas.translate(position.dx, position.dy);
    if (rotation != 0) canvas.rotate(rotation);
  }

  /// Draws the particle's shape centered on the canvas origin.
  ///
  /// The canvas has already been translated to [position], rotated by
  /// [rotation] and scaled by [currentScale]. Paint with [paintColor] (or
  /// [fillPaint]) so color, fade and opacity animations apply.
  ///
  /// [size] is a legacy parameter and is always [Size.zero].
  void drawParticle(Canvas canvas, Size size);
}
