import 'dart:collection';
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Copies of the images that the image and text particles of one particle
/// list draw, packed side by side into a single image. A run of such
/// particles — whatever mix of images, emoji and sizes — can then go to
/// the canvas as one draw call instead of one per particle.
///
/// Every copy has a transparent border one pixel wide, so that a quad
/// which shows a little more than the image samples nothing but
/// transparency around it, as drawing the image on its own does.
///
/// Internal to the engine.
class ImageAtlas {
  ImageAtlas._();

  static final Expando<ImageAtlas> _atlases =
      Expando<ImageAtlas>('particles_flutter image atlas');

  /// The atlas of [owner] — a particle list, or the burst emitter a list
  /// belongs to. It lives as long as its owner does.
  static ImageAtlas of(Object owner) => _atlases[owner] ??= ImageAtlas._();

  /// Lets go of the atlas of [owner], if it has one, and of the images in
  /// it, without waiting for the garbage collector to find them.
  static void release(Object owner) {
    _atlases[owner]?._dispose();
    _atlases[owner] = null;
  }

  void _dispose() {
    for (final source in _sources) {
      source.image.dispose();
    }
    _sources.clear();
    _cellOf.clear();
    _dropPaints();
    _image?.dispose();
    _image = null;
    _x = _y = _rowHeight = 0;
    layout++;
  }

  /// Width of the atlas in pixels.
  static const int width = 1024;

  /// The atlas grows down to this height; then images that are no longer
  /// drawn have to make room.
  static const int maxHeight = 2048;

  /// An image wider or taller than this is not copied: particles that draw
  /// it are painted one by one.
  static const int maxSide = 512;

  /// The transparent border around each copy, in pixels.
  static const int border = 1;

  /// Where each image went: its cell number, [_noRoom] or [_unfit].
  final Map<ui.Image, int> _cellOf = HashMap<ui.Image, int>.identity();

  /// Turned away because every image in the atlas was in use. Asked again
  /// after a while ([_retryAt]).
  static const int _noRoom = -1;

  /// Turned away for good: too large, or not sRGB.
  static const int _unfit = -2;

  /// The [stamp] from which images that found no room may try again; `0`
  /// when none is waiting.
  int _retryAt = 0;

  /// How many paints an image that found no room waits before it asks
  /// again: about a second.
  static const int _retryAfter = 120;

  /// More images than this that were turned away are not remembered: a
  /// scene that keeps making new ones would otherwise be kept alive here.
  static const int _maxTurnedAway = 256;

  /// The images in the atlas, by cell.
  final List<_Source> _sources = [];

  /// The paint that last asked for each cell (see [stamp]).
  Int32List _stamps = Int32List(16);

  /// Left, top, right and bottom of every cell, border included, in atlas
  /// pixels: the texture coordinates of a quad that shows the image.
  Float32List rects = Float32List(4 * 16);

  /// Width and height of the image in every cell, in its own pixels.
  Float32List sizes = Float32List(2 * 16);

  // Shelf packing: fill a row, then start the next one.
  int _x = 0, _y = 0, _rowHeight = 0;

  ui.Image? _image;
  bool _stale = false;
  ui.Paint? _smooth, _crisp;
  final List<ui.ImageShader> _shaders = [];

  /// Identifies the paint in progress. A cell asked for with the current
  /// stamp is in use and is never thrown out to make room.
  int stamp = 0;

  /// Changes whenever cells move (older images made room for a new one):
  /// texture coordinates taken before are no longer valid.
  int layout = 0;

  /// Number of images in the atlas.
  int get length => _sources.length;

  /// The cell [image] is in — it is copied in first if it is new — or a
  /// negative number if the atlas cannot hold it (too large, wide-gamut,
  /// or no room left among images that are all in use).
  int cellOf(ui.Image image) {
    final known = _cellOf[image];
    if (known != null) {
      if (known >= 0) {
        _stamps[known] = stamp;
        return known;
      }
      if (known == _unfit || _retryAt == 0 || stamp < _retryAt) return known;
      // Time to see whether something has left the scene meanwhile.
      _cellOf.removeWhere((_, cell) => cell == _noRoom);
      _retryAt = 0;
    }
    return _add(image);
  }

  int _add(ui.Image image) {
    final w = image.width + 2 * border, h = image.height + 2 * border;
    if (image.width > maxSide ||
        image.height > maxSide ||
        image.colorSpace != ui.ColorSpace.sRGB) {
      return _turnAway(image, _unfit);
    }
    if (!_fits(w, h)) {
      // Throw out what this paint has not drawn, if that is anything, and
      // try again.
      if (!_makeRoom() || !_fits(w, h)) {
        if (_retryAt == 0) _retryAt = stamp + _retryAfter;
        return _turnAway(image, _noRoom);
      }
    }
    return _place(image, _Source(image.clone()), w, h);
  }

  int _turnAway(ui.Image image, int why) {
    if (_cellOf.length - _sources.length >= _maxTurnedAway) {
      _cellOf.removeWhere((_, cell) => cell < 0);
    }
    return _cellOf[image] = why;
  }

  /// Whether the outermost pixels of the image in [cell] are known to be
  /// transparent. Such an image looks the same with the atlas's
  /// transparent border around it as it does on its own, at any size and
  /// angle; one that is opaque up to its edge does not (its edge comes out
  /// filtered where `drawImageRect` anti-aliases it).
  ///
  /// The pixels have to be read back, which takes a moment: until that is
  /// done the answer is no.
  bool hasClearEdge(int cell) {
    final source = _sources[cell];
    if (source.edge == _Source.unchecked) {
      source.edge = _Source.checking;
      source.inspect();
    }
    return source.edge == _Source.clear;
  }

