import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// White discs, blurred halos, boxes and line profiles, rendered once into
/// a single image, that [SpriteBatch], [QuadBatch] and [LineBatch] tint and
/// stamp on the canvas — thousands per draw call.
///
/// Internal to the engine.
class SpriteSheet {
  SpriteSheet._(
    this.image,
    this._discRects,
    this._glowRects,
    this._glowExtent,
    this._boxRects,
    this._lineRects,
  );

  /// The sheet shared by every engine. Built on first use.
  static SpriteSheet get instance => _instance ??= SpriteSheet._build();
  static SpriteSheet? _instance;

  /// Drops the shared sheet so the next use builds a new one: what the
  /// engine does when memory is short, and tests between themselves.
  static void reset() {
    _instance?.image.dispose();
    _instance = null;
    // The shader that quads and lines are filled with was made from that
    // image and holds on to its pixels: it has to go too.
    _dropSheetShader();
  }

  /// The sprite image.
  final ui.Image image;

  // --- Discs -------------------------------------------------------------

  /// Disc radii in sheet pixels: 1, √2, 2, 2√2, … 64. A disc is drawn from
  /// the smallest sprite that is at least as big as it is on screen, so it
  /// is never scaled down by more than √2 and never scaled up.
  static const int discLevels = 13;

  /// Radius of the disc at [level], in sheet pixels.
  static double discRadius(int level) => _discRadii[level];

  static final Float64List _discRadii = Float64List.fromList([
    for (var i = 0; i < discLevels; i++) math.pow(2, i / 2).toDouble(),
  ]);

  /// The biggest on-screen radius (in physical pixels) a disc sprite can
  /// stand in for without being magnified: the radius of the last level.
  static const double maxDiscRadius = _maxDiscRadius;

  /// Transparent border around each disc, so its soft edge survives
  /// filtering and neighbours do not bleed in.
  static const double _discPad = 2;

  /// Source rectangle (left, top, right, bottom) of each disc level.
  final Float32List _discRects;

  /// The smallest disc level whose radius is at least [physicalRadius].
  ///
  /// This runs once per disc per frame, so it does not search: the radii
  /// are powers of √2, which makes their squares powers of two, and the
  /// level is the number of bits it takes to write the square down.
  @pragma('vm:prefer-inline')
  static int discLevelFor(double physicalRadius) {
    // `!(x > 1)` is also true for NaN.
    if (!(physicalRadius > 1)) return 0;
    if (physicalRadius >= _maxDiscRadius) return discLevels - 1;
    final level = ((physicalRadius * physicalRadius).ceil() - 1).bitLength;
    // Squaring rounds: a radius that is exactly a level's own may come out
    // a level too high.
    return _discRadii[level - 1] >= physicalRadius ? level - 1 : level;
  }

  static const double _maxDiscRadius = 64;

  /// Source rectangles of the disc levels: left, top, right and bottom of
  /// each, one level after the other.
  Float32List get discRects => _discRects;

  /// For each disc level, half the side of its sprite divided by the
  /// radius of its disc: multiply by an on-screen radius to get the half
  /// size the sprite has to be drawn at.
  late final Float64List discHalf = Float64List.fromList([
    for (var level = 0; level < discLevels; level++)
      (_discRects[level * 4 + 2] - _discRects[level * 4]) /
          (2 * _discRadii[level]),
  ]);

  /// For each disc level, one over the radius of its disc: multiply by an
  /// on-screen radius to get the scale the sprite has to be drawn at.
  static final Float64List discScale = Float64List.fromList([
    for (var level = 0; level < discLevels; level++) 1 / _discRadii[level],
  ]);

  // --- Halos -------------------------------------------------------------

  /// A halo is a disc blurred with a Gaussian of `sigma = ratio × radius`.
  /// Its look depends only on that ratio, so one sprite per ratio step
  /// serves halos of every size.
  static const int glowLevels = 25;

  /// Blur ratio (sigma ÷ radius) of the halo at [level]: 0.125 … 8 in
  /// quarter-octave steps, so the sprite used is never more than an eighth
  /// of an octave (about 9 %) off the blur asked for.
  static double glowRatio(int level) => _glowRatios[level];

