import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/painting.dart';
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

  _Glyph? _glyph;
  int _glyphEpoch = -1;
  double _glyphRatio = 0;

  static final Paint _paint =
      Particle.sharedPaint(Paint()..filterQuality = FilterQuality.low);

  /// The picture of this particle's text for the current pixel ratio and
  /// fonts.
  _Glyph _currentGlyph() {
    final ratio = _Glyph.pixelRatio;
    var glyph = _glyph;
    if (glyph == null || _glyphEpoch != _Glyph.epoch || _glyphRatio != ratio) {
      glyph = _glyph = _Glyph.of(text, style, ratio);
      _glyphEpoch = _Glyph.epoch;
      _glyphRatio = ratio;
    }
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

  static final Map<(String, TextStyle, double), _Glyph> _cache = {};

  /// More distinct glyphs than this and the cache starts over.
  static const int _capacity = 256;

  /// Bumped whenever cached glyphs become invalid; particles compare it
  /// with the value they saw when they took their glyph.
  static int epoch = 0;

  static bool _listeningForFonts = false;

  /// Physical pixels per logical pixel of the main view.
  static double get pixelRatio {
    final dispatcher = ui.PlatformDispatcher.instance;
    final view = dispatcher.implicitView ??
        (dispatcher.views.isEmpty ? null : dispatcher.views.first);
    return view?.devicePixelRatio ?? 1.0;
  }

  static void _dropAll() {
    for (final glyph in _cache.values) {
      glyph.image.dispose();
    }
    _cache.clear();
    epoch++;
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
    if (_cache.length >= _capacity) _dropAll();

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
