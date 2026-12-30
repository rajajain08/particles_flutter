part of 'particle_effect.dart';

// ParticleEffect.text and ParticleEffect.shape: a word, an icon or an image
// is turned into points (_sampleShape), and a _ShapeAssembly keeps one
// particle on every point — flying them in, moving them when the points
// change, fading the spare ones out and recruiting new ones.

/// Everything that decides where the points of a word or shape are. Two
/// equal specs give the same points.
@immutable
class _ShapeSpec {
  const _ShapeSpec({
    required this.size,
    required this.text,
    required this.style,
    required this.fontSize,
    required this.icon,
    required this.image,
    required this.shapeSize,
    required this.alignment,
    required this.count,
    required this.direction,
    required this.seed,
    required this.fonts,
    required this.configuration,
  });

  /// The canvas the shape has to fit.
  final Size size;

  /// The text and its typeface, or `null` for an icon or an image.
  final String? text;
  final TextStyle? style;
  final double? fontSize;

  final IconData? icon;
  final ImageProvider? image;
  final double? shapeSize;
  final Alignment alignment;
  final int? count;
  final TextDirection direction;
  final int? seed;

  /// Goes up when a font has arrived: the same text may look different.
  final int fonts;

  /// How to resolve [image].
  final ImageConfiguration configuration;

  @override
  bool operator ==(Object other) =>
      other is _ShapeSpec &&
      other.size == size &&
      other.text == text &&
      other.style == style &&
      other.fontSize == fontSize &&
      other.icon == icon &&
      other.image == image &&
      other.shapeSize == shapeSize &&
      other.alignment == alignment &&
      other.count == count &&
      other.direction == direction &&
      other.seed == seed &&
      other.fonts == fonts &&
      other.configuration == configuration;

  @override
  int get hashCode => Object.hash(size, text, style, fontSize, icon, image,
      shapeSize, alignment, count, direction, seed, fonts, configuration);

  /// Whether this and [other] draw the same word or shape, if perhaps at
  /// another size or in another place.
  bool draws(_ShapeSpec other) =>
      other.text == text &&
      other.style == style &&
      other.icon == icon &&
      other.image == image &&
      other.direction == direction &&
      other.fonts == fonts;
}

/// A word or shape as points: where the particles go.
class _ShapeForm {
  const _ShapeForm(this.points, this.tints, this.spacing, this.bounds);

  static const empty = _ShapeForm([], null, 3, Rect.zero);

  /// In canvas coordinates, column by column from left to right.
  final List<Offset> points;

  /// The image's own color at each point; `null` for text and icons.
  final List<Color>? tints;

  /// Distance between neighbouring points.
  final double spacing;

  /// The box around the points.
  final Rect bounds;
}

/// A pixel with at least this much alpha is part of the shape.
const int _inked = 96;

/// In the lattice the points are taken from, every other row is shifted by
/// half a step and the rows are this fraction of a step apart, which puts
/// each point at the same distance from its six neighbours.
const double _rowPitch = 0.8660254037844386;

/// A lattice cell becomes a point when it holds this fraction of what the
/// cells the shape touches hold on average.
const double _minCover = 0.3;

/// The typeface of a [ParticleEffect.text], without a size.
TextStyle _typefaceOf(ParticleEffect w) {
  final base = w.textStyle;
  return TextStyle(
    inherit: false,
    color: const Color(0xFFFFFFFF),
    fontFamily: w.fontFamily ?? base?.fontFamily,
    fontFamilyFallback: base?.fontFamilyFallback,
    // Heavy letters hold more particles and read better as dots.
    fontWeight: w.fontWeight ?? base?.fontWeight ?? FontWeight.w800,
    fontStyle: base?.fontStyle,
    letterSpacing: base?.letterSpacing,
    wordSpacing: base?.wordSpacing,
    height: base?.height,
    leadingDistribution: base?.leadingDistribution,
    locale: base?.locale,
    fontFeatures: base?.fontFeatures,
    fontVariations: base?.fontVariations,
    textBaseline: TextBaseline.alphabetic,
  );
}