  static final Float64List _glowRatios = Float64List.fromList([
    for (var i = 0; i < glowLevels; i++)
      _leastGlowRatio * math.pow(2, i / 4).toDouble(),
  ]);

  /// Radius of the disc inside each halo sprite, in sheet pixels, before
  /// the blur spreads it out. A blurred shape stretches well, so it is
  /// stored only as big as it takes to keep the blur itself a few pixels
  /// wide.
  static double _glowDiscRadius(int level) {
    final radius = 3 / _glowRatios[level];
    return radius < 3 ? 3 : (radius > 16 ? 16 : radius);
  }

  /// The blur reaches this many sigmas past the edge of the disc before it
  /// is cut off.
  static const double _glowReach = 3;

  final Float32List _glowRects;

  /// Half the side of each halo sprite, in units of its disc radius:
  /// multiply by the on-screen radius to get the sprite's on-screen half
  /// size.
  final Float64List _glowExtent;

  /// Source rectangles of the halo levels, laid out like [discRects].
  Float32List get glowRects => _glowRects;

  /// For each halo level, half the side of its sprite in units of its disc
  /// radius: multiply by an on-screen radius to get the half size the
  /// sprite has to be drawn at.
  Float64List get glowExtent => _glowExtent;

  /// For each halo level, one over the radius of the disc inside the
  /// sprite: multiply by an on-screen radius to get the scale the sprite
  /// has to be drawn at.
  static final Float64List glowScale = Float64List.fromList([
    for (var level = 0; level < glowLevels; level++) 1 / _glowDiscRadius(level),
  ]);

  /// The halo level whose blur ratio is nearest to [ratio]. Any number
  /// has an answer: the first level for a ratio that is not a number (a
  /// halo around a radius of zero), the last for an infinite one.
  static int glowLevelFor(double ratio) {
    // `!(x > y)` is also true for NaN.
    if (!(ratio > _leastGlowRatio)) return 0;
    if (ratio >= _mostGlowRatio) return glowLevels - 1;
    // Ratios grow by a quarter octave per level: invert that, then round.
    return (4 * math.log(ratio / _leastGlowRatio) / math.ln2).round();
  }

  /// Blur ratios of the first and of the last halo level.
  static const double _leastGlowRatio = 0.125, _mostGlowRatio = 8;

  /// Half a step between two halo levels: an eighth of an octave.
  static final double _glowHalfStep = math.pow(2, 1 / 8).toDouble();

  /// Whether one of the halo sprites is as near to [ratio] as they are to
  /// one another. A halo that is tighter than the first level or wider
  /// than the last would be drawn with a blur it did not ask for — a thin
  /// rim comes out fuzzy — so a particle with such a halo is not drawn
  /// from the sheet at all.
  static bool hasGlowFor(double ratio) =>
      ratio >= _leastGlowRatio / _glowHalfStep &&
      ratio <= _mostGlowRatio * _glowHalfStep;

  // --- Boxes -------------------------------------------------------------

  /// Side of the white square at each box level, in sheet pixels. A
  /// rectangle is drawn by stretching the smallest square that is at least
  /// as big as its longer side.
  static const List<double> boxSides = [8, 16, 32, 64, 128];

  /// The longest side (in physical pixels) a box sprite can stand in for
  /// without being magnified beyond what still looks sharp.
  static const double maxBoxSide = 192;

  /// Transparent border around each box: when the box is stretched over a
  /// rectangle, filtering turns it into the rectangle's soft edge.
  static const double boxPad = 1;

  /// Source rectangles (left, top, right, bottom, border included): first
  /// the square-cornered boxes, then the round-cornered ones.
  final Float32List _boxRects;

  /// The box level for a rectangle whose longer side is [physicalSide]:
  /// the smallest square that is at least that big.
  @pragma('vm:prefer-inline')
  static int boxLevelFor(double physicalSide) {
    // The sides double from 8 to 128, so the level is a count of bits.
    // `!(x > 8)` is also true for NaN.
    if (!(physicalSide > 8)) return 0;
    if (physicalSide >= 128) return 4;
    return (physicalSide.ceil() - 1).bitLength - 3;
  }

  // --- Lines -------------------------------------------------------------