  bool _fits(int w, int h) {
    if (_x + w <= width) {
      return _y + (h > _rowHeight ? h : _rowHeight) <= maxHeight;
    }
    return _y + _rowHeight + h <= maxHeight;
  }

  int _place(ui.Image key, _Source source, int w, int h) {
    if (_x + w > width) {
      _x = 0;
      _y += _rowHeight;
      _rowHeight = 0;
    }
    final cell = _sources.length;
    if (cell == _stamps.length) {
      _stamps = Int32List(cell * 2)..setAll(0, _stamps);
      rects = Float32List(cell * 8)..setAll(0, rects);
      sizes = Float32List(cell * 4)..setAll(0, sizes);
    }
    _sources.add(source);
    _stamps[cell] = stamp;
    rects
      ..[cell * 4] = _x.toDouble()
      ..[cell * 4 + 1] = _y.toDouble()
      ..[cell * 4 + 2] = (_x + w).toDouble()
      ..[cell * 4 + 3] = (_y + h).toDouble();
    sizes
      ..[cell * 2] = (w - 2 * border).toDouble()
      ..[cell * 2 + 1] = (h - 2 * border).toDouble();
    _x += w;
    if (h > _rowHeight) _rowHeight = h;
    _stale = true;
    return _cellOf[key] = cell;
  }

  /// Drops every image the current paint has not asked for and packs the
  /// rest again. Returns false, having changed nothing, when there is
  /// nothing to drop.
  bool _makeRoom() {
    final count = _sources.length;
    var unused = 0;
    for (var cell = 0; cell < count; cell++) {
      if (_stamps[cell] != stamp) unused++;
    }
    if (unused == 0) return false;

    final keys = List<ui.Image?>.filled(count, null);
    _cellOf.forEach((image, cell) {
      if (cell >= 0) keys[cell] = image;
    });
    final sources = List.of(_sources);
    final stamps = Int32List.fromList(_stamps);
    final oldRects = Float32List.fromList(rects);
    // Images that found no room are forgotten too: they may fit now.
    _cellOf.clear();
    _retryAt = 0;
    _sources.clear();
    _x = _y = _rowHeight = 0;
    for (var cell = 0; cell < count; cell++) {
      if (stamps[cell] != stamp) {
        sources[cell].image.dispose();
        continue;
      }
      _place(
        keys[cell]!,
        sources[cell],
        (oldRects[cell * 4 + 2] - oldRects[cell * 4]).toInt(),
        (oldRects[cell * 4 + 3] - oldRects[cell * 4 + 1]).toInt(),
      );
    }
    _stale = true;
    layout++;
    return true;
  }

  /// The paint that fills triangles with the atlas — texture coordinates
  /// are atlas pixels — filtered ([smooth]) or as hard pixels.
  ui.Paint paint({required bool smooth}) {
    if (_stale || _image == null) _draw();
    final existing = smooth ? _smooth : _crisp;
    if (existing != null) return existing;
    final shader = ui.ImageShader(
      _image!,
      ui.TileMode.clamp,
      ui.TileMode.clamp,
      _identity,
      filterQuality: smooth ? ui.FilterQuality.low : ui.FilterQuality.none,
    );
    _shaders.add(shader);
    final paint = ui.Paint()..shader = shader;
    if (smooth) {
      _smooth = paint;
    } else {
      _crisp = paint;
    }
    return paint;
  }

  static final ui.Paint _copy = ui.Paint()
    ..blendMode = ui.BlendMode.src
    ..filterQuality = ui.FilterQuality.none;

  static final Float64List _identity = Float64List.fromList(
      const [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);

  /// Draws the atlas image again from its sources.
  void _draw() {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    for (var cell = 0; cell < _sources.length; cell++) {
      canvas.drawImage(
        _sources[cell].image,
        ui.Offset(rects[cell * 4] + border, rects[cell * 4 + 1] + border),
        _copy,
      );
    }
    final picture = recorder.endRecording();
    // In steps, so that an atlas that is filling up is not a new size
    // every time.
    var height = 64;
    while (height < _y + _rowHeight) {
      height *= 2;
    }
    final image = picture.toImageSync(width, height);
    picture.dispose();
    // Pictures already recorded keep the old image and its shaders alive
    // for as long as they need them.
    _dropPaints();
    _image?.dispose();
    _image = image;
    _stale = false;
  }

  void _dropPaints() {
    _smooth?.shader = null;
    _crisp?.shader = null;
    _smooth = _crisp = null;
    for (final shader in _shaders) {
      shader.dispose();
    }
    _shaders.clear();
  }
}

/// One image in an [ImageAtlas].
class _Source {
  _Source(this.image);

  /// The atlas's own handle on the image, so that an image its owner
  /// disposes can still be copied when the atlas is drawn again.
  final ui.Image image;

  static const int unchecked = 0, checking = 1, clear = 2, opaque = 3;

  /// What is known about the outermost pixels of [image].
  int edge = unchecked;

  /// The faintest an edge pixel can be and still count as visible.
  static const int _visible = 4;

  /// Reads the image back and looks at its outermost pixels.
  void inspect() {
    final width = image.width, height = image.height;
    image.toByteData().then((data) {
      if (data == null || data.lengthInBytes < width * height * 4) {
        edge = opaque;
        return;
      }
      bool visible(int x, int y) =>
          data.getUint8((y * width + x) * 4 + 3) >= _visible;
      for (var x = 0; x < width; x++) {
        if (visible(x, 0) || visible(x, height - 1)) {
          edge = opaque;
          return;
        }
      }
      for (var y = 0; y < height; y++) {
        if (visible(0, y) || visible(width - 1, y)) {
          edge = opaque;
          return;
        }
      }
      edge = clear;
    }, onError: (Object _) {
      edge = opaque;
    });
  }
}