/// Draws [text] white on nothing, big enough to take points from. Returns
/// the picture and the font size it was drawn at.
Future<(ui.Image, double)?> _drawText(
  String text,
  TextStyle style,
  double? fontSize,
  Size room,
  TextDirection direction,
) async {
  // Spacing is given in pixels at [reference] font size and grows with
  // the letters.
  TextPainter laidOut(double size, double reference) {
    final stretch = size / reference;
    return TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(
          fontSize: size,
          letterSpacing: style.letterSpacing == null
              ? null
              : style.letterSpacing! * stretch,
          wordSpacing:
              style.wordSpacing == null ? null : style.wordSpacing! * stretch,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: direction,
    )..layout();
  }

  final probe = laidOut(100, fontSize ?? 100);
  final width100 = probe.width, height100 = probe.height;
  probe.dispose();
  if (!(width100 > 0) || !(height100 > 0)) return null;

  // About the size it will have on the canvas…
  final onCanvas =
      fontSize ?? 100 * min(room.width / width100, room.height / height100);
  // …and the size it is drawn at here: large enough to place points well
  // in small text, small enough to be read back quickly for huge text.
  var drawn = onCanvas.clamp(72.0, 400.0).toDouble();
  final longest = max(width100, height100) * drawn / 100;
  if (longest > 1500) drawn *= 1500 / longest;

  final painter = laidOut(drawn, fontSize ?? onCanvas);
  // Italics, accents and swashes reach outside the line box.
  final margin = (drawn * 0.25).ceilToDouble();
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), Offset(margin, margin));
  final picture = recorder.endRecording();
  final width = (painter.width + 2 * margin).ceil();
  final height = (painter.height + 2 * margin).ceil();
  painter.dispose();
  try {
    return (await picture.toImage(width, height), drawn);
  } finally {
    picture.dispose();
  }
}

/// A copy of [image] no longer than [longest] pixels on its longer side.
Future<ui.Image> _shrunk(ui.Image image, double longest) async {
  final k = longest / max(image.width, image.height);
  final width = max(1, (image.width * k).round());
  final height = max(1, (image.height * k).round());
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..filterQuality = FilterQuality.medium,
  );
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(width, height);
  } finally {
    picture.dispose();
  }
}