  /// A line is a quad stretched over a *profile*: a strip of the sheet that
  /// is transparent, half white, white for a while, half white, transparent
  /// again. Drawn at two sheet pixels per screen pixel that is the coverage
  /// of an anti-aliased stroke: a flat top with a one-pixel ramp on each
  /// side.
  ///
  /// This is how many sheet pixels the flat top of each profile is long;
  /// the profile for a line is the one that comes closest to that scale.
  static const List<int> lineTops = [
    0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 14, 16, 20, 24, 28, 32, 40, 48, 56, //
    64, 80, 96, 112, 128,
  ];

  /// Sheet pixels a profile's strip is wide. A line samples it down the
  /// middle, where a rounding error still lands on the same values.
  static const double _lineStripWidth = 4;

  /// For each profile: the column to sample, and the rows where it starts
  /// and ends (the centers of its two transparent ends).
  final Float32List _lineRects;

  /// The profile for a stroke [physicalWidth] physical pixels wide (at
  /// least one): the one whose flat top is nearest to `2 × (width − 1)`
  /// sheet pixels, so its ramps stay about one screen pixel wide.
  static int lineLevelFor(double physicalWidth) {
    final tops = lineTops;
    final wanted = 2 * physicalWidth;
    var level = 0;
    // The area under a profile is `top + 2` sheet pixels; compare those.
    while (level < tops.length - 1 &&
        (tops[level] + 2) * (tops[level + 1] + 2) < wanted * wanted) {
      level++;
    }
    return level;
  }

  // --- Building ----------------------------------------------------------

  static SpriteSheet _build() {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final white = ui.Paint()..color = const ui.Color(0xFFFFFFFF);

    // Simple shelf packing: fill a row, then start the next one.
    const sheetWidth = 1024.0;
    var x = 0.0, y = 0.0, rowHeight = 0.0;
    ui.Rect placeBox(double width, double height) {
      final w = width.ceilToDouble(), h = height.ceilToDouble();
      if (x + w > sheetWidth) {
        x = 0;
        y += rowHeight;
        rowHeight = 0;
      }
      final rect = ui.Rect.fromLTWH(x, y, w, h);
      x += w;
      if (h > rowHeight) rowHeight = h;
      return rect;
    }

    ui.Rect place(double side) => placeBox(side, side);

    final discRects = Float32List(discLevels * 4);
    for (var level = 0; level < discLevels; level++) {
      final radius = _discRadii[level];
      final rect = place(2 * (radius.ceilToDouble() + _discPad));
      canvas.drawCircle(rect.center, radius, white);
      discRects
        ..[level * 4] = rect.left
        ..[level * 4 + 1] = rect.top
        ..[level * 4 + 2] = rect.right
        ..[level * 4 + 3] = rect.bottom;
    }

    final glowRects = Float32List(glowLevels * 4);
    final glowExtent = Float64List(glowLevels);
    for (var level = 0; level < glowLevels; level++) {
      final radius = _glowDiscRadius(level);
      final sigma = _glowRatios[level] * radius;
      final half = (radius + _glowReach * sigma).ceilToDouble() + 1;
      final rect = place(2 * half);
      canvas.drawCircle(
        rect.center,
        radius,
        ui.Paint()
          ..color = const ui.Color(0xFFFFFFFF)
          ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, sigma),
      );
      glowRects
        ..[level * 4] = rect.left
        ..[level * 4 + 1] = rect.top
        ..[level * 4 + 2] = rect.right
        ..[level * 4 + 3] = rect.bottom;
      glowExtent[level] = rect.width / 2 / radius;
    }

    final levels = boxSides.length;
    final boxRects = Float32List(levels * 2 * 4);
    for (var rounded = 0; rounded < 2; rounded++) {
      for (var level = 0; level < levels; level++) {
        final side = boxSides[level];
        final rect = place(side + 2 * boxPad);
        final box = rect.deflate(boxPad);
        if (rounded == 0) {
          canvas.drawRect(box, white);
        } else {
          // Corners an eighth of the side: a 1 px radius on an 8 px piece
          // of confetti.
          canvas.drawRRect(ui.RRect.fromRectXY(box, side / 8, side / 8), white);
        }
        final at = (rounded * levels + level) * 4;
        boxRects
          ..[at] = rect.left
          ..[at + 1] = rect.top
          ..[at + 2] = rect.right
          ..[at + 3] = rect.bottom;
      }
    }

