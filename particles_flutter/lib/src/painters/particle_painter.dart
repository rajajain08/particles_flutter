import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/rendering.dart';
import 'package:particles_flutter/src/component/particle/circular_particle.dart';
import 'package:particles_flutter/src/component/particle/confetti_particle.dart';
import 'package:particles_flutter/src/component/particle/particle.dart';
import 'package:particles_flutter/src/component/particle/rectangular_particle.dart';
import 'package:particles_flutter/src/component/particle_line.dart';
import 'package:particles_flutter/src/painters/sprite_batch.dart';
import 'package:particles_flutter/src/utils/burst_emitter.dart';

/// Paints everything a [Particles] engine owns: trails, particles, burst
/// particles and connection lines. Internal to the engine.
class ParticlePainter extends CustomPainter {
  /// Creates the engine's painter. It repaints whenever [repaint] notifies.
  ParticlePainter({
    required this.particles,
    required this.lines,
    int Function()? activeLineCount,
    this.burstEmitters = const [],
    this.batched = true,
    this.devicePixelRatio = 1,
    this.blendMode = BlendMode.srcOver,
    this.onPaint,
    super.repaint,
  }) : activeLineCount = activeLineCount ?? (() => -1);

  /// Live particle list owned by the engine; mutated in place every frame.
  final List<Particle> particles;

  /// Line pool owned by the engine; only the first [activeLineCount]() entries
  /// are valid for the current frame.
  final List<ParticleLine> lines;

  /// Returns the number of valid entries in [lines] for the current frame.
  /// A negative value means "paint every pooled line".
  final int Function() activeLineCount;

  /// Burst emitters queried at paint time — their pools are created lazily,
  /// so the particle lists cannot be captured when the painter is built.
  final List<BurstEmitter> burstEmitters;

  /// Whether runs of plain circles are drawn from the sprite sheet in one
  /// call instead of one by one.
  final bool batched;

  /// Physical pixels per logical pixel, used to pick sharp sprites.
  final double devicePixelRatio;

  /// How everything this painter draws is blended onto the canvas.
  final BlendMode blendMode;

  /// Called every time the painter is asked to paint: how the engine knows
  /// that it is on screen.
  final VoidCallback? onPaint;

  /// A run of batchable particles shorter than this is drawn one by one;
  /// small scenes look exactly as they always have.
  static const int spriteThreshold = 32;

  /// App-wide switch behind `Particles.batchingEnabled`.
  static bool batchingEnabled = true;

  static final SpriteBatch _sprites = SpriteBatch();

  static final Paint _trailPaint = Particle.sharedPaint(Paint()
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke);

  @override
  void paint(Canvas canvas, Size size) {
    // Particles have always been handed a zero size (the canvas used to be
    // unsized); keep that contract so custom shapes drawn relative to it
    // don't move.
    const legacySize = Size.zero;
    onPaint?.call();
    Particle.useBlendMode(blendMode);

    // Trails drawn first (behind particles)
    for (int i = 0; i < particles.length; i++) {
      final p = particles[i];
      if (p.trailEnabled && p.trailCount > 1) {
        _paintTrail(canvas, p, size);
      }
    }

    _paintParticles(canvas, particles, size, burst: false);

    // Render burst particles — skip expired ones (dead-slot pattern)
    for (final burst in burstEmitters) {
      _paintParticles(canvas, burst.particles, size, burst: true);
    }

    final int active = activeLineCount();
    final int count = active < 0 ? lines.length : active;
    _paintLines(canvas, count, legacySize);
    // Leave the shared paints as other painters (and custom particles
    // painted by hand) expect to find them.
    Particle.useBlendMode(BlendMode.srcOver);
  }

  /// How the engine can draw a particle without calling its `paint`.
  static const int _individually = 0;
  static const int _asCircle = 1;
  static const int _asBox = 2;
  static const int _asConfetti = 3;

  static int _kindOf(Particle p) {
    if (p is CircularParticle) {
      return p.isSpriteBatchable ? _asCircle : _individually;
    }
    if (p is ConfettiParticle) {
      return p.isSpriteBatchable ? _asConfetti : _individually;
    }
    if (p is RectangularParticle) {
      return p.isSpriteBatchable ? _asBox : _individually;
    }
    return _individually;
  }

