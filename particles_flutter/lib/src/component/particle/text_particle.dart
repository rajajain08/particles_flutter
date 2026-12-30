import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:meta/meta.dart' show internal;
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:particles_flutter/src/component/particle/particle.dart';

/// A particle that draws a short piece of text — most usefully an emoji.
///
/// ```dart
/// TextParticle(
///   text: '🎉',
///   fontSize: 28,
///   velocity: const Offset(0, 60),
///   rotationSpeed: 1,
/// )
/// ```
///
/// The text is drawn once into a small image that every particle with the
/// same text and style shares, so hundreds of emoji cost little more than
/// hundreds of images (it is drawn again if a font finishes loading, as
/// emoji fonts do on the web). Rotation, scale and opacity animate as on
/// any particle. Color-over-lifetime ([endColor], [colorGradient]) is not
/// applied to the glyphs: the text keeps the color from [style] (emoji keep
/// their own colors).
class TextParticle extends Particle {
  /// Creates a text particle. [style] is merged over a default of
  /// [fontSize] white text.
  TextParticle({
    required this.text,
    required super.velocity,
    double fontSize = 24,
    TextStyle? style,
    Color? color,
    super.rotationSpeed,
    super.alignToVelocity,
    super.target,
    super.startPosition,
    super.lifetime,
    super.startScale,
    super.endScale,
    super.scaleCurve,
    super.startOpacity,
    super.endOpacity,
    super.opacityCurve,
    super.trailEnabled,
    super.trailLength,
    super.trailFade,
    super.trailWidth,
  })  : style = TextStyle(
          fontSize: fontSize,
          color: color ?? const Color(0xFFFFFFFF),
        ).merge(style),
        super(color: color ?? style?.color ?? const Color(0xFFFFFFFF));

  /// The text to draw — typically a single emoji or character.
  final String text;

  /// The resolved text style.
  final TextStyle style;

  /// A square of the font size: about the body of an emoji or a letter.
  @override
  late final Size bodySize = Size.square(style.fontSize ?? 24);

  /// Lets go of every cached picture of text; particles still on screen
  /// have theirs drawn again on the next frame.
  @internal
  static void releaseGlyphs() => _Glyph._dropAll();

  /// Tells the cache of pictures that a painter is about to draw a frame:
  /// how it knows which pictures are no longer drawn.
  @internal
  static void paintBegins() {
    if (_Glyph._cache.length >= _Glyph._capacity) _Glyph._trim(painter: true);
  }

  /// How many pictures of text are cached.
  @visibleForTesting
  static int get debugGlyphCount => _Glyph._cache.length;

  _Glyph? _glyph;
  double _glyphRatio = 0;

  static final Paint _paint =
      Particle.sharedPaint(Paint()..filterQuality = FilterQuality.low);

  /// The picture of this particle's text for the current pixel ratio and
  /// fonts.
  _Glyph _currentGlyph() {
    final ratio = _Glyph.pixelRatio;
    var glyph = _glyph;
    // The cache may have let go of the picture this particle drew last
    // (its image is disposed then): ask for it again.
    if (glyph == null || glyph.released || _glyphRatio != ratio) {
      glyph = _glyph = _Glyph.of(text, style, ratio);
      _glyphRatio = ratio;
    }
    glyph.lastUsed = _Glyph.clock;
    return glyph;
  }

  /// Whether the engine may draw this particle as a quad in a batch instead
  /// of calling [paint]: only the plain class, not a subclass.
  @internal
  late final bool isSpriteBatchable = runtimeType == TextParticle;

  /// The image [drawParticle] draws: the text, rendered once and shared.
  /// Asking for it brings [glyphWidth] and [glyphHeight] up to date.
  @internal
  ui.Image get glyphImage => _currentGlyph().image;

  /// Width the [glyphImage] is drawn at, in logical pixels, centered on
  /// the particle. Read [glyphImage] first.
  @internal
  double get glyphWidth => _glyph!.box.width;

  /// Height the [glyphImage] is drawn at, in logical pixels. Read
  /// [glyphImage] first.
  @internal
  double get glyphHeight => _glyph!.box.height;

  @override
  void drawParticle(Canvas canvas, Size size) {
    final glyph = _currentGlyph();
    // The image already carries the style's own color and alpha; only the
    // lifetime opacity is applied here, as the paint's alpha. (Glyphs,
    // emoji in particular, cannot be tinted by a paint.)
    final opacity = currentOpacity;
    canvas.drawImageRect(
      glyph.image,
      glyph.source,
      glyph.box,
      _paint
        ..color = Color.fromRGBO(
            0, 0, 0, opacity >= 1.0 ? 1.0 : (opacity <= 0 ? 0.0 : opacity)),
    );
  }
}

/// A piece of text drawn once into an image, shared by every [TextParticle]
/// with the same text and style.
class _Glyph {
  _Glyph(this.image, this.source, this.box);