/// Turns what [spec] describes into points on its canvas. [picture] is the
/// decoded image of a [ParticleEffect.shape] made from an image.
Future<_ShapeForm> _sampleShape(_ShapeSpec spec, ui.Image? picture) async {
  final size = spec.size;
  final text = spec.text;
  final icon = spec.icon;

  // 1. A picture of the shape, and what one of its pixels is worth.
  ui.Image mask;
  var ownsMask = true;
  // How many canvas pixels one pixel of the picture stands for, when the
  // size of the shape is fixed (`null`: as big as fits the room).
  double? scale;
  // The font size of a text, in pixels of the picture.
  double? letters;
  Size room;
  var mirrored = false;
  if (picture != null) {
    room = Size(size.width * 0.72, size.height * 0.72);
    final longest = max(picture.width, picture.height);
    if (longest > 640) {
      mask = await _shrunk(picture, 640);
    } else {
      mask = picture;
      ownsMask = false;
    }
    final wanted = spec.shapeSize;
    if (wanted != null) scale = wanted / max(mask.width, mask.height);
  } else {
    final (String, TextStyle, double?) glyphs;
    if (icon != null) {
      room = Size(size.width * 0.72, size.height * 0.72);
      mirrored = icon.matchTextDirection && spec.direction == TextDirection.rtl;
      glyphs = (
        String.fromCharCode(icon.codePoint),
        TextStyle(
          inherit: false,
          color: const Color(0xFFFFFFFF),
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontFamilyFallback: icon.fontFamilyFallback,
          height: 1,
        ),
        spec.shapeSize,
      );
    } else {
      room = Size(size.width * 0.86, size.height * 0.64);
      glyphs = (text ?? '', spec.style ?? const TextStyle(), spec.fontSize);
    }
    final drawn =
        await _drawText(glyphs.$1, glyphs.$2, glyphs.$3, room, spec.direction);
    if (drawn == null) return _ShapeForm.empty;
    mask = drawn.$1;
    final fixed = glyphs.$3;
    if (fixed != null) scale = fixed / drawn.$2;
    if (icon == null) letters = drawn.$2;
  }

  final ByteData? data;
  final int width = mask.width, height = mask.height;
  try {
    data = await mask.toByteData(format: ui.ImageByteFormat.rawRgba);
  } finally {
    if (ownsMask) mask.dispose();
  }
  if (data == null) return _ShapeForm.empty;
  final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);

  // 2. Where the shape is in the picture, and how much of it there is.
  var left = width, top = height, right = -1, bottom = -1, ink = 0;
  for (var y = 0; y < height; y++) {
    var at = y * width * 4 + 3;
    for (var x = 0; x < width; x++, at += 4) {
      if (bytes[at] < _inked) continue;
      ink++;
      if (x < left) left = x;
      if (x > right) right = x;
      if (y < top) top = y;
      bottom = y;
    }
  }
  if (ink == 0) return _ShapeForm.empty;
  final inkWidth = right - left + 1, inkHeight = bottom - top + 1;

  // 3. Where it goes on the canvas.
  final k = scale ?? min(room.width / inkWidth, room.height / inkHeight);
  if (!(k > 0) || !k.isFinite) return _ShapeForm.empty;
  final box = spec.alignment.inscribe(
    Size(inkWidth * k, inkHeight * k),
    (Offset.zero & size).deflate(size.shortestSide * 0.06),
  );

  // 4. The points: lay a lattice over the shape and keep the cells it
  // covers.
  _Stipple stipple(double pitch) =>
      _Stipple(bytes, width, left, top, right, bottom, pitch,
          colored: picture != null);
  // A lattice that gives about [wanted] points, starting the search at
  // [pitch]. How many cells a lattice has goes with the square of its
  // fineness for a filled shape and with the fineness itself for a line
  // drawing, and with something in between for letters; so the search
  // learns which it is as it goes.
  (_Stipple, double) fitted(int wanted, double pitch, _Stipple cells) {
    // How far off the number wanted an attempt is. One that found
    // nothing at all is no use.
    double miss(_Stipple cells) =>
        cells.length == 0 ? double.infinity : log(cells.length / wanted).abs();
    var best = cells, bestPitch = pitch;
    var power = 2.0;
    for (var attempt = 0; attempt < 8; attempt++) {
      final got = cells.length;
      if (got > 0 && (got / wanted - 1).abs() < 0.012) break;
      // Every pixel is a point already: the picture has no more to give.
      if (pitch <= 1 && got < wanted) break;
      final next = max(
        1.0,
        got == 0 ? pitch / 2 : pitch * pow(got / wanted, 1 / power).toDouble(),
      );
      if (next == pitch) break;
      final finer = stipple(next);
      if (got > 0 && finer.length > 0 && finer.length != got) {
        power = (log(got / finer.length) / log(next / pitch)).clamp(1.0, 2.0);
      }
      pitch = next;
      cells = finer;
      if (miss(cells) <= miss(best)) {
        best = cells;
        bestPitch = pitch;
      }
    }
    return (best, bestPitch);
  }

  const most = 4500;
  final exact = spec.count;
  double pitch;
  _Stipple cells;
  int wanted;
  if (exact == null) {
    // Left to itself, the dots are a fixed fraction of the size of the
    // letters (or of the shape) apart — within limits, so that a small
    // word is not a handful of blobs and a huge one not ten thousand
    // specks. A line drawing gets a dot every couple of pixels along it.
    final grain = letters != null ? letters * k / 22 : sqrt(ink) * k / 26;
    pitch = max(1.0, grain.clamp(2.0, 5.0) / k);
    cells = stipple(pitch);
    wanted = cells.length;
    if (wanted > most) {
      wanted = most;
      (cells, pitch) = fitted(most, pitch * sqrt(cells.length / most), cells);
    }
  } else {
    wanted = exact;
    if (wanted <= 0) return _ShapeForm(const [], null, 3, box);
    pitch = max(1.0, sqrt(ink / (wanted * _rowPitch)));
    (cells, pitch) = fitted(wanted, pitch, stipple(pitch));
    // An exact count needs at least that many points: a few too many are
    // left out below, but too few would have particles share a place.
    // Only a picture with fewer pixels than that may come up short.
    for (var step = 0; step < 16; step++) {
      if (cells.length >= wanted || pitch <= 1) break;
      pitch = max(1.0, pitch * 0.94);
      cells = stipple(pitch);
    }
  }

  // 6. In columns from left to right, so that when the shape changes a
  // particle is sent to a point near the one it had.
  var order = List<int>.generate(cells.length, (i) => i);
  // An exact count was asked for: leave points out, or (when the picture
  // has too few pixels for it) use some twice. Left to itself, the count
  // only has points taken out when the lattice could not get near it.
  if (order.isNotEmpty &&
      (exact != null ? order.length != wanted : order.length > wanted * 1.25)) {
    final rng = Random(spec.seed ?? 20240229);
    final available = order.length;
    final times = wanted ~/ available;
    // Every point [times] times, and this many of them, picked at random,
    // once more.
    final lucky = (List<int>.generate(available, (i) => i)..shuffle(rng))
        .sublist(0, wanted % available)
        .toSet();
    order = [
      for (var i = 0; i < available; i++)
        for (var n = times + (lucky.contains(i) ? 1 : 0); n > 0; n--) i,
    ];
  }
  // In columns from left to right, so that when the shape changes a
  // particle is sent to a point near the one it had.
  final column = pitch * 3;
  int columnOf(int i) => (cells.x[i] / column).floor();
  order.sort((a, b) {
    final byColumn = columnOf(a).compareTo(columnOf(b));
    return byColumn != 0 ? byColumn : cells.y[a].compareTo(cells.y[b]);
  });

  final tints = cells.argb;
  return _ShapeForm(
    [
      for (final i in order)
        Offset(
          mirrored
              ? box.right - (cells.x[i] - left) * k
              : box.left + (cells.x[i] - left) * k,
          box.top + (cells.y[i] - top) * k,
        ),
    ],
    tints == null ? null : [for (final i in order) Color(tints[i])],
    pitch * k,
    box,
  );
}