  /// Paints [list] in order. Long runs of plain circles, rectangles and
  /// confetti go to the canvas as one batch of sprites; everything else
  /// paints itself.
  ///
  /// For a [burst] pool, expired particles are skipped and each particle's
  /// trail is drawn here too (the main list's trails were drawn earlier).
  void _paintParticles(
    Canvas canvas,
    List<Particle> list,
    Size size, {
    required bool burst,
  }) {
    const legacySize = Size.zero;
    final int count = list.length;
    final bool batching =
        batched && batchingEnabled && count >= spriteThreshold;
    int i = 0;
    while (i < count) {
      final p = list[i];
      if (burst && p.isExpired) {
        i++;
        continue;
      }
      if (!batching || _kindOf(p) == _individually) {
        if (burst && p.trailEnabled && p.trailCount > 1) {
          _paintTrail(canvas, p, size);
        }
        p.paint(canvas, legacySize);
        i++;
        continue;
      }

      // The run of batchable particles starting here.
      int end = i;
      int live = 0;
      bool onlyCircles = true;
      while (end < count) {
        final q = list[end];
        if (burst && q.isExpired) {
          end++;
          continue;
        }
        final kind = _kindOf(q);
        if (kind == _individually) break;
        if (kind != _asCircle) onlyCircles = false;
        end++;
        live++;
      }

      if (burst) {
        for (int k = i; k < end; k++) {
          final q = list[k];
          if (!q.isExpired && q.trailEnabled && q.trailCount > 1) {
            _paintTrail(canvas, q, size);
          }
        }
      }
      if (live < spriteThreshold) {
        for (int k = i; k < end; k++) {
          final q = list[k];
          if (burst && q.isExpired) continue;
          q.paint(canvas, legacySize);
        }
      } else if (onlyCircles) {
        _paintCircleRun(canvas, list, i, end, burst: burst);
      } else {
        _paintQuadRun(canvas, list, i, end, burst: burst);
      }
      i = end;
    }
  }

  /// Draws `list[from..to)` — all batchable circles — from the sprite
  /// sheet.
  void _paintCircleRun(
    Canvas canvas,
    List<Particle> list,
    int from,
    int to, {
    required bool burst,
  }) {
    final sheet = SpriteSheet.instance;
    final sprites = _sprites..blendMode = blendMode;
    final double ratio = devicePixelRatio;
    // Bigger than the biggest sprite: draw it the ordinary way, in order.
    final double maxRadius = SpriteSheet.maxDiscRadius / ratio;
    for (int k = from; k < to; k++) {
      final p = list[k] as CircularParticle;
      if (burst && p.isExpired) continue;
      final double scale = p.currentScale.abs();
      if (p.currentOpacity <= 0 || scale == 0) continue;
      final double radius = p.radius * scale;
      if (radius > maxRadius) {
        sprites.flush(canvas, sheet);
        p.paint(canvas, Size.zero);
        continue;
      }
      final position = p.position;
      final int argb = p.paintArgb;
      final double sigma = p.glowSigma;
      if (p.isSoft) {
        // A soft particle is its blur and nothing else.
        sprites.addGlow(
            sheet, position.dx, position.dy, radius, sigma * scale, argb);
        continue;
      }
      if (sigma > 0) {
        sprites.addGlow(
          sheet,
          position.dx,
          position.dy,
          radius * 1.8,
          sigma * scale,
          argb,
        );
      }
      sprites.addDisc(sheet, position.dx, position.dy, radius, argb, ratio);
    }
    sprites.flush(canvas, sheet);
  }

  static final QuadBatch _quads = QuadBatch();