    // Line profiles, placed after everything else so that no other sprite
    // moves. Each is a column: a transparent pixel, a half-white one, the
    // white top, a half-white one and a transparent one, with one more
    // transparent pixel of padding at either end.
    final half = ui.Paint()..color = const ui.Color(0x80FFFFFF);
    final lineRects = Float32List(lineTops.length * 3);
    for (var level = 0; level < lineTops.length; level++) {
      final top = lineTops[level] + 1.0;
      final rect = placeBox(_lineStripWidth, top + 6);
      final left = rect.left, right = rect.right;
      canvas
        ..drawRect(
          ui.Rect.fromLTRB(left, rect.top + 2, right, rect.top + 3),
          half,
        )
        ..drawRect(
          ui.Rect.fromLTRB(left, rect.top + 3, right, rect.top + 3 + top),
          white,
        )
        ..drawRect(
          ui.Rect.fromLTRB(left, rect.top + 3 + top, right, rect.top + 4 + top),
          half,
        );
      lineRects
        ..[level * 3] = left + _lineStripWidth / 2
        ..[level * 3 + 1] = rect.top + 1.5
        ..[level * 3 + 2] = rect.top + top + 4.5;
    }

    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      sheetWidth.toInt(),
      (y + rowHeight).ceil(),
    );
    picture.dispose();
    return SpriteSheet._(
      image,
      discRects,
      glowRects,
      glowExtent,
      boxRects,
      lineRects,
    );
  }
}

/// Collects sprites and draws them all with one `drawRawAtlas` call.
///
/// Internal to the engine. Not re-entrant: fill it and [flush] it within
/// one paint.
class SpriteBatch {
  Float32List _transforms = Float32List(4 * 512);
  Float32List _rects = Float32List(4 * 512);
  Int32List _colors = Int32List(512);

  /// Number of sprites waiting to be drawn. A loop that writes
  /// [transforms], [rects] and [colors] itself sets it when it is done.
  int length = 0;

  static final ui.Paint _paint = ui.Paint()
    ..filterQuality = ui.FilterQuality.low;

  /// How the batch is blended onto the canvas (not how a sprite is tinted).
  ui.BlendMode blendMode = ui.BlendMode.srcOver;

  /// Four numbers per sprite: its scale, zero (no rotation), and where its
  /// left and top edge go. This is where [addDisc] and [addGlow] write,
  /// and where a loop that cannot afford a call per sprite writes
  /// directly, after it has called [reserve].
  Float32List get transforms => _transforms;

  /// Four numbers per sprite: left, top, right and bottom of its picture
  /// in the sheet.
  Float32List get rects => _rects;

  /// One 32-bit ARGB tint per sprite.
  Int32List get colors => _colors;

  /// Makes room for [sprites] more sprites.
  void reserve(int sprites) {
    final needed = length + sprites;
    if (needed <= _colors.length) return;
    var capacity = _colors.length;
    while (capacity < needed) {
      capacity *= 2;
    }
    _resize(capacity);
  }

  void _grow() => _resize(_colors.length * 2);

  void _resize(int capacity) {
    _transforms = Float32List(4 * capacity)..setAll(0, _transforms);
    _rects = Float32List(4 * capacity)..setAll(0, _rects);
    _colors = Int32List(capacity)..setAll(0, _colors);
  }

  void _add(
    Float32List source,
    int level,
    double x,
    double y,
    double halfSize,
    double scale,
    int argb,
  ) {
    if (length == _colors.length) _grow();
    final at = length * 4;
    final from = level * 4;
    final rects = _rects;
    rects[at] = source[from];
    rects[at + 1] = source[from + 1];
    rects[at + 2] = source[from + 2];
    rects[at + 3] = source[from + 3];
    // No rotation: the sprite is scaled so that its half side is
    // `halfSize`, and its center goes on (x, y).
    final transforms = _transforms;
    transforms[at] = scale;
    transforms[at + 1] = 0;
    transforms[at + 2] = x - halfSize;
    transforms[at + 3] = y - halfSize;
    _colors[length] = argb;
    length++;
  }