/// The cells of a lattice laid over a picture that the shape in it covers:
/// for each, the middle of what it covers and, for an image, its color.
class _Stipple {
  _Stipple(
    Uint8List bytes,
    int width,
    int left,
    int top,
    int right,
    int bottom,
    double pitch, {
    required bool colored,
  }) {
    final rowHeight = pitch * _rowPitch;
    final cols = ((right - left + 1) / pitch).ceil() + 2;
    final rows = ((bottom - top + 1) / rowHeight).ceil() + 1;
    // For every cell: how many pixels of the shape are in it, and where.
    final cover = Float64List(cols * rows);
    final sumX = Float64List(cols * rows);
    final sumY = Float64List(cols * rows);
    final alpha = colored ? Float64List(cols * rows) : null;
    final red = colored ? Float64List(cols * rows) : null;
    final green = colored ? Float64List(cols * rows) : null;
    final blue = colored ? Float64List(cols * rows) : null;

    for (var py = top; py <= bottom; py++) {
      final row = ((py - top + 0.5) / rowHeight).floor();
      // Every other row is shifted by half a cell.
      final shift = row.isOdd ? pitch / 2 : 0.0;
      final rowStart = row * cols;
      var at = (py * width + left) * 4;
      for (var px = left; px <= right; px++, at += 4) {
        final a = bytes[at + 3];
        // The same pixels that were counted as the shape: a faint shadow
        // or glow around it is not.
        if (a < _inked) continue;
        final cell = rowStart + ((px - left + 0.5 + shift) / pitch).floor();
        cover[cell]++;
        sumX[cell] += px + 0.5;
        sumY[cell] += py + 0.5;
        if (alpha != null) {
          // The bytes are premultiplied: already weighted by alpha.
          alpha[cell] += a;
          red![cell] += bytes[at];
          green![cell] += bytes[at + 1];
          blue![cell] += bytes[at + 2];
        }
      }
    }

    // A cell becomes a point when it holds a fair share of what the cells
    // the shape touches hold on average. For a filled shape that comes to
    // a fraction of a whole cell, which leaves out the slivers along the
    // outline; for a hairline, which never fills a cell, to a fraction of
    // what a cell on the line holds, so a line drawing is not lost.
    var inked = 0.0;
    var touched = 0;
    for (var cell = 0; cell < cover.length; cell++) {
      if (cover[cell] == 0) continue;
      inked += cover[cell];
      touched++;
    }
    final colors = colored ? <int>[] : null;
    argb = colors;
    if (touched == 0) return;
    final enough = _minCover * inked / touched;
    for (var cell = 0; cell < cover.length; cell++) {
      final covered = cover[cell];
      if (covered == 0 || covered < enough) continue;
      x.add(sumX[cell] / covered);
      y.add(sumY[cell] / covered);
      if (colors != null) {
        final opaque = alpha![cell];
        int channel(double sum) => (sum / opaque * 255).round().clamp(0, 255);
        colors.add(0xFF000000 |
            (channel(red![cell]) << 16) |
            (channel(green![cell]) << 8) |
            channel(blue![cell]));
      }
    }
  }

  /// The points, in pixels of the picture.
  final List<double> x = [];
  final List<double> y = [];

  /// The color of each point (opaque), when the picture has colors.
  late final List<int>? argb;

  int get length => x.length;
}

