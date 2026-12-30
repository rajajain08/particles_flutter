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
/// An image is not copied the moment it is first drawn. It has to be drawn
/// in two paints in a row first (a scene that makes a new image for every
/// frame would otherwise fill the atlas with images nobody draws again),
/// and its outermost pixels have to be transparent, which takes a moment
/// to find out: with the atlas's transparent border around it such an
/// image looks the same from the atlas as it does on its own, at any size
/// and angle. One that is opaque up to its edge does not — `drawImageRect`
/// gives it an anti-aliased edge, the atlas a filtered (or, unfiltered, a
/// jagged) one — so it is never drawn from the atlas and takes no room in
/// it. Until an image is in the atlas, and if it never gets there, the
/// particles that draw it paint themselves.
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

  /// Hands the atlas of [from], if it has one, over to [to], which takes
  /// its place — a burst emitter built anew by every `build`, say: its
  /// images are the ones its predecessor drew, and need not be copied and
  /// looked at all over again. An atlas [to] already had is let go of.
  static void transfer(Object from, Object to) {
    if (identical(from, to)) return;
    final atlas = _atlases[from];
    if (atlas == null) return;
    _atlases[from] = null;
    _atlases[to]?._dispose();
    _atlases[to] = atlas;
  }

  void _dispose() {
    for (final source in _sources) {
      source.image?.dispose();
    }
    for (final source in _waiting.values) {
      source.image?.dispose();
    }
    _sources.clear();
    _waiting.clear();
    _cellOf.clear();
    _seenNow.clear();
    _seenBefore.clear();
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

  /// Where each image went: its cell number, or [_notYet] for one that is
  /// in [_waiting]. An image seen for the first time is in neither (see
  /// [_seenNow]).
  final Map<ui.Image, int> _cellOf = HashMap<ui.Image, int>.identity();

  /// What [cellOf] answers for an image that is not in the atlas: not yet,
  /// or not ever.
  static const int _notYet = -1;

  /// The images that have been drawn in two paints in a row but are not in
  /// the atlas: their edge is still being read, they are waiting for room,
  /// or they have been turned away for good (too large, not sRGB, opaque
  /// up to the edge).
  final Map<ui.Image, _Source> _waiting = HashMap<ui.Image, _Source>.identity();

  /// The images that were asked for for the first time in this paint and
  /// in the one before it. One that is asked for in both is taken in.
  Set<ui.Image> _seenNow = HashSet<ui.Image>.identity();
  Set<ui.Image> _seenBefore = HashSet<ui.Image>.identity();

  /// How many paints an image that found no room waits before it asks
  /// again, and how many paints an image can go undrawn before the atlas
  /// forgets it: about two seconds.
  static const int _patience = 120;

  /// The images in the atlas, by cell.
  final List<_Source> _sources = [];

  /// The paint that last asked for each cell (see [stamp]). Paints are
  /// counted for as long as the atlas lives, which a 32-bit number would
  /// not do: at one count per frame it starts over after a year, and
  /// every cell would look unused.
  List<int> _stamps = List<int>.filled(16, 0);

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

  /// The number of the paint in progress, counted from the first this
  /// atlas took part in ([beginPaint] counts). A cell asked for with the
  /// current stamp is in use and is never thrown out to make room.
  int stamp = 0;

  /// What the painter calls the paint in progress.
  int _paintId = -1;

  /// The [stamp] at which the atlas last looked for what is no longer
  /// drawn.
  int _tidiedAt = 0;

  /// Changes whenever cells move (older images made room for a new one):
  /// texture coordinates taken before are no longer valid.
  int layout = 0;

  /// Number of images in the atlas.
  int get length => _sources.length;

  /// Tells the atlas that a paint begins. [id] is any number that differs
  /// from one paint to the next; called again with the same one (a second
  /// run of images in the same list) it does nothing.
  ///
  /// Call it before anything is taken from the atlas: now and then it
  /// drops what has not been drawn for a while, and cells move.
  void beginPaint(int id) {
    if (id == _paintId) return;
    _paintId = id;
    stamp++;
    // What was new in the paint before last and did not come back in the
    // last one starts over.
    final seen = _seenBefore..clear();
    _seenBefore = _seenNow;
    _seenNow = seen;
    if (stamp - _tidiedAt >= _patience) {
      _tidiedAt = stamp;
      _forgetUndrawn(stamp - _patience);
    }
  }

  /// The cell [image] is in, or a negative number if it is not in the
  /// atlas: it is new, its edge is being looked at or is opaque, it is too
  /// large or wide-gamut, or there is no room left among images that are
  /// all in use.
  ///
  /// [clearEdged] says that the outermost pixels of the image are known to
  /// be transparent (a picture of text always has a margin), so that
  /// nobody has to look.
  int cellOf(ui.Image image, {required bool clearEdged}) {
    final known = _cellOf[image];
    if (known != null) {
      if (known >= 0) {
        _stamps[known] = stamp;
        return known;
      }
      return _admit(image, _waiting[image]!);
    }
    if (_seenNow.contains(image)) return _notYet;
    if (!_seenBefore.remove(image)) {
      _seenNow.add(image);
      return _notYet;
    }

    // Drawn in the last paint and in this one: it is here to stay.
    _cellOf[image] = _notYet;
    if (image.width > maxSide ||
        image.height > maxSide ||
        image.colorSpace != ui.ColorSpace.sRGB) {
      _waiting[image] = _Source(null, stamp)..edge = _Source.unfit;
      return _notYet;
    }
    // The atlas's own handle, so that an image its owner disposes can
    // still be read, and copied whenever the atlas is drawn again.
    final source = _waiting[image] = _Source(image.clone(), stamp);
    if (!clearEdged) {
      source.inspect();
      return _notYet;
    }
    source.edge = _Source.clear;
    return _admit(image, source);
  }

  /// Gives a waiting image a cell if it may have one and there is room.
  int _admit(ui.Image image, _Source source) {
    source.asked = stamp;
    final edge = source.edge;
    if (edge != _Source.clear) {
      if (edge == _Source.opaque) {
        // Found out since it was last asked for. It is only remembered
        // from here on, so that it is not read again.
        source.image?.dispose();
        source.image = null;
        source.edge = _Source.unfit;
      }
      return _notYet;
    }
    if (stamp < source.retryAt) return _notYet;
    final copy = source.image!;
    final w = copy.width + 2 * border, h = copy.height + 2 * border;
    // If it does not fit: throw out what this paint has not drawn, if that
    // is anything, and try again.
    if (!_fits(w, h) && !(_repack(stamp) && _fits(w, h))) {
      source.retryAt = stamp + _patience;
      return _notYet;
    }
    _waiting.remove(image);
    return _place(image, source, w, h);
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
      _stamps = List<int>.filled(cell * 2, 0)..setAll(0, _stamps);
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

  /// Forgets what no paint since [oldest] has asked for: images in the
  /// atlas, and images that are waiting or were turned away. A scene that
  /// swaps its images now and then would otherwise carry every one it
  /// ever drew, long after their owners disposed them.
  void _forgetUndrawn(int oldest) {
    _waiting.removeWhere((image, source) {
      if (source.asked >= oldest) return false;
      source.image?.dispose();
      _cellOf.remove(image);
      return true;
    });
    _repack(oldest);
  }

  /// Drops every image that no paint since [oldest] has asked for — with
  /// the current [stamp], every image this paint has not drawn — and packs
  /// the rest again. Returns false, having changed nothing, when there is
  /// nothing to drop.
  bool _repack(int oldest) {
    final count = _sources.length;
    var unused = 0;
    for (var cell = 0; cell < count; cell++) {
      if (_stamps[cell] < oldest) unused++;
    }
    if (unused == 0) return false;

    final keys = List<ui.Image?>.filled(count, null);
    _cellOf.forEach((image, cell) {
      if (cell >= 0) keys[cell] = image;
    });
    final sources = List.of(_sources);
    final stamps = List.of(_stamps);
    final oldRects = Float32List.fromList(rects);
    _sources.clear();
    _x = _y = _rowHeight = 0;
    for (var cell = 0; cell < count; cell++) {
      final key = keys[cell]!;
      if (stamps[cell] < oldest) {
        sources[cell].image?.dispose();
        _cellOf.remove(key);
        continue;
      }
      final moved = _place(
        key,
        sources[cell],
        (oldRects[cell * 4 + 2] - oldRects[cell * 4]).toInt(),
        (oldRects[cell * 4 + 3] - oldRects[cell * 4 + 1]).toInt(),
      );
      _stamps[moved] = stamps[cell];
    }
    // Images that found no room may fit now.
    for (final source in _waiting.values) {
      source.retryAt = 0;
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
        _sources[cell].image!,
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

/// One image an [ImageAtlas] holds, or is thinking about.
class _Source {
  _Source(this.image, this.asked);

  /// The atlas's own handle on the image, so that an image its owner
  /// disposes can still be copied when the atlas is drawn again; `null`
  /// for an image that was turned away.
  ui.Image? image;

  /// The [ImageAtlas.stamp] of the paint that last asked for the image,
  /// for as long as it is waiting.
  int asked;

  /// The [ImageAtlas.stamp] from which an image that found no room may
  /// try again.
  int retryAt = 0;

  /// What is known about the outermost pixels of [image]: they are being
  /// read, they are transparent, or they are not. [unfit] is an image that
  /// will never be in the atlas, for that or another reason.
  static const int checking = 0, clear = 1, opaque = 2, unfit = 3;

  /// One of [checking], [clear], [opaque] and [unfit].
  int edge = checking;

  /// The faintest an edge pixel can be and still count as visible.
  static const int _visible = 4;

  /// Reads the image back and looks at its outermost pixels. That takes a
  /// moment; [edge] says when it is done.
  void inspect() {
    final image = this.image!;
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
