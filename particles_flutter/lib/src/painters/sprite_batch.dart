import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// White discs and blurred halos, rendered once into a single image, that
/// [SpriteBatch] tints and stamps on the canvas — thousands per draw call.
///
/// Internal to the engine.
class SpriteSheet {
  SpriteSheet._(
    this.image,
    this._discRects,
    this._glowRects,
    this._glowExtent,
    this._boxRects,
  );

  /// The sheet shared by every engine. Built on first use.
  static SpriteSheet get instance => _instance ??= SpriteSheet._build();
  static SpriteSheet? _instance;

  /// Drops the shared sheet so the next use builds a new one. Only tests
  /// need this.
  static void reset() {
    _instance?.image.dispose();
    _instance = null;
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
  /// stand in for without being magnified.
  static final double maxDiscRadius = _discRadii[discLevels - 1];

  /// Transparent border around each disc, so its soft edge survives
  /// filtering and neighbours do not bleed in.
  static const double _discPad = 2;

  /// Source rectangle (left, top, right, bottom) of each disc level.
  final Float32List _discRects;

  /// The smallest disc level whose radius is at least [physicalRadius].
  static int discLevelFor(double physicalRadius) {
    final radii = _discRadii;
    var level = 0;
    while (level < discLevels - 1 && radii[level] < physicalRadius) {
      level++;
    }
    return level;
  }

  // --- Halos -------------------------------------------------------------

  /// A halo is a disc blurred with a Gaussian of `sigma = ratio × radius`.
  /// Its look depends only on that ratio, so one sprite per ratio step
  /// serves halos of every size.
  static const int glowLevels = 25;

  /// Blur ratio (sigma ÷ radius) of the halo at [level]: 0.125 … 8 in
  /// quarter-octave steps, so the sprite used is never more than about 4 %
  /// off the blur asked for.
  static double glowRatio(int level) => _glowRatios[level];

  static final Float64List _glowRatios = Float64List.fromList([
    for (var i = 0; i < glowLevels; i++) 0.125 * math.pow(2, i / 4).toDouble(),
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

  /// The halo level whose blur ratio is nearest to [ratio].
  static int glowLevelFor(double ratio) {
    if (ratio <= _glowRatios[0]) return 0;
    // Ratios grow by a quarter octave per level: invert that, then round.
    final level = (4 * math.log(ratio / 0.125) / math.ln2).round();
    return level >= glowLevels ? glowLevels - 1 : level;
  }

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

  /// The box level for a rectangle whose longer side is [physicalSide].
  static int boxLevelFor(double physicalSide) {
    var level = 0;
    while (level < boxSides.length - 1 && boxSides[level] < physicalSide) {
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
    ui.Rect place(double side) {
      final cell = side.ceilToDouble();
      if (x + cell > sheetWidth) {
        x = 0;
        y += rowHeight;
        rowHeight = 0;
      }
      final rect = ui.Rect.fromLTWH(x, y, cell, cell);
      x += cell;
      if (cell > rowHeight) rowHeight = cell;
      return rect;
    }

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
          canvas.drawRRect(
            ui.RRect.fromRectXY(box, side / 8, side / 8),
            white,
          );
        }
        final at = (rounded * levels + level) * 4;
        boxRects
          ..[at] = rect.left
          ..[at + 1] = rect.top
          ..[at + 2] = rect.right
          ..[at + 3] = rect.bottom;
      }
    }

    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      sheetWidth.toInt(),
      (y + rowHeight).ceil(),
    );
    picture.dispose();
    return SpriteSheet._(image, discRects, glowRects, glowExtent, boxRects);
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
  int _count = 0;

  static final ui.Paint _paint = ui.Paint()
    ..filterQuality = ui.FilterQuality.low;

  /// How the batch is blended onto the canvas (not how a sprite is tinted).
  ui.BlendMode blendMode = ui.BlendMode.srcOver;

  /// Number of sprites waiting to be drawn.
  int get length => _count;

  void _grow() {
    final capacity = _colors.length * 2;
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
    int argb,
  ) {
    if (_count == _colors.length) _grow();
    final at = _count * 4;
    final from = level * 4;
    final left = source[from], top = source[from + 1];
    final right = source[from + 2], bottom = source[from + 3];
    final rects = _rects;
    rects[at] = left;
    rects[at + 1] = top;
    rects[at + 2] = right;
    rects[at + 3] = bottom;
    // No rotation: scale the sprite so its half side is `halfSize`, and
    // put its center on (x, y).
    final scale = 2 * halfSize / (right - left);
    final transforms = _transforms;
    transforms[at] = scale;
    transforms[at + 1] = 0;
    transforms[at + 2] = x - halfSize;
    transforms[at + 3] = y - halfSize;
    _colors[_count] = argb;
    _count++;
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
    final spriteRadius = SpriteSheet.discRadius(level);
    final from = level * 4;
    final side = sheet._discRects[from + 2] - sheet._discRects[from];
    // The sprite is the disc plus its transparent border.
    _add(sheet._discRects, level, x, y, radius * side / (2 * spriteRadius),
        argb);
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
        sheet._glowRects, level, x, y, radius * sheet._glowExtent[level], argb);
  }

  /// Draws everything added since the last flush.
  void flush(ui.Canvas canvas, SpriteSheet sheet) {
    final count = _count;
    if (count == 0) return;
    _count = 0;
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
  Uint16List _indices = _indexPattern(256);
  int _count = 0;

  /// A 16-bit index reaches 65,536 vertices: this many quads per call.
  static const int _maxQuads = 16384;

  static Uint16List _indexPattern(int quads) {
    final indices = Uint16List(6 * quads);
    for (var q = 0; q < quads; q++) {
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

  static final ui.Paint _paint = ui.Paint();
  static ui.Image? _shaderImage;

  /// How the batch is blended onto the canvas (not how a sprite is tinted).
  ui.BlendMode blendMode = ui.BlendMode.srcOver;

  /// Number of quads waiting to be drawn.
  int get length => _count;

  /// Whether the next quad would not fit in one draw call any more; flush
  /// first.
  bool get isFull => _count >= _maxQuads;

  void _grow() {
    final capacity = _colors.length ~/ 4 * 2;
    _positions = Float32List(8 * capacity)..setAll(0, _positions);
    _texture = Float32List(8 * capacity)..setAll(0, _texture);
    _colors = Int32List(4 * capacity)..setAll(0, _colors);
    _indices = _indexPattern(capacity);
  }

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
    final count = _count;
    if (count == 0) return;
    _count = 0;
    if (!identical(_shaderImage, sheet.image)) {
      _shaderImage = sheet.image;
      _paint.shader = ui.ImageShader(
        sheet.image,
        ui.TileMode.clamp,
        ui.TileMode.clamp,
        _identity,
        filterQuality: ui.FilterQuality.low,
      );
    }
    final vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.sublistView(_positions, 0, count * 8),
      textureCoordinates: Float32List.sublistView(_texture, 0, count * 8),
      colors: Int32List.sublistView(_colors, 0, count * 4),
      indices: Uint16List.sublistView(_indices, 0, count * 6),
    );
    canvas.drawVertices(
      vertices,
      // White sprite × per-vertex color = a tinted sprite.
      ui.BlendMode.modulate,
      _paint..blendMode = blendMode,
    );
    vertices.dispose();
  }

  static final Float64List _identity = Float64List.fromList(
      const [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
}