  /// The rendered text, at physical-pixel resolution.
  final ui.Image image;

  /// The whole image, in its own pixels.
  final Rect source;

  /// Where to draw it, in logical pixels, centered on the particle.
  final Rect box;

  /// The value of [clock] when a particle last drew this glyph.
  int lastUsed = clock;

  /// Whether the cache has let go of this glyph and disposed its [image].
  /// A particle that still holds it has to ask for a new one.
  bool released = false;

  static final Map<(String, TextStyle, double), _Glyph> _cache = {};

  /// The cache is meant to hold this many glyphs. With more, the ones
  /// that are no longer drawn are let go — and only those: a scene that
  /// draws more different glyphs than this at once (a color or a size per
  /// particle is a glyph per particle) keeps them all, for laying out and
  /// drawing every text again on every frame costs far more than the
  /// memory does.
  static const int _capacity = 256;

  /// Counts frames, while the cache is full (see [_trim]): what
  /// [lastUsed] is measured in.
  static int clock = 0;

  /// A glyph that has not been drawn for this many ticks of [clock] is
  /// let go. Two, because a glyph that is drawn in every frame can be two
  /// ticks behind: drawn before last frame's tick, and not yet in this
  /// frame.
  static const int _keptFor = 2;

  /// The frame [clock] last ticked in.
  static Duration? _frame;

  static bool _listeningForFonts = false;

  /// Physical pixels per logical pixel of the main view.
  static double get pixelRatio {
    final dispatcher = ui.PlatformDispatcher.instance;
    final view = dispatcher.implicitView ??
        (dispatcher.views.isEmpty ? null : dispatcher.views.first);
    return view?.devicePixelRatio ?? 1.0;
  }

  void _release() {
    released = true;
    image.dispose();
  }

  static void _dropAll() {
    for (final glyph in _cache.values) {
      glyph._release();
    }
    _cache.clear();
  }

  /// Called while the cache is full, when a painter starts on a frame and
  /// when a glyph has to be made: ticks [clock] if this is a new frame, and
  /// lets go of the glyphs that have not been drawn lately.
  ///
  /// The clock counts frames, not paints: several `Particles` widgets
  /// paint in one frame, and the glyphs of the first are as much in use as
  /// those of the last. Only where there are no frames — a [painter] that
  /// is made to paint outside one, to record a picture — every paint
  /// counts. (A particle that is painted by hand outside a frame cannot be
  /// told from one painted a moment before: until a frame or a painter
  /// comes along, the cache only grows.)
  static void _trim({required bool painter}) {
    final scheduler = SchedulerBinding.instance;
    final frame = scheduler.currentSystemFrameTimeStamp;
    if (frame != _frame) {
      _frame = frame;
    } else if (!painter || scheduler.schedulerPhase != SchedulerPhase.idle) {
      // Still the frame that was looked at before: whatever is in the
      // cache may be drawn in it yet. The cache grows.
      return;
    }
    clock++;
    final oldest = clock - _keptFor;
    var unused = false;
    for (final glyph in _cache.values) {
      if (glyph.lastUsed < oldest) {
        unused = true;
        break;
      }
    }
    if (!unused) return;
    _cache.removeWhere((_, glyph) {
      if (glyph.lastUsed >= oldest) return false;
      glyph._release();
      return true;
    });
  }

  static _Glyph of(String text, TextStyle style, double ratio) {
    if (!_listeningForFonts) {
      _listeningForFonts = true;
      // On the web an emoji is first laid out with placeholder boxes; the
      // real glyphs arrive a moment later with a downloaded fallback font.
      // Whatever was drawn before then has to be drawn again.
      PaintingBinding.instance.systemFonts.addListener(_dropAll);
    }
    final key = (text, style, ratio);
    final cached = _cache[key];
    if (cached != null) return cached;
    if (_cache.length >= _capacity) _trim(painter: false);

    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final width = painter.width, height = painter.height;
    // Ink can overhang the layout box (tall emoji, accents, italics, a
    // shadow), so leave a margin all round.
    final margin = (height * 0.3).ceilToDouble() + 2;
    final fullWidth = width + 2 * margin, fullHeight = height + 2 * margin;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(ratio);
    painter.paint(canvas, Offset(margin, margin));
    painter.dispose();
    final picture = recorder.endRecording();
    final pixelWidth = (fullWidth * ratio).ceil();
    final pixelHeight = (fullHeight * ratio).ceil();
    final image = picture.toImageSync(
      pixelWidth < 1 ? 1 : pixelWidth,
      pixelHeight < 1 ? 1 : pixelHeight,
    );
    picture.dispose();
    return _cache[key] = _Glyph(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(-fullWidth / 2, -fullHeight / 2, fullWidth, fullHeight),
    );
  }
}