  /// Draws `list[from..to)` — batchable circles, rectangles and confetti,
  /// in any mix — as textured quads.
  void _paintQuadRun(
    Canvas canvas,
    List<Particle> list,
    int from,
    int to, {
    required bool burst,
  }) {
    final sheet = SpriteSheet.instance;
    final quads = _quads..blendMode = blendMode;
    final double ratio = devicePixelRatio;
    final double maxRadius = SpriteSheet.maxDiscRadius / ratio;
    final double maxSide = SpriteSheet.maxBoxSide / ratio;
    for (int k = from; k < to; k++) {
      final p = list[k];
      if (burst && p.isExpired) continue;
      final double scale = p.currentScale.abs();
      if (p.currentOpacity <= 0 || scale == 0) continue;
      if (quads.isFull) quads.flush(canvas, sheet);
      final position = p.position;

      if (p is CircularParticle) {
        final double radius = p.radius * scale;
        if (radius > maxRadius) {
          quads.flush(canvas, sheet);
          p.paint(canvas, Size.zero);
          continue;
        }
        final int argb = p.paintArgb;
        final double sigma = p.glowSigma;
        if (p.isSoft) {
          quads.addGlow(
              sheet, position.dx, position.dy, radius, sigma * scale, argb);
          continue;
        }
        if (sigma > 0) {
          quads.addGlow(sheet, position.dx, position.dy, radius * 1.8,
              sigma * scale, argb);
        }
        quads.addDisc(sheet, position.dx, position.dy, radius, argb, ratio);
        continue;
      }

      double width, height;
      int argb = p.paintArgb;
      bool rounded = false;
      if (p is ConfettiParticle) {
        // The same picture ConfettiParticle.drawParticle paints: squashed
        // by the flip, a touch darker when it shows its back.
        final double flip = p.flip;
        width = p.width * scale;
        height = p.height * flip.abs() * scale;
        if (p.height * flip.abs() < 0.3) continue;
        if (flip < 0) argb = _darkened(argb);
        rounded = p.cornerRadius > 0;
      } else {
        final box = p as RectangularParticle;
        width = box.width.abs() * scale;
        height = box.height.abs() * scale;
      }
      if (width > maxSide || height > maxSide) {
        quads.flush(canvas, sheet);
        p.paint(canvas, Size.zero);
        continue;
      }
      final double angle = p.rotation;
      quads.addBox(
        sheet,
        position.dx,
        position.dy,
        width,
        height,
        angle == 0 ? 1 : math.cos(angle),
        angle == 0 ? 0 : math.sin(angle),
        argb,
        ratio,
        rounded: rounded,
      );
    }
    quads.flush(canvas, sheet);
  }

  /// [argb] with its color channels at 78%: the back of a piece of paper.
  static int _darkened(int argb) {
    final r = ((argb >> 16) & 0xFF) * 78 ~/ 100;
    final g = ((argb >> 8) & 0xFF) * 78 ~/ 100;
    final b = (argb & 0xFF) * 78 ~/ 100;
    return (argb & 0xFF000000) | (r << 16) | (g << 8) | b;
  }

  /// Fewer lines than this are simply drawn one by one.
  static const int _batchThreshold = 24;

  /// Number of opacity steps used when batching distance-faded lines.
  static const int _fadeSteps = 16;

  static final Paint _batchPaint = Particle.sharedPaint();
  static final Int32List _bucketStart = Int32List(_fadeSteps + 1);
  static Float32List _segments = Float32List(0);

  void _paintLines(Canvas canvas, int count, Size size) {
    if (count == 0) return;
    if (count >= _batchThreshold) {
      final style = lines[0].style;
      // Lines can be batched when they all share one color: either the
      // style names it, or every line borrows the same particle color.
      Color? shared = style.color;
      if (shared == null) {
        shared = lines[0].endpointColor;
        for (int i = 1; i < count; i++) {
          if (lines[i].endpointColor != shared) {
            shared = null;
            break;
          }
        }
      }
      if (shared != null) {
        _paintLinesBatched(canvas, count, style, shared);
        return;
      }
    }
    for (int i = 0; i < count; i++) {
      lines[i].paint(canvas, size);
    }
  }