/// A particle of the shape and what the assembly knows about it.
class _Mote {
  _Mote(this.particle, this.tint, this.pace, this.phase) : from = tint;

  final CircularParticle particle;

  /// How fast, and from where, it glints.
  final double pace;
  final double phase;

  /// How far it has faded in, 0 to 1.
  double shown = 0;

  /// A spare particle on its way out: it fades and is then removed.
  bool leaving = false;

  /// Where it is to go next, once [wait] seconds have passed.
  Offset? next;
  double wait = 0;

  /// The color it is changing from, the one it is changing to, and how
  /// far along it is.
  Color from;
  Color tint;
  double mix = 1;
}

/// Keeps one particle on every point of a [_ShapeForm], and asks for a new
/// form whenever the word, the shape or the room for it changes.
class _ShapeAssembly {
  _ShapeAssembly(this._state) {
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged);
  }

  final _ParticleEffectState _state;

  /// The engine's list. It is edited in place.
  final List<Particle> particles = [];

  /// What is known about each particle, in the same order.
  final List<_Mote> _motes = [];

  _ShapeForm? _form;
  _ShapeSpec? _wanted;
  _ShapeSpec? _shown;
  bool _sampling = false;
  bool _disposed = false;
  int _fonts = 0;

  /// The decoded [ParticleEffect.image], kept for the next resize.
  ui.Image? _picture;
  ImageProvider? _pictureOf;

  /// Completed when the image being waited for is no longer the one
  /// wanted (or nothing is, any more): a slow or stalled download must
  /// not hold up what was asked for after it.
  Completer<void>? _overtaken;

  double _time = 0;

  /// Whether any time has passed for the particles since they were last
  /// arranged: whether the engine has run a frame.
  bool _ranSinceArranged = false;

  /// The radius the dots have at the moment; it eases toward the one that
  /// suits the form.
  double _dot = 0;
  Random _rng = Random();

  static const Color _defaultTint = Color(0xFFFFFFFF);

  /// Whether there is a form to show (it may have no points at all).
  bool get isReady => _form != null;

  void _fontsChanged() {
    // A font has arrived; the letters may have changed shape.
    _fonts++;
    _state._formChanged();
  }

  void dispose() {
    _disposed = true;
    _overtake();
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    // While points are being taken from the picture it is still in use;
    // the sampling loop lets go of it when it comes back.
    if (!_sampling) _dropPicture();
  }

  void _dropPicture() {
    _picture?.dispose();
    _picture = null;
    _pictureOf = null;
  }

  void _overtake() {
    final waiting = _overtaken;
    _overtaken = null;
    if (waiting != null && !waiting.isCompleted) waiting.complete();
  }

  // --- Asking for points -------------------------------------------------

  /// Makes sure the form on show is the one the widget asks for at [size],
  /// taking new points when it is not. Cheap when nothing has changed.
  void request(BuildContext context, Size size) {
    final w = _state.widget;
    final isText = w._kind == _EffectKind.text;
    final image = isText ? null : w.image;
    final spec = _ShapeSpec(
      size: size,
      text: isText ? w.text : null,
      style: isText ? _typefaceOf(w) : null,
      fontSize: isText ? (w.fontSize ?? w.textStyle?.fontSize) : null,
      icon: isText ? null : w.icon,
      image: image,
      shapeSize: isText ? null : w.shapeSize,
      alignment: w.alignment,
      count: w.count,
      direction: Directionality.maybeOf(context) ?? TextDirection.ltr,
      seed: w.seed,
      fonts: _fonts,
      configuration: image == null
          ? ImageConfiguration.empty
          : createLocalImageConfiguration(context),
    );
    if (spec == _wanted) return;
    _wanted = spec;
    _overtake();
    // One at a time: when a sampling comes back and something else is
    // wanted by then, it goes straight on to that.
    if (!_sampling) unawaited(_sample());
  }

  Future<void> _sample() async {
    _sampling = true;
    try {
      while (!_disposed && _wanted != _shown) {
        final spec = _wanted!;
        _ShapeForm? form;
        try {
          form = await _formOf(spec);
        } catch (error, stackTrace) {
          // A broken image or font should not take the app down; the
          // effect shows nothing instead.
          FlutterError.reportError(FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'particles_flutter',
            context: ErrorDescription(
                'while turning a text or shape into particles'),
          ));
          form = _ShapeForm.empty;
        }
        if (_disposed) return;
        // The widget has asked for something else in the meantime.
        if (form == null || spec != _wanted) continue;
        final before = _shown;
        _shown = spec;
        _show(form, sameShape: before != null && before.draws(spec));
      }
    } finally {
      _sampling = false;
      if (_disposed) _dropPicture();
    }
  }

  /// The points for [spec], or `null` when it was overtaken while its
  /// image was loading.
  Future<_ShapeForm?> _formOf(_ShapeSpec spec) async {
    final image = spec.image;
    if (image == null) {
      _dropPicture();
      return _sampleShape(spec, null);
    }
    if (_pictureOf != image) {
      final loaded = await _load(image, spec.configuration);
      if (loaded == null) return null;
      _dropPicture();
      _picture = loaded;
      _pictureOf = image;
      if (_disposed) return null;
    }
    return _sampleShape(spec, _picture);
  }

  /// Decodes [image], giving up (with `null`) as soon as something else is
  /// wanted. An image that arrives after that is let go of.
  Future<ui.Image?> _load(ImageProvider image, ImageConfiguration how) {
    final overtaken = _overtaken = Completer<void>();
    var givenUp = false;
    return Future.any<ui.Image?>([
      ImageParticle.loadImage(image, configuration: how).then((loaded) {
        if (!givenUp) return loaded;
        loaded.dispose();
        return null;
      }),
      overtaken.future.then((_) {
        givenUp = true;
        return null;
      }),
    ]);
  }

  void _show(_ShapeForm form, {required bool sameShape}) {
    final first = _form == null;
    _form = form;
    if (first || _state._scene == null) {
      // Nothing is on screen yet: the scene is built with these points.
      _state._formChanged();
      return;
    }
    // The same word in a box of another size simply moves over; a new
    // word forms from left to right.
    _arrange(form, sweep: sameShape ? 0 : 0.22, ragged: sameShape ? 0 : 0.24);
    if (_state.widget.paused) {
      settle();
      // The engine is standing still; have it painted again.
      _state._formChanged();
    }
  }

  // --- Particles on points -----------------------------------------------

  /// Throws the particles away and makes new ones that fly in to the
  /// form.
  void populate() {
    final seed = _state.widget.seed;
    _rng = seed == null ? Random() : Random(seed);
    particles.clear();
    _motes.clear();
    _time = 0;
    final form = _form;
    if (form == null) return;
    _dot = _dotFor(form);
    _arrange(form, sweep: 0.55, ragged: 0.4);
    // Paused from the start (reduced motion, say): no flight, the shape
    // is simply there.
    if (_state.widget.paused) settle();
  }

  /// Puts every particle where it is going, at once and at rest, looking
  /// as it should in the end: what a paused text or shape shows.
  void settle() {
    final form = _form;
    if (form != null) _dot = _dotFor(form);
    _motes.removeWhere((mote) => mote.leaving);
    for (final mote in _motes) {
      final p = mote.particle;
      final next = mote.next;
      if (next != null) {
        p.target = next;
        mote.next = null;
      }
      final target = p.target;
      if (target != null) p.position = target;
      mote
        ..shown = 1
        ..mix = 1;
      p
        ..currentVelocity = Offset.zero
        ..updateCurrentColor = mote.tint
        ..updateCurrentOpacity = 1
        ..updateCurrentScale = _dot;
    }
    particles
      ..clear()
      ..addAll([for (final mote in _motes) mote.particle]);
  }

  /// The radius a dot should have in [form]: a little under half the
  /// distance to its neighbours, so the dots nearly touch.
  double _dotFor(_ShapeForm form) =>
      max(0.5, form.spacing * 0.4) * _state.widget.scale;

  /// The color of the point [index] of [form]: the image's own, or the
  /// palette run through the shape from left to right.
  Color _tintOf(_ShapeForm form, int index) {
    final palette = _state.widget.colors;
    if (palette == null || palette.isEmpty) {
      return form.tints?[index] ?? _defaultTint;
    }
    if (palette.length == 1) return palette.first;
    final width = form.bounds.width;
    final t = width <= 0
        ? 0.0
        : ((form.points[index].dx - form.bounds.left) / width).clamp(0.0, 1.0);
    final scaled = t * (palette.length - 1);
    final stop = scaled.floor().clamp(0, palette.length - 2);
    return Color.lerp(palette[stop], palette[stop + 1], scaled - stop)!;
  }

  _Mote _newMote(Offset at, Offset velocity, Color tint) {
    return _Mote(
      CircularParticle(
        // Drawn at the size of [_dot] through its scale, which can change.
        radius: 1,
        color: tint,
        velocity: velocity,
        startPosition: at,
        startOpacity: 0,
      )
        ..updateCurrentScale = _dot
        ..updateCurrentOpacity = 0,
      tint,
      _rng.nextDouble() * 1.6 + 0.7,
      _rng.nextDouble() * 2 * pi,
    );
  }

  /// Puts a particle on every point of [form]: the ones there are move
  /// over, in the order they stand in; where there are more points than
  /// particles a newcomer splits off a neighbour, and where there are
  /// fewer the spare particle goes along with its neighbour and fades.
  ///
  /// The particles do not all leave at once: across the shape, from left
  /// to right, they set off up to [sweep] seconds later, and each up to
  /// [ragged] seconds later still.
  void _arrange(
    _ShapeForm form, {
    required double sweep,
    required double ragged,
  }) {
    final size = _state._canvas;
    final points = form.points;
    final places = points.length;
    final staying = <_Mote>[];
    final leaving = <_Mote>[];
    // A spare particle stays on to be seen fading out, and it is a frame
    // of the engine that fades it and then takes it away. When none has run
    // since the last time — the effect is on a hidden tab, under another
    // route, offstage — nobody saw it begin to go and nothing would ever
    // remove it: every change made out of sight would leave its spares in
    // the list for good. Those go now.
    final watched = _ranSinceArranged;
    _ranSinceArranged = false;
    for (final mote in _motes) {
      if (!mote.leaving) {
        staying.add(mote);
      } else if (watched) {
        leaving.add(mote);
      }
    }
    final had = staying.length;
    final next = <_Mote>[];

    final width = form.bounds.width;
    void send(_Mote mote, int place) {
      final point = points[place];
      final across = width <= 0
          ? 0.0
          : ((point.dx - form.bounds.left) / width).clamp(0.0, 1.0);
      mote
        ..next = point
        ..wait = across * sweep + _rng.nextDouble() * ragged;
      final tint = _tintOf(form, place);
      if (tint != mote.tint) {
        mote
          ..from = mote.particle.currentColor
          ..tint = tint
          ..mix = 0;
      }
    }

    if (had == 0) {
      for (var place = 0; place < places; place++) {
        // From anywhere on the canvas, drifting until its turn comes.
        final mote = _newMote(
          Offset(
            _rng.nextDouble() * size.width,
            _rng.nextDouble() * size.height,
          ),
          Offset.fromDirection(
            _rng.nextDouble() * 2 * pi,
            _rng.nextDouble() * 26,
          ),
          _tintOf(form, place),
        );
        send(mote, place);
        next.add(mote);
      }
    } else if (places >= had) {
      var previous = -1;
      for (var place = 0; place < places; place++) {
        final source = place * had ~/ places;
        final _Mote mote;
        if (source != previous) {
          mote = staying[source];
        } else {
          // A newcomer, splitting off the particle that goes next door.
          final twin = staying[source].particle;
          mote = _newMote(
              twin.position, twin.currentVelocity, _tintOf(form, place));
          mote.particle.target = twin.target;
        }
        previous = source;
        send(mote, place);
        next.add(mote);
      }
    } else {
      var previous = -1;
      for (var i = 0; i < had; i++) {
        final mote = staying[i];
        if (places == 0) {
          // Nowhere to go: fade where it is.
          mote.leaving = true;
          leaving.add(mote);
          continue;
        }
        final place = i * places ~/ had;
        send(mote, place);
        if (place != previous) {
          next.add(mote);
        } else {
          mote.leaving = true;
          leaving.add(mote);
        }
        previous = place;
      }
    }

    _motes
      ..clear()
      ..addAll(next)
      ..addAll(leaving);
    particles
      ..clear()
      ..addAll([for (final mote in _motes) mote.particle]);
  }

  /// The colors or the size of the dots have changed: the particles on
  /// show take the new look where they are.
  void restyle() {
    final form = _form;
    if (form == null) return;
    var place = 0;
    for (final mote in _motes) {
      if (mote.leaving || place >= form.points.length) continue;
      final tint = _tintOf(form, place++);
      if (tint == mote.tint) continue;
      mote
        ..from = mote.particle.currentColor
        ..tint = tint
        ..mix = 0;
    }
    // Nothing moves while paused: take the new look at once. (This runs
    // while the effect is being built, so the engine is painted anyway.)
    if (_state.widget.paused) settle();
  }

  // --- Every frame --------------------------------------------------------

  /// How far around the pointer the particles are pushed away.
  static double reachOf(Size size) =>
      (size.shortestSide * 0.2).clamp(46.0, 120.0).toDouble();

  void tick(List<Particle> _, double deltaTime) {
    _time += deltaTime;
    if (deltaTime > 0) _ranSinceArranged = true;
    final form = _form;
    if (form != null) {
      // The dots grow or shrink into the size that suits the form.
      final wanted = _dotFor(form);
      _dot += (wanted - _dot) * (1 - exp(-deltaTime * 6));
    }
    final dot = _dot;
    final time = _time;
    var gone = false;
    for (var i = 0; i < _motes.length; i++) {
      final mote = _motes[i];
      final p = mote.particle;

      // Setting off for its next place, when its turn has come.
      final next = mote.next;
      if (next != null) {
        mote.wait -= deltaTime;
        if (mote.wait <= 0) {
          p.target = next;
          mote.next = null;
        }
      }

      if (mote.leaving) {
        if (mote.shown > 0) {
          mote.shown -= deltaTime / 0.45;
          if (mote.shown <= 0) {
            mote.shown = 0;
            gone = true;
          }
        } else {
          gone = true;
        }
      } else if (mote.shown < 1) {
        mote.shown += deltaTime / 0.5;
        if (mote.shown > 1) mote.shown = 1;
      }

      if (mote.mix < 1 && mote.next == null) {
        mote.mix += deltaTime / 0.6;
        if (mote.mix >= 1) {
          mote.mix = 1;
          p.updateCurrentColor = mote.tint;
        } else {
          p.updateCurrentColor = Color.lerp(mote.from, mote.tint, mote.mix)!;
        }
      }

      // The shimmer: every dot glints a little, each in its own time.
      p
        ..updateCurrentOpacity =
            mote.shown * (0.84 + 0.16 * sin(time * mote.pace + mote.phase))
        ..updateCurrentScale = dot;
    }

    if (gone) {
      _motes.removeWhere((mote) => mote.leaving && mote.shown <= 0);
      particles
        ..clear()
        ..addAll([for (final mote in _motes) mote.particle]);
    }

    // A press sends the particles around it flying; the springs bring
    // them back.
    final presses = _state._presses;
    if (presses.isNotEmpty) {
      final reach = reachOf(_state._canvas) * 1.5;
      for (final press in presses) {
        for (final mote in _motes) {
          final p = mote.particle;
          final dx = p.position.dx - press.dx, dy = p.position.dy - press.dy;
          final distanceSquared = dx * dx + dy * dy;
          if (distanceSquared >= reach * reach || distanceSquared < 1e-9) {
            continue;
          }
          final distance = sqrt(distanceSquared);
          final near = 1 - distance / reach;
          final kick = 760 * near * near / distance;
          p.currentVelocity += Offset(dx * kick, dy * kick);
        }
      }
      presses.clear();
    }
  }
}