  /// Adds a filled disc of [radius] logical pixels at ([x], [y]).
  ///
  /// [pixelRatio] is how many physical pixels one logical pixel covers; it
  /// picks the sprite that will look sharp.
  void addDisc(
    SpriteSheet sheet,
    double x,
    double y,
    double radius,
    int argb,
    double pixelRatio,
  ) {
    final level = SpriteSheet.discLevelFor(radius * pixelRatio);
    // The sprite is the disc plus its transparent border.
    _add(
      sheet._discRects,
      level,
      x,
      y,
      radius * sheet.discHalf[level],
      radius * SpriteSheet.discScale[level],
      argb,
    );
  }

  /// Adds a halo: a disc of [radius] logical pixels blurred with a Gaussian
  /// of [sigma] logical pixels.
  void addGlow(
    SpriteSheet sheet,
    double x,
    double y,
    double radius,
    double sigma,
    int argb,
  ) {
    final level = SpriteSheet.glowLevelFor(sigma / radius);
    _add(
      sheet._glowRects,
      level,
      x,
      y,
      radius * sheet._glowExtent[level],
      radius * SpriteSheet.glowScale[level],
      argb,
    );
  }

  /// Draws everything added since the last flush.
  void flush(ui.Canvas canvas, SpriteSheet sheet) {
    final count = length;
    if (count == 0) return;
    length = 0;
    canvas.drawRawAtlas(
      sheet.image,
      Float32List.sublistView(_transforms, 0, count * 4),
      Float32List.sublistView(_rects, 0, count * 4),
      Int32List.sublistView(_colors, 0, count),
      // White sprite × per-sprite color = a tinted sprite.
      ui.BlendMode.modulate,
      null,
      _paint..blendMode = blendMode,
    );
  }
}

/// Collects textured quads — discs, halos and stretched, rotated boxes —
/// and draws them all with one `drawVertices` call.
///
/// Where [SpriteBatch] can only scale a sprite evenly, a quad can be any
/// width and height and turned to any angle, which is what rectangles and
/// tumbling confetti need.
///
/// Internal to the engine. Not re-entrant.
class QuadBatch {
  Float32List _positions = Float32List(8 * 256);
  Float32List _texture = Float32List(8 * 256);
  Int32List _colors = Int32List(4 * 256);
  Uint16List _indices = _quadIndices(256);
  int _count = 0;

  static const int _maxQuads = _maxQuadsPerCall;

  /// How the batch is blended onto the canvas (not how a sprite is tinted).
  ui.BlendMode blendMode = ui.BlendMode.srcOver;

  /// Number of quads waiting to be drawn.
  int get length => _count;

  /// Whether a particle — a halo and a disc at most — might not fit in one
  /// draw call any more; flush first.
  bool get isFull => _count >= _maxQuads - 1;

  void _grow() {
    final capacity = _colors.length ~/ 4 * 2;
    _positions = Float32List(8 * capacity)..setAll(0, _positions);
    _texture = Float32List(8 * capacity)..setAll(0, _texture);
    _colors = Int32List(4 * capacity)..setAll(0, _colors);
    _indices = _quadIndices(capacity);
  }

  /// Forgets everything added since the last flush.
  void clear() => _count = 0;

  /// Adds a quad that shows a region of another image than the sprite
  /// sheet: `source[from .. from + 3]` is its left, top, right and bottom
  /// in that image's pixels. The quad is centered on ([x], [y]) with the
  /// given half extents (a negative one mirrors it) and turned by the angle
  /// whose cosine and sine are [cosine] and [sine]. Draw it with
  /// [flushWith].
  void addQuad(
    Float32List source,
    int from,
    double x,
    double y,
    double halfWidth,
    double halfHeight,
    double cosine,
    double sine,
    int argb,
  ) =>
      _add(source, from, x, y, halfWidth, halfHeight, cosine, sine, argb);

