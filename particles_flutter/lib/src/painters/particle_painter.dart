import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui show Image;
import 'dart:ui' show PointMode;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/rendering.dart';
import 'package:particles_flutter/src/component/particle/circular_particle.dart';
import 'package:particles_flutter/src/component/particle/confetti_particle.dart';
import 'package:particles_flutter/src/component/particle/image_particle.dart';
import 'package:particles_flutter/src/component/particle/particle.dart';
import 'package:particles_flutter/src/component/particle/rectangular_particle.dart';
import 'package:particles_flutter/src/component/particle/text_particle.dart';
import 'package:particles_flutter/src/component/particle_line.dart';
import 'package:particles_flutter/src/painters/image_atlas.dart';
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
    this.clipped = false,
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

  /// Whether long runs of simple particles (plain circles, rectangles,
  /// confetti, images and text) and the lines of a network go to the
  /// canvas in a few big draw calls instead of one by one.
  ///
  /// Without it every particle paints itself. Lines are stroked one by
  /// one, except that 24 or more lines of one color are still handed over
  /// in groups — one `drawRawPoints` call per step of their fade, sixteen
  /// at most — as they were before there were batches (see
  /// [_paintLinesBatched]).
  final bool batched;

  /// Whether whatever is drawn outside the canvas is clipped away
  /// (`Particles.clipBehavior` is not `Clip.none`). Batched particles and
  /// lines that lie wholly outside the canvas are then left out of their
  /// batch: nobody could see them. Without a clip they can show beside the
  /// widget, so everything is drawn.
  final bool clipped;

  /// Physical pixels per logical pixel, used to pick sharp sprites.
  final double devicePixelRatio;

  /// How everything this painter draws is blended onto the canvas.
  ///
  /// Under a mode that does something where the source is transparent
  /// (`clear`, `src`, `srcIn`, `dstIn`, `srcOut`, `dstATop`, `modulate`)
  /// nothing is batched: see [_batchesUnder].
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

  /// Whether this paint leaves out what lies outside the canvas, and the
  /// right and bottom edge of the canvas (its left and top are zero).
  bool _culling = false;
  double _right = 0, _bottom = 0;

  /// Whether a batch looks like the particles drawn one by one under
  /// [mode].
  ///
  /// A sprite is a whole quad whose shape is in its alpha, where a circle
  /// or a rectangle drawn on its own touches only the pixels it covers.
  /// That is the same picture as long as a transparent pixel leaves the
  /// canvas as it was, which most blend modes see to. These do not: they
  /// erase, or replace, what lies under the transparent corners of every
  /// sprite.
  static bool _batchesUnder(BlendMode mode) => !(mode == BlendMode.clear ||
      mode == BlendMode.src ||
      mode == BlendMode.srcIn ||
      mode == BlendMode.dstIn ||
      mode == BlendMode.srcOut ||
      mode == BlendMode.dstATop ||
      mode == BlendMode.modulate);

  late final bool _blendBatches = _batchesUnder(blendMode);

  /// Whether this paint batches at all: asked for, not switched off, and
  /// the same picture under [blendMode].
  bool _batching = false;

  @override
  void paint(Canvas canvas, Size size) {
    // Particles have always been handed a zero size (the canvas used to be
    // unsized); keep that contract so custom shapes drawn relative to it
    // don't move.
    const legacySize = Size.zero;
    onPaint?.call();
    _paintStamp++;
    _culling = clipped && size.isFinite && !size.isEmpty;
    _right = size.width;
    _bottom = size.height;
    _batching = batched && batchingEnabled && _blendBatches;
    // Every painter fills the same batches. One whose paint ended in an
    // exception (thrown by a particle of the user's own, say) may have
    // left something in them, and that must not turn up in this picture.
    _sprites.length = 0;
    _quads.clear();
    _lineQuads.length = 0;
    TextParticle.paintBegins();
    Particle.useBlendMode(blendMode);
    try {
      // Trails drawn first (behind particles)
      for (int i = 0; i < particles.length; i++) {
        final p = particles[i];
        if (p.trailEnabled && p.trailCount > 1) {
          _paintTrail(canvas, p, size);
        }
      }

      _paintParticles(canvas, particles, size, particles, burst: false);

      // Render burst particles — skip expired ones (dead-slot pattern)
      for (final burst in burstEmitters) {
        _paintParticles(canvas, burst.particles, size, burst, burst: true);
      }

      final int active = activeLineCount();
      final int count = active < 0 ? lines.length : active;
      _paintLines(canvas, count, legacySize);
    } finally {
      // Leave the shared paints as other painters (and custom particles
      // painted by hand) expect to find them, whatever happened.
      Particle.useBlendMode(BlendMode.srcOver);
    }
  }

  /// Counts calls of [paint]: how an [ImageAtlas] tells the images this
  /// paint draws from those it no longer needs.
  static int _paintStamp = 0;

  /// How the engine can draw a particle without calling its `paint`.
  static const int _individually = 0;
  static const int _asCircle = 1;
  static const int _asBox = 2;
  static const int _asConfetti = 3;

  /// An image or a piece of text: drawn from an [ImageAtlas], so it cannot
  /// share a batch with the kinds above, which come from the sprite sheet.
  static const int _asImage = 4;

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
    if (p is TextParticle) {
      return p.isSpriteBatchable ? _asImage : _individually;
    }
    if (p is ImageParticle) {
      return p.isSpriteBatchable ? _asImage : _individually;
    }
    return _individually;
  }

  /// Paints [list] in order. Long runs of plain circles, rectangles and
  /// confetti go to the canvas as one batch of sprites, long runs of
  /// images and text as one batch of quads; everything else paints itself.
  ///
  /// For a [burst] pool, expired particles are skipped and each particle's
  /// trail is drawn here too (the main list's trails were drawn earlier).
  /// One by one, a burst particle's trail lies under that particle and
  /// over the ones before it. In a batch the particles reach the canvas
  /// together, when the batch is full or the run ends, and their trails
  /// before that, as the run is walked: all the trails of a run lie under
  /// all its particles. That is on purpose — a trail between two sprites
  /// would cut every batch in two — and it is how the main list has always
  /// been drawn.
  ///
  /// [owner] is what the list belongs to for as long as it is drawn — the
  /// engine's own list, or a burst emitter (whose list can be a new object
  /// every frame): the image atlas is kept with it.
  void _paintParticles(
    Canvas canvas,
    List<Particle> list,
    Size size,
    Object owner, {
    required bool burst,
  }) {
    const legacySize = Size.zero;
    final int count = list.length;
    final bool batching = _batching && count >= spriteThreshold;
    int i = 0;
    while (i < count) {
      final p = list[i];
      if (burst && p.isExpired) {
        i++;
        continue;
      }
      final int first = batching ? _kindOf(p) : _individually;
      if (first == _individually) {
        if (burst && p.trailEnabled && p.trailCount > 1) {
          _paintTrail(canvas, p, size);
        }
        p.paint(canvas, legacySize);
        i++;
        continue;
      }

      // Does a run long enough to batch start here? Looking that far ahead
      // (and no further: a second pass over tens of thousands of particles
      // costs as much as drawing them) settles it.
      final bool images = first == _asImage;
      int end = i;
      int live = 0;
      bool onlyCircles = true;
      while (end < count && live < spriteThreshold) {
        final q = list[end];
        if (burst && q.isExpired) {
          end++;
          continue;
        }
        final kind = _kindOf(q);
        if (kind == _individually || (kind == _asImage) != images) break;
        if (kind != _asCircle) onlyCircles = false;
        end++;
        live++;
      }

      if (live < spriteThreshold) {
        // Too short a run: one by one, as it always was.
        if (burst) {
          for (int k = i; k < end; k++) {
            final q = list[k];
            if (!q.isExpired && q.trailEnabled && q.trailCount > 1) {
              _paintTrail(canvas, q, size);
            }
          }
        }
        for (int k = i; k < end; k++) {
          final q = list[k];
          if (burst && q.isExpired) continue;
          q.paint(canvas, legacySize);
        }
        i = end;
      } else if (images) {
        i = _paintImageRun(canvas, list, i, size, owner, burst: burst);
      } else {
        i = _paintSpriteRun(
          canvas,
          list,
          i,
          size,
          burst: burst,
          asQuads: !onlyCircles,
        );
      }
    }
  }

  static final QuadBatch _quads = QuadBatch();

  /// Draws the run of batchable circles, rectangles and confetti that
  /// starts at `list[from]` from the sprite sheet, and returns where it
  /// ends: the index of the first particle that is not one of them.
  ///
  /// Circles are stamped with `drawRawAtlas`. From the first rectangle or
  /// piece of confetti on — from the start, if [asQuads] — everything is a
  /// textured quad instead: those can be any width, height and angle.
  int _paintSpriteRun(
    Canvas canvas,
    List<Particle> list,
    int from,
    Size size, {
    required bool burst,
    required bool asQuads,
  }) {
    final sheet = SpriteSheet.instance;
    final sprites = _sprites..blendMode = blendMode;
    final quads = _quads..blendMode = blendMode;
    final double ratio = devicePixelRatio;
    // Bigger than the biggest sprite: drawn the ordinary way, in order.
    final double maxRadius = SpriteSheet.maxDiscRadius / ratio;
    final double maxSide = SpriteSheet.maxBoxSide / ratio;
    final bool culling = _culling;
    final double right = _right, bottom = _bottom;
    // A disc sprite reaches this far past the disc it shows (its soft
    // edge and its transparent border, at most three sheet pixels).
    final double discMargin = ratio >= 1 ? 3 : 3 / ratio;
    bool quadding = asQuads;
    final int count = list.length;

    // Plain discs — the bulk of most scenes, tens of thousands in a big
    // one — are written straight into the sprite batch's buffers: a call
    // per particle would cost as much as the rest of this loop. There is
    // always room for a disc for everything that is left of the list.
    sprites.reserve(count - from);
    var transforms = sprites.transforms;
    var rects = sprites.rects;
    var colors = sprites.colors;
    final discRects = sheet.discRects;
    final discHalf = sheet.discHalf;
    final discScale = SpriteSheet.discScale;
    int n = sprites.length;

    int k = from;
    for (; k < count; k++) {
      final p = list[k];
      if (burst && p.isExpired) continue;

      if (p is CircularParticle) {
        if (!p.isSpriteBatchable) break;
        if (burst && p.trailEnabled && p.trailCount > 1) {
          // Under every sprite of this run: see _paintParticles.
          _paintTrail(canvas, p, size);
        }
        if (p.currentOpacity <= 0) continue;
        final double scale = p.currentScale.abs();
        final double radius = p.radius * scale;
        // Nothing to draw without a size: a scale or a radius of zero, a
        // negative radius, or one that is not a number. (A halo around
        // nothing has no blur ratio to pick a sprite by, either.)
        if (!(radius > 0)) continue;
        if (radius > maxRadius) {
          sprites
            ..length = n
            ..flush(canvas, sheet);
          n = 0;
          quads.flush(canvas, sheet);
          p.paint(canvas, Size.zero);
          continue;
        }
        final position = p.position;
        final double x = position.dx, y = position.dy;
        // A sprite at a position that is not a finite number (or is one
        // only as a double) is not drawn, and neither are the ones after
        // it in the same call: leave it out.
        if (!(x * x + y * y < farthestSquared)) continue;
        final double sigma = p.glowSigma * scale;
        if (culling) {
          // No less than what the sprites cover: see SpriteSheet for the
          // size of a halo (its disc is 1.8 radii, its blur is cut off
          // after three sigmas, and the sprite adds a border).
          final double reach = sigma > 0
              ? radius * 3.7 + sigma * 3.3 + discMargin
              : radius + discMargin;
          if (x + reach < 0 ||
              x - reach > right ||
              y + reach < 0 ||
              y - reach > bottom) {
            continue;
          }
        }
        final int argb = p.paintArgb;
        if (quadding) {
          if (quads.isFull) quads.flush(canvas, sheet);
          if (p.isSoft) {
            quads.addGlow(sheet, x, y, radius, sigma, argb);
            continue;
          }
          if (sigma > 0) quads.addGlow(sheet, x, y, radius * 1.8, sigma, argb);
          quads.addDisc(sheet, x, y, radius, argb, ratio);
          continue;
        }
        if (sigma > 0 || p.isSoft) {
          // A halo is one sprite more than was counted on.
          sprites
            ..length = n
            ..reserve(count - k + 1);
          transforms = sprites.transforms;
          rects = sprites.rects;
          colors = sprites.colors;
          if (p.isSoft) {
            // A soft particle is its blur and nothing else.
            sprites.addGlow(sheet, x, y, radius, sigma, argb);
            n++;
            continue;
          }
          sprites.addGlow(sheet, x, y, radius * 1.8, sigma, argb);
          n++;
        }
        // SpriteBatch.addDisc, written out.
        final int level = SpriteSheet.discLevelFor(radius * ratio);
        final double half = radius * discHalf[level];
        final int source = level << 2, at = n << 2;
        rects[at] = discRects[source];
        rects[at + 1] = discRects[source + 1];
        rects[at + 2] = discRects[source + 2];
        rects[at + 3] = discRects[source + 3];
        transforms[at] = radius * discScale[level];
        transforms[at + 1] = 0;
        transforms[at + 2] = x - half;
        transforms[at + 3] = y - half;
        colors[n] = argb;
        n++;
        continue;
      }

      double width, height;
      bool rounded = false;
      bool back = false;
      if (p is ConfettiParticle) {
        if (!p.isSpriteBatchable) break;
      } else if (p is RectangularParticle) {
        if (!p.isSpriteBatchable) break;
      } else {
        break;
      }
      if (!quadding) {
        // What came before stays what it is; from here on, quads.
        sprites
          ..length = n
          ..flush(canvas, sheet);
        n = 0;
        quadding = true;
      }
      if (burst && p.trailEnabled && p.trailCount > 1) {
        // Under every quad of this run: see _paintParticles.
        _paintTrail(canvas, p, size);
      }
      final double scale = p.currentScale.abs();
      if (p.currentOpacity <= 0 || scale == 0) continue;
      if (p is ConfettiParticle) {
        // The same picture ConfettiParticle.drawParticle paints: squashed
        // by the flip, a touch darker when it shows its back.
        final double flip = p.flip;
        final double shown = p.height * flip.abs();
        if (shown < 0.3) continue;
        width = p.width * scale;
        height = shown * scale;
        back = flip < 0;
        rounded = p.hasRoundedSprite;
      } else {
        final box = p as RectangularParticle;
        width = box.width.abs() * scale;
        height = box.height.abs() * scale;
      }
      // No width or no height: nothing to draw.
      if (!(width != 0 && height > 0)) continue;
      if (width > maxSide || height > maxSide) {
        quads.flush(canvas, sheet);
        p.paint(canvas, Size.zero);
        continue;
      }
      final position = p.position;
      final double x = position.dx, y = position.dy;
      if (culling) {
        // However it is turned, the quad (the box and the border of its
        // sprite, a quarter of the box at most) stays within this.
        final double reach = (width.abs() + height) * 0.625;
        if (x + reach < 0 ||
            x - reach > right ||
            y + reach < 0 ||
            y - reach > bottom) {
          continue;
        }
      }
      if (quads.isFull) quads.flush(canvas, sheet);
      final int argb = p.paintArgb;
      final double angle = p.rotation;
      quads.addBox(
        sheet,
        x,
        y,
        width,
        height,
        angle == 0 ? 1 : math.cos(angle),
        angle == 0 ? 0 : math.sin(angle),
        back ? _darkened(argb) : argb,
        ratio,
        rounded: rounded,
      );
    }
    sprites
      ..length = n
      ..flush(canvas, sheet);
    quads.flush(canvas, sheet);
    return k;
  }

  /// A stretch of an image run that has to go to the canvas on its own
  /// (because the particle after it cannot join the batch) is drawn one by
  /// one when it is shorter than this: a draw call of its own costs more
  /// than a few particles do.
  static const int _smallestImageBatch = 8;

  /// Puts `list[from..to)` — batchable images and text that are waiting in
  /// [_quads] — on the canvas: as one batch from [atlas], or one by one
  /// when they are only a few.
  void _flushImages(
    Canvas canvas,
    List<Particle> list,
    int from,
    int to,
    ImageAtlas atlas, {
    required bool smooth,
    required bool burst,
  }) {
    final quads = _quads;
    if (quads.length == 0) return;
    if (quads.length >= _smallestImageBatch) {
      quads.flushWith(canvas, atlas.paint(smooth: smooth));
      return;
    }
    quads.clear();
    for (int k = from; k < to; k++) {
      final p = list[k];
      if (burst && p.isExpired) continue;
      p.paint(canvas, Size.zero);
    }
  }

  /// Draws the run of batchable images and text that starts at
  /// `list[from]` — any mix of them — as quads cut from the [ImageAtlas]
  /// of [owner], and returns where the run ends.
  int _paintImageRun(
    Canvas canvas,
    List<Particle> list,
    int from,
    Size size,
    Object owner, {
    required bool burst,
  }) {
    final atlas = ImageAtlas.of(owner)..beginPaint(_paintStamp);
    final quads = _quads..blendMode = blendMode;
    final bool culling = _culling;
    final double right = _right, bottom = _bottom;
    int layout = atlas.layout;
    // Whether what is waiting in the batch is filtered (FilterQuality.low)
    // or drawn as hard pixels (FilterQuality.none).
    bool smooth = true;
    // The first particle that is not on the canvas yet, and the last one
    // whose trail is.
    int pending = from;
    int trailed = from - 1;
    final int count = list.length;
    int k = from;
    while (k < count) {
      final p = list[k];
      if (burst && p.isExpired) {
        k++;
        continue;
      }
      final bool text = p is TextParticle;
      if (text) {
        if (!p.isSpriteBatchable) break;
      } else if (p is ImageParticle) {
        if (!p.isSpriteBatchable) break;
      } else {
        break;
      }
      if (burst && k > trailed) {
        trailed = k;
        // Under every quad of this run: see _paintParticles.
        if (p.trailEnabled && p.trailCount > 1) _paintTrail(canvas, p, size);
      }
      // Signed: a negative scale turns the picture upside down, as
      // Canvas.scale does.
      final double scale = p.currentScale;
      if (p.currentOpacity <= 0 || scale == 0) {
        k++;
        continue;
      }

      final position = p.position;
      final double x = position.dx, y = position.dy;
      final ui.Image image;
      double width, height, alpha;
      bool filtered = true;
      if (text) {
        image = p.glyphImage;
        width = p.glyphWidth;
        height = p.glyphHeight;
        // The picture carries the text's own color; only the particle's
        // opacity is applied.
        final double opacity = p.currentOpacity;
        alpha = opacity >= 1 ? 1 : opacity;
      } else {
        final picture = p as ImageParticle;
        image = picture.particleImage;
        width = picture.width;
        height = picture.height;
        alpha = picture.paintAlpha;
        filtered = picture.filterQuality != FilterQuality.none;
      }
      width *= scale;
      height *= scale;
      if (culling) {
        // However it is turned, the quad (the picture and the atlas's
        // border around it, which triples a one-pixel image) stays within
        // this.
        final double reach = (width.abs() + height.abs()) * 1.5;
        if (x + reach < 0 ||
            x - reach > right ||
            y + reach < 0 ||
            y - reach > bottom) {
          k++;
          continue;
        }
      }

      // Text always has a margin; whether an image has a transparent edge
      // the atlas has to find out.
      final int cell = atlas.cellOf(image, clearEdged: text);
      if (atlas.layout != layout) {
        // Making room for this image moved the others: what is waiting in
        // the batch points at their old places. Take it from the first
        // particle that has not been drawn.
        layout = atlas.layout;
        quads.clear();
        k = pending;
        continue;
      }
      if (cell < 0) {
        // Not in the atlas — new, too big, opaque up to its edge (which
        // would not look the same from it), or no room: the ordinary way,
        // in order.
        _flushImages(canvas, list, pending, k, atlas,
            smooth: smooth, burst: burst);
        p.paint(canvas, Size.zero);
        k++;
        pending = k;
        continue;
      }
      if (quads.length > 0 && (filtered != smooth || quads.isFull)) {
        _flushImages(canvas, list, pending, k, atlas,
            smooth: smooth, burst: burst);
        pending = k;
      }
      smooth = filtered;

      // The quad shows the image and its transparent border: a pixel more
      // on every side.
      final sizes = atlas.sizes;
      final double pixelsWide = sizes[cell * 2];
      final double pixelsHigh = sizes[cell * 2 + 1];
      final double angle = p.rotation;
      quads.addQuad(
        atlas.rects,
        cell * 4,
        x,
        y,
        width / 2 * (pixelsWide + 2 * ImageAtlas.border) / pixelsWide,
        height / 2 * (pixelsHigh + 2 * ImageAtlas.border) / pixelsHigh,
        angle == 0 ? 1 : math.cos(angle),
        angle == 0 ? 0 : math.sin(angle),
        // `!(alpha > 0)` is also true for an alpha that is not a number.
        ((!(alpha > 0)
                    ? 0
                    : (alpha >= 1 ? 255 : (alpha * 255.0 + 0.5).toInt())) <<
                24) |
            0x00FFFFFF,
      );
      k++;
    }
    _flushImages(canvas, list, pending, k, atlas, smooth: smooth, burst: burst);
    return k;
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

  static final LineBatch _lineQuads = LineBatch();

  /// How many lines the most recent paint handed to the batch of quads
  /// (a `drawVertices` call cannot be read back); `0` when it drew them
  /// another way.
  @visibleForTesting
  static int debugBatchedLineCount = 0;

  /// How many of those lines the most recent paint drew: all but the ones
  /// without length and, on a [clipped] canvas, the ones outside it.
  @visibleForTesting
  static int debugDrawnLineQuads = 0;

  void _paintLines(Canvas canvas, int count, Size size) {
    debugBatchedLineCount = 0;
    debugDrawnLineQuads = 0;
    if (count == 0) return;
    if (count >= _batchThreshold) {
      final style = lines[0].style;
      if (_batching) {
        _paintLineQuads(canvas, count, style);
        return;
      }
      // Not batched (`batched: false`, batching switched off, or a blend
      // mode a batch cannot be drawn under). Lines that all share one
      // color — the style names it, or every line borrows the same
      // particle color — are still not stroked one by one: they go to the
      // canvas grouped by fade step, as they did before there were
      // batches.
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

  /// Draws [count] lines as thin quads in one draw call, each with its own
  /// color and its own, exact fade.
  void _paintLineQuads(Canvas canvas, int count, ConnectionStyle style) {
    final sheet = SpriteSheet.instance;
    final batch = _lineQuads
      ..blendMode = blendMode
      ..begin(sheet, style.strokeWidth, devicePixelRatio)
      ..reserve(count);
    final bool fade = style.distanceFade;
    final double perDistance = 1 / style.maxDistance;
    final double coverage = batch.coverage;
    final Color? fixed = style.color;
    // What every line shares when the style names a color; otherwise the
    // origin's color, never more opaque than the fainter end (what
    // ParticleLine.endpointColor is).
    int rgb = fixed == null ? 0 : Particle.rgbOf(fixed);
    final double fixedAlpha = fixed == null ? 0 : fixed.a;
    Particle? colored;
    double originAlpha = 0;

    // This loop runs once per line, tens of thousands of times a frame:
    // it writes straight into the batch's buffers (see
    // LineBatch.positions for the layout).
    final lines = this.lines;
    final positions = batch.positions;
    final colors = batch.colors;
    final double halfWidth = batch.halfWidth;
    final bool culling = _culling;
    final double left = -halfWidth;
    final double right = _right + halfWidth, bottom = _bottom + halfWidth;
    int n = 0;
    for (int i = 0; i < count; i++) {
      final line = lines[i];
      final origin = line.origin, destination = line.destination;
      final from = origin.position, to = destination.position;
      final double ax = from.dx, ay = from.dy, zx = to.dx, zy = to.dy;
      final double dx = zx - ax, dy = zy - ay;
      final double lengthSquared = dx * dx + dy * dy;
      // Two particles on one spot: a stroke without caps has nothing to
      // show there either. Nor is there a line to or from a position that
      // is not a number, or too far away to be one in the 32 bits a corner
      // is stored in: one such corner would void the whole batch. (With
      // one end and the length within bounds, so is the other end.)
      if (!(lengthSquared > 0 &&
          lengthSquared < farthestSquared &&
          ax * ax + ay * ay < farthestSquared)) {
        continue;
      }
      if (culling &&
          ((ax < left && zx < left) ||
              (ax > right && zx > right) ||
              (ay < left && zy < left) ||
              (ay > bottom && zy > bottom))) {
        // Both ends past the same edge, by more than the stroke is wide.
        continue;
      }

      double alpha;
      if (fixed != null) {
        alpha = fixedAlpha;
      } else {
        // Lines arrive grouped by particle, so the origin rarely changes.
        if (!identical(origin, colored)) {
          colored = origin;
          rgb = origin.paintArgb & 0x00FFFFFF;
          originAlpha = origin.paintAlpha;
        }
        alpha = originAlpha;
        final double other = destination.paintAlpha;
        if (other < alpha) alpha = other;
      }
      if (fade) {
        final double f = 1 - line.length * perDistance;
        alpha = f > 0 ? (f < 1 ? alpha * f : alpha) : 0;
      }
      alpha *= coverage;
      // `!(alpha > 0)` is also true for an alpha that is not a number.
      final int argb = ((!(alpha > 0)
                  ? 0
                  : (alpha >= 1 ? 255 : (alpha * 255.0 + 0.5).toInt())) <<
              24) |
          rgb;

      final double scale = halfWidth / math.sqrt(lengthSquared);
      final double nx = -dy * scale, ny = dx * scale;
      final int at = n << 3;
      positions[at] = ax + nx;
      positions[at + 1] = ay + ny;
      positions[at + 2] = zx + nx;
      positions[at + 3] = zy + ny;
      positions[at + 4] = zx - nx;
      positions[at + 5] = zy - ny;
      positions[at + 6] = ax - nx;
      positions[at + 7] = ay - ny;
      final int c = n << 2;
      colors[c] = argb;
      colors[c + 1] = argb;
      colors[c + 2] = argb;
      colors[c + 3] = argb;
      n++;
    }
    batch
      ..length = n
      ..flush(canvas, sheet);
    debugBatchedLineCount = count;
    debugDrawnLineQuads = n;
  }

  /// Draws [count] same-colored lines in at most [_fadeSteps] draw calls
  /// instead of one call per line: lines are grouped by how faded they are
  /// and each group goes to the canvas as a single list of segments.
  ///
  /// This is how 24 or more lines of one color are drawn whenever they are
  /// not a batch of quads — with `batched: false` too: the strokes are
  /// real, anti-aliased by the canvas, but the fade is in sixteen steps
  /// and not line by line.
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