extension _FormedScenes on _ParticleEffectState {
  static const Offset _nowhere = Offset(-1e7, -1e7);

  /// The scene of [ParticleEffect.text] and [ParticleEffect.shape]. With
  /// [flyIn] the particles are made anew and fly in; without, the ones on
  /// show take the changed options as they are.
  _Scene _formed(Size size, {required bool flyIn}) {
    final assembly = _assembly!;
    if (flyIn) {
      assembly.populate();
    } else {
      assembly.restyle();
    }
    const stiffness = 34.0;
    final reach = _ShapeAssembly.reachOf(size);
    return _Scene(
      particles: assembly.particles,
      physics: ParticlePhysics(
        gravityScale: 0,
        // Each particle is on a spring to its point, just short of
        // critically damped: it arrives with the slightest overshoot.
        spring: stiffness,
        springDamping: 0.86,
        // A faint ripple keeps the dots from ever sitting dead still.
        turbulence: 14,
        turbulenceScale: 46,
        attractors: [
          if (widget.interactive)
            // The pointer pushes harder than the springs pull, out to
            // about two thirds of its reach.
            Attractor(
              position: () => _pointer ?? _nowhere,
              strength: -stiffness * reach * 1.6,
              radius: reach,
            ),
        ],
      ),
      onTick: (particles, deltaTime) {
        // The effect may have moved under a pointer that has not (a page
        // scrolled with the wheel): see where the pointer is over it now.
        _locatePointer();
        assembly.tick(particles, deltaTime);
      },
      adapt: (size) => _formed(size, flyIn: false),
    );
  }
}