  /// Adds a quad centered on ([x], [y]) with the given half extents, turned
  /// by the angle whose cosine and sine are [cosine] and [sine], showing
  /// the sheet region `source[from .. from + 3]`.
  void _add(
    Float32List source,
    int from,
    double x,
    double y,
    double halfWidth,
    double halfHeight,
    double cosine,
    double sine,
    int argb,
  ) {
    if (_count * 4 == _colors.length) _grow();
    final at = _count * 8;
    final left = source[from], top = source[from + 1];
    final right = source[from + 2], bottom = source[from + 3];
    // The half extents along the rotated axes.
    final ax = halfWidth * cosine, ay = halfWidth * sine;
    final bx = -halfHeight * sine, by = halfHeight * cosine;
    // One corner that is not a finite number and the canvas draws none of
    // the quads in the call. A quad whose position, size or angle is not
    // one, or is too large (see [farthestSquared]), is therefore left out,
    // as nothing is drawn for a particle like that on its own. With its
    // center and its half extents within bounds, so is every corner.
    final reach = x * x + y * y + ax * ax + ay * ay + bx * bx + by * by;
    if (!(reach < farthestSquared)) return;
    final positions = _positions;
    positions[at] = x - ax - bx; // top left
    positions[at + 1] = y - ay - by;
    positions[at + 2] = x + ax - bx; // top right
    positions[at + 3] = y + ay - by;
    positions[at + 4] = x + ax + bx; // bottom right
    positions[at + 5] = y + ay + by;
    positions[at + 6] = x - ax + bx; // bottom left
    positions[at + 7] = y - ay + by;
    final texture = _texture;
    texture[at] = left;
    texture[at + 1] = top;
    texture[at + 2] = right;
    texture[at + 3] = top;
    texture[at + 4] = right;
    texture[at + 5] = bottom;
    texture[at + 6] = left;
    texture[at + 7] = bottom;
    final colors = _colors, c = _count * 4;
    colors[c] = argb;
    colors[c + 1] = argb;
    colors[c + 2] = argb;
    colors[c + 3] = argb;
    _count++;
  }

  /// Adds a filled disc of [radius] logical pixels at ([x], [y]).
  void addDisc(
    SpriteSheet sheet,
    double x,
    double y,
    double radius,
    int argb,
    double pixelRatio,
  ) {
    final level = SpriteSheet.discLevelFor(radius * pixelRatio);
    final from = level * 4;
    final side = sheet._discRects[from + 2] - sheet._discRects[from];
    final half = radius * side / (2 * SpriteSheet.discRadius(level));
    _add(sheet._discRects, from, x, y, half, half, 1, 0, argb);
  }

  /// Adds a halo: a disc of [radius] logical pixels blurred with a Gaussian
  /// of [sigma] logical pixels.
  void addGlow(
    SpriteSheet sheet,
    double x,
    double y,
    double radius,
    double sigma,
    int argb,
  ) {
    final level = SpriteSheet.glowLevelFor(sigma / radius);
    final half = radius * sheet._glowExtent[level];
    _add(sheet._glowRects, level * 4, x, y, half, half, 1, 0, argb);
  }

  /// Adds a [width] × [height] rectangle centered on ([x], [y]) and turned
  /// by the angle whose cosine and sine are given. [rounded] softens its
  /// corners.
  void addBox(
    SpriteSheet sheet,
    double x,
    double y,
    double width,
    double height,
    double cosine,
    double sine,
    int argb,
    double pixelRatio, {
    required bool rounded,
  }) {
    final longer = width > height ? width : height;
    final level = SpriteSheet.boxLevelFor(longer * pixelRatio);
    final side = SpriteSheet.boxSides[level];
    // The sprite is the box plus its transparent border; stretch the quad
    // by the same margin so the box itself is exactly width × height.
    final grow = (side + 2 * SpriteSheet.boxPad) / side;
    _add(
      sheet._boxRects,
      ((rounded ? SpriteSheet.boxSides.length : 0) + level) * 4,
      x,
      y,
      width / 2 * grow,
      height / 2 * grow,
      cosine,
      sine,
      argb,
    );
  }

  /// Draws everything added since the last flush.
  void flush(ui.Canvas canvas, SpriteSheet sheet) {
    if (_count != 0) flushWith(canvas, _sheetPaint(sheet));
  }