  /// Draws [count] same-colored lines in at most [_fadeSteps] draw calls
  /// instead of one call per line: lines are grouped by how faded they are
  /// and each group goes to the canvas as a single list of segments.
  void _paintLinesBatched(
    Canvas canvas,
    int count,
    ConnectionStyle style,
    Color color,
  ) {
    final bool fade = style.distanceFade;
    final int steps = fade ? _fadeSteps : 1;
    final double maxDistance = style.maxDistance;
    if (_segments.length < count * 4) {
      _segments = Float32List(count * 4);
    }
    final segments = _segments;
    final start = _bucketStart..fillRange(0, steps + 1, 0);

    int bucketOf(ParticleLine line) {
      if (!fade) return 0;
      final f = 1 - line.length / maxDistance;
      final b = (f * steps).floor();
      return b < 0 ? 0 : (b >= steps ? steps - 1 : b);
    }

    // Counting sort of the lines by fade step.
    for (int i = 0; i < count; i++) {
      start[bucketOf(lines[i]) + 1]++;
    }
    for (int b = 0; b < steps; b++) {
      start[b + 1] += start[b];
    }
    // start[b + 1] is the end of bucket b; fill each bucket back to front,
    // which leaves start[b + 1] at the START of bucket b.
    for (int i = 0; i < count; i++) {
      final line = lines[i];
      final int slot = --start[bucketOf(line) + 1];
      final a = line.origin.position, z = line.destination.position;
      final int at = slot * 4;
      segments[at] = a.dx;
      segments[at + 1] = a.dy;
      segments[at + 2] = z.dx;
      segments[at + 3] = z.dy;
    }

    final paint = _batchPaint..strokeWidth = style.strokeWidth;
    for (int b = 0; b < steps; b++) {
      final int from = start[b + 1];
      final int to = b + 1 < steps ? start[b + 2] : count;
      if (from == to) continue;
      // Each step is drawn at the opacity of its middle.
      final double opacity = fade ? (b + 0.5) / steps : 1.0;
      paint.color = color.withValues(alpha: color.a * opacity);
      canvas.drawRawPoints(
        PointMode.lines,
        Float32List.sublistView(segments, from * 4, to * 4),
        paint,
      );
    }
  }

  void _paintTrail(Canvas canvas, Particle p, Size size) {
    final int count = p.trailCount;
    final Color baseColor = p.paintColor;
    if (baseColor.a <= 0) return;
    final double width = p.trailWidth;
    // A particle that wraps around jumps a whole canvas width or height in
    // one step; that segment must not be drawn. Anything shorter than half
    // the canvas is real movement, however fast (40 px is the floor for a
    // tiny or unsized canvas).
    final double half = size.shortestSide / 2;
    final double maxSegmentLength = half.isFinite && half > 40 ? half : 40;
    final double maxSegmentLengthSq = maxSegmentLength * maxSegmentLength;

    var a = p.trailPositionAt(0);
    for (int i = 0; i < count - 1; i++) {
      final b = p.trailPositionAt(i + 1);
      final dx = b.dx - a.dx;
      final dy = b.dy - a.dy;
      // Skip segments caused by wrap-around boundary teleports
      if (dx * dx + dy * dy <= maxSegmentLengthSq) {
        if (p.trailFade) {
          final double fraction = (i + 1) / count;
          _trailPaint.color =
              baseColor.withValues(alpha: fraction * baseColor.a);
          final double w = fraction * width;
          _trailPaint.strokeWidth = w < 0.5 ? 0.5 : w;
        } else {
          _trailPaint.color = baseColor;
          _trailPaint.strokeWidth = width * (2 / 3);
        }
        canvas.drawLine(a, b, _trailPaint);
      }
      a = b;
    }

    // Join the trail to the particle itself: positions are recorded before
    // each move, so the newest one is a step behind.
    final head = p.position;
    final dx = head.dx - a.dx;
    final dy = head.dy - a.dy;
    final gapSq = dx * dx + dy * dy;
    if (gapSq > 0 && gapSq <= maxSegmentLengthSq) {
      _trailPaint.color = baseColor;
      _trailPaint.strokeWidth = p.trailFade ? width : width * (2 / 3);
      canvas.drawLine(a, head, _trailPaint);
    }
  }

  /// The particle layer is decorative: never claim pointer events, so
  /// widgets underneath a full-screen [Particles] stay tappable.
  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(ParticlePainter oldDelegate) => true;
}