  /// Draws everything added since the last flush with [paint], whose
  /// shader is the image the texture coordinates refer to.
  void flushWith(ui.Canvas canvas, ui.Paint paint) {
    final count = _count;
    if (count == 0) return;
    _count = 0;
    final vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.sublistView(_positions, 0, count * 8),
      textureCoordinates: Float32List.sublistView(_texture, 0, count * 8),
      colors: Int32List.sublistView(_colors, 0, count * 4),
      indices: Uint16List.sublistView(_indices, 0, count * 6),
    );
    canvas.drawVertices(
      vertices,
      // Image × per-vertex color: a tinted sprite, or a faded picture.
      ui.BlendMode.modulate,
      paint..blendMode = blendMode,
    );
    vertices.dispose();
  }
}

final Float64List _identity = Float64List.fromList(const [
  1,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  1,
]);

final ui.Paint _sheetShaderPaint = ui.Paint();
ui.Image? _sheetShaderImage;
ui.ImageShader? _sheetShader;

/// The paint that fills triangles with the sprite sheet: texture
/// coordinates are sheet pixels.
ui.Paint _sheetPaint(SpriteSheet sheet) {
  if (!identical(_sheetShaderImage, sheet.image)) {
    _dropSheetShader();
    _sheetShaderImage = sheet.image;
    _sheetShaderPaint.shader = _sheetShader = ui.ImageShader(
      sheet.image,
      ui.TileMode.clamp,
      ui.TileMode.clamp,
      _identity,
      filterQuality: ui.FilterQuality.low,
    );
  }
  return _sheetShaderPaint;
}

/// Lets go of the shader [_sheetPaint] made, so that the next call makes
/// one for the sheet there is then. Pictures already recorded keep the old
/// one alive for as long as they need it.
void _dropSheetShader() {
  _sheetShaderPaint.shader = null;
  _sheetShader?.dispose();
  _sheetShader = null;
  _sheetShaderImage = null;
}

/// The square of the farthest from the origin of the canvas, in logical
/// pixels, that anything in a batch may be.
///
/// One sprite or one corner at a position that is not a finite number, and
/// the canvas draws none of the batch it is in, or nothing of what follows
/// it. Positions are handed over in 32 bits, where a number that is nothing
/// special as a `double` is already infinite; so a batch leaves out
/// whatever is this far away — where it could not show anyway — and with
/// it what is infinitely far away or nowhere: compare with
/// `!(distanceSquared < farthestSquared)`, which is also true for a
/// distance that is not a number.
const double farthestSquared = 1e30;

/// The corner order of [count] quads as two triangles each.
Uint16List _quadIndices(int count) {
  final indices = Uint16List(6 * count);
  for (var q = 0; q < count; q++) {
    final v = q * 4, at = q * 6;
    indices
      ..[at] = v
      ..[at + 1] = v + 1
      ..[at + 2] = v + 2
      ..[at + 3] = v
      ..[at + 4] = v + 2
      ..[at + 5] = v + 3;
  }
  return indices;
}

/// A 16-bit index reaches 65,536 vertices: this many quads per draw call.
const int _maxQuadsPerCall = 16384;

/// Collects straight lines — the connections of a particle network — and
/// draws them as thin quads with one `drawVertices` call per 16,384 lines.
///
/// Every line has its own color and opacity. Its soft edges come from a
/// line profile in the [SpriteSheet], so it looks like an anti-aliased
/// stroke on every backend.
///
/// Internal to the engine. Not re-entrant: [begin], fill and [flush]
/// within one paint.
class LineBatch {
  Float32List _positions = Float32List(8 * 256);
  Int32List _colors = Int32List(4 * 256);

  /// Number of lines waiting to be drawn: how many [positions] and
  /// [colors] have been written.
  int length = 0;

  /// Every line of a batch shows the same strip of the sheet, so the
  /// texture coordinates only change when the stroke width does.
  Float32List _texture = Float32List(0);
  double _textureColumn = -1, _textureFrom = -1, _textureTo = -1;

  static Uint16List _indices = Uint16List(0);

  double _halfWidth = 0;
  double _coverage = 1;

  /// How the batch is blended onto the canvas.
  ui.BlendMode blendMode = ui.BlendMode.srcOver;

  /// What a stroke thinner than one physical pixel covers of the pixel it
  /// is drawn in: multiply a line's opacity by this. `1` for any wider
  /// stroke.
  double get coverage => _coverage;

  /// Starts a batch of lines [strokeWidth] logical pixels wide, on a
  /// canvas with [pixelRatio] physical pixels per logical pixel.
  void begin(SpriteSheet sheet, double strokeWidth, double pixelRatio) {
    length = 0;
    final ratio = pixelRatio > 0 ? pixelRatio : 1.0;
    var physical = strokeWidth * ratio;
    // A width of zero is a hairline: one physical pixel.
    if (!(physical > 0)) physical = 1;
    // A thinner stroke is drawn one pixel wide and fainter, as the
    // rasterizer does.
    _coverage = physical < 1 ? physical : 1;
    if (physical < 1) physical = 1;

    final level = SpriteSheet.lineLevelFor(physical);
    final top = SpriteSheet.lineTops[level];
    // The area under the profile is `top + 2` sheet pixels, and has to be
    // the stroke width on screen; the quad spans the profile end to end.
    _halfWidth = physical / (top + 2) * (top + 4) / 2 / ratio;

    final column = sheet._lineRects[level * 3];
    final from = sheet._lineRects[level * 3 + 1];
    final to = sheet._lineRects[level * 3 + 2];
    if (column != _textureColumn || from != _textureFrom || to != _textureTo) {
      _textureColumn = column;
      _textureFrom = from;
      _textureTo = to;
      _fillTexture(0);
    }
  }

  void _fillTexture(int fromQuad) {
    final texture = _texture;
    final column = _textureColumn, from = _textureFrom, to = _textureTo;
    for (var at = fromQuad * 8; at < texture.length; at += 8) {
      texture[at] = column;
      texture[at + 1] = from;
      texture[at + 2] = column;
      texture[at + 3] = from;
      texture[at + 4] = column;
      texture[at + 5] = to;
      texture[at + 6] = column;
      texture[at + 7] = to;
    }
  }

  /// Makes room for [lines] lines in all.
  void reserve(int lines) {
    if (lines * 4 > _colors.length) {
      var capacity = _colors.length ~/ 4;
      while (capacity < lines) {
        capacity *= 2;
      }
      _positions = Float32List(8 * capacity)..setAll(0, _positions);
      _colors = Int32List(4 * capacity)..setAll(0, _colors);
    }
    if (lines * 8 > _texture.length) {
      final filled = _texture.length ~/ 8;
      _texture = Float32List(_positions.length)..setAll(0, _texture);
      _fillTexture(filled);
    }
  }

  /// Half the width of the quad that stands for a line, in logical pixels:
  /// half the stroke plus the soft edge.
  double get halfWidth => _halfWidth;

  /// Four corners per line, x then y: the start of the line moved half the
  /// quad's width ([halfWidth]) to one side, the end moved to the same
  /// side, the end moved to the other side, and the start moved to the
  /// other side. The painter's loop writes them, and [colors], directly —
  /// a call per line would cost as much as the line — after [reserve], and
  /// sets [length] when it is done.
  Float32List get positions => _positions;

  /// One 32-bit ARGB color per corner, four per line.
  Int32List get colors => _colors;

  /// Draws everything added since [begin].
  void flush(ui.Canvas canvas, SpriteSheet sheet) {
    final count = length;
    if (count == 0) return;
    length = 0;
    final perCall = count < _maxQuadsPerCall ? count : _maxQuadsPerCall;
    if (_indices.length < perCall * 6) _indices = _quadIndices(perCall);
    final paint = _sheetPaint(sheet)..blendMode = blendMode;
    for (var from = 0; from < count; from += _maxQuadsPerCall) {
      final to =
          from + _maxQuadsPerCall < count ? from + _maxQuadsPerCall : count;
      final vertices = ui.Vertices.raw(
        ui.VertexMode.triangles,
        Float32List.sublistView(_positions, from * 8, to * 8),
        textureCoordinates: Float32List.sublistView(_texture, from * 8, to * 8),
        colors: Int32List.sublistView(_colors, from * 4, to * 4),
        indices: Uint16List.sublistView(_indices, 0, (to - from) * 6),
      );
      // White profile × per-line color = a tinted, soft-edged line.
      canvas.drawVertices(vertices, ui.BlendMode.modulate, paint);
      vertices.dispose();
    }
  }
}
