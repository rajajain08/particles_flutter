// Not benchmarks: scenes for looking at what a rendering backend does.
// Run with --dart-define=DIAGNOSTIC=true --dart-define=ONLY=diagnostic
// --dart-define=SNAPSHOT=true.
//
// * `blend`: the same three overlapping discs with additive blending, drawn
//   in different ways.
// * `sprites`, `emoji`, `images`, `lines…`: scenes that stand still, so
//   that two runs (with and without --dart-define=PF_BATCHED=false, or of
//   two versions of the package) can be compared pixel by pixel.
// * `outside-…`: a clipped scene that lies mostly outside the window.
// * `api-cost`: what the canvas calls a batching painter relies on cost on
//   the UI thread by themselves.
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../scenario.dart';

/// The same switch as in the particles_flutter scenes: run once with
/// `--dart-define=PF_BATCHED=false` and once without, and compare the
/// pictures.
const _batched = bool.fromEnvironment('PF_BATCHED', defaultValue: true);

/// A network that does not move, so that two runs draw the same picture:
/// [count] dots joined by lines [strokeWidth] wide.
Scenario _stillNetwork(
  String name,
  int count, {
  double strokeWidth = 1.2,
  bool colored = false,
  Color? lineColor,
  BlendMode blendMode = BlendMode.srcOver,
}) =>
    Scenario(
      package: 'diagnostic',
      scene: name,
      count: count,
      build: () {
        final rng = Random(11);
        return Particles(
          batched: _batched,
          blendMode: blendMode,
          connectDots: true,
          connectionStyle:
              ConnectionStyle(strokeWidth: strokeWidth, color: lineColor),
          particles: List.generate(
            count,
            (i) => CircularParticle(
              radius: 2,
              color: colored
                  ? HSVColor.fromAHSV(0.4 + (i % 7) * 0.1,
                          (i * 37 % 360).toDouble(), 0.7, 1)
                      .toColor()
                  : Colors.white70,
              velocity: Offset.zero,
              startPosition: Offset(
                20 + rng.nextDouble() * 1240,
                20 + rng.nextDouble() * 760,
              ),
            ),
          ),
        );
      },
    );

Offset _gridSpot(int i, int columns, int rows) => Offset(
      1280 * ((i % columns) + 0.5) / columns,
      800 * ((i ~/ columns) + 0.5) / rows,
    );

/// Emoji that stay where they are, at every size, angle, scale and
/// opacity.
final _stillEmoji = Scenario(
  package: 'diagnostic',
  scene: 'emoji',
  count: 240,
  build: () => Particles(
    batched: _batched,
    particles: [
      for (var i = 0; i < 240; i++)
        TextParticle(
          text: const ['❤️', '🎉', '✨', '🔥', 'Aa', '❄️'][i % 6],
          fontSize: 14.0 + (i % 7) * 4,
          color: const Color(0xFFB3E5FC),
          velocity: Offset.zero,
          startPosition: _gridSpot(i, 20, 12),
          lifetime: 100000,
          startScale: 0.6 + (i % 5) * 0.2,
          endScale: 0.6 + (i % 5) * 0.2,
          startOpacity: 0.4 + (i % 4) * 0.2,
          endOpacity: 0.4 + (i % 4) * 0.2,
        )..rotation = i * 0.37,
    ],
  ),
);

ui.Image _block(int width, int height, Color color, double inset) {
  final recorder = ui.PictureRecorder();
  final area =
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()).deflate(inset);
  Canvas(recorder)
    ..drawRect(area, Paint()..color = color)
    ..drawOval(
      Rect.fromLTWH(area.left, area.top, area.width / 2, area.height / 2),
      Paint()..color = const Color(0xFFFFFFFF),
    );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(width, height);
  picture.dispose();
  return image;
}

List<ui.Image>? _blocks;

/// Image particles that stay where they are: pictures with and without a
/// transparent border, stretched, turned, mirrored, faded, filtered and
/// not. (The engine batches the ones with a transparent border once it
/// has read their pixels back: give the scene a second.)
final _stillImages = Scenario(
  package: 'diagnostic',
  scene: 'images',
  count: 240,
  build: () {
    final images = _blocks ??= [
      _block(48, 48, const Color(0xFF40C4FF), 4),
      _block(64, 32, const Color(0xFFFF5252), 0), // opaque to the edge
      _block(20, 28, const Color(0xFF69F0AE), 2),
      _block(96, 96, const Color(0xFFFFD740), 8),
      _block(12, 12, const Color(0xFFE040FB), 0), // small, drawn enlarged
    ];
    return Particles(
      batched: _batched,
      particles: [
        for (var i = 0; i < 240; i++)
          ImageParticle(
            // Forty-eight of each image in a row, eight of them unfiltered.
            // (Mixed one by one, the two images without a transparent
            // border, which are never batched, would break up every
            // batch.)
            particleImage: images[i ~/ 48],
            width: 18.0 + (i % 6) * 5,
            height: 14.0 + (i % 7) * 4,
            filterQuality: i % 48 >= 20 && i % 48 < 28
                ? FilterQuality.none
                : FilterQuality.low,
            color: Color.fromRGBO(255, 255, 255, 0.5 + (i % 3) * 0.25),
            velocity: Offset.zero,
            startPosition: _gridSpot(i, 20, 12),
            lifetime: 100000,
            startScale: (i % 8 == 7 ? -1 : 1) * (0.7 + (i % 4) * 0.2),
            endScale: (i % 8 == 7 ? -1 : 1) * (0.7 + (i % 4) * 0.2),
          )..rotation = i * 0.29,
      ],
    );
  },
);

/// Everything the sprite sheet draws, standing still: plain, glowing and
/// soft circles of every size, rectangles, and confetti at every stage of
/// its flip.
final _stillSprites = Scenario(
  package: 'diagnostic',
  scene: 'sprites',
  count: 1200,
  build: () {
    final rng = Random(21);
    return Particles(
      batched: _batched,
      particles: [
        for (var i = 0; i < 1200; i++)
          switch (i % 6) {
            0 || 1 => CircularParticle(
                radius: 0.4 + rng.nextDouble() * (i % 50 == 0 ? 40 : 7),
                color: HSVColor.fromAHSV(0.5 + rng.nextDouble() * 0.5,
                        rng.nextDouble() * 360, 0.6, 1)
                    .toColor(),
                velocity: Offset.zero,
                startPosition: _gridSpot(i, 40, 30),
              ),
            2 => CircularParticle(
                radius: 1 + rng.nextDouble() * 4,
                glowSigma: 1 + rng.nextDouble() * 9,
                color: const Color(0xFFE9FF8A),
                velocity: Offset.zero,
                startPosition: _gridSpot(i, 40, 30),
              ),
            3 => CircularParticle.soft(
                radius: 4 + rng.nextDouble() * 14,
                softness: 0.2 + rng.nextDouble(),
                color: const Color(0x99FF8A65),
                velocity: Offset.zero,
                startPosition: _gridSpot(i, 40, 30),
              ),
            4 => RectangularParticle(
                width: 3 + rng.nextDouble() * 22,
                height: 3 + rng.nextDouble() * 22,
                color: const Color(0xCC4FC3F7),
                velocity: Offset.zero,
                startPosition: _gridSpot(i, 40, 30),
              )..rotation = i * 0.21,
            _ => ConfettiParticle(
                width: 6 + rng.nextDouble() * 6,
                height: 9 + rng.nextDouble() * 8,
                color: const Color(0xFFFF4D6D),
                velocity: Offset.zero,
                startPosition: _gridSpot(i, 40, 30),
                flipSpeed: 0,
                flipPhase: i * 0.11,
              )..rotation = i * 0.17,
          },
      ],
    );
  },
);

/// A clipped scene most of which lies outside the window: [count]
/// particles spread over three times its width and height, so eight in
/// nine are out of sight. What leaving those out of the batch is worth.
Scenario _mostlyOutside(String name, int count, {required bool confetti}) =>
    Scenario(
      package: 'diagnostic',
      scene: name,
      count: count,
      build: () {
        final rng = Random(9);
        Offset anywhere() => Offset(
              -1280 + rng.nextDouble() * 3840,
              -800 + rng.nextDouble() * 2400,
            );
        return Particles(
          batched: _batched,
          clipBehavior: Clip.hardEdge,
          particles: List.generate(
            count,
            (i) => confetti
                ? (ConfettiParticle(
                    width: 6 + rng.nextDouble() * 4,
                    height: 9 + rng.nextDouble() * 6,
                    color: const Color(0xFF06D6A0),
                    velocity: Offset.zero,
                    startPosition: anywhere(),
                    rotationSpeed: 3,
                  ) as Particle)
                : CircularParticle(
                    radius: 1 + rng.nextDouble() * 3,
                    color: Colors.white70,
                    velocity: Offset.zero,
                    startPosition: anywhere(),
                  ),
          ),
        );
      },
    );

/// What the canvas calls a batching painter relies on cost on the UI
/// thread by themselves, with buffers that are already filled: how long
/// recording one call takes for [count] quads, sprites or lines. Printed
/// once as `BENCH_API` lines.
void _measureApiCost(int count) {
  final image = _discImage();
  final positions = Float32List(count * 8);
  final uvs = Float32List(count * 8);
  final vertexColors = Int32List(count * 4);
  final indices = Uint16List(min(count, 16384) * 6);
  final rng = Random(3);
  for (var q = 0; q < count; q++) {
    final x = rng.nextDouble() * 1200, y = rng.nextDouble() * 760;
    positions.setAll(q * 8, [x, y, x + 60, y + 2, x + 59, y + 5, x - 1, y + 3]);
    uvs.setAll(q * 8, [2, 2, 2, 2, 2, 9, 2, 9]);
    vertexColors.fillRange(q * 4, q * 4 + 4, 0x80FFFFFF);
  }
  for (var q = 0; q < indices.length ~/ 6; q++) {
    indices.setAll(
        q * 6, [q * 4, q * 4 + 1, q * 4 + 2, q * 4, q * 4 + 2, q * 4 + 3]);
  }
  final transforms = Float32List(count * 4);
  final rects = Float32List(count * 4);
  final spriteColors = Int32List(count);
  for (var q = 0; q < count; q++) {
    transforms.setAll(
        q * 4, [0.1, 0.02, rng.nextDouble() * 1200, rng.nextDouble() * 760]);
    rects.setAll(q * 4, [0, 0, 100, 8]);
    spriteColors[q] = 0x80FFFFFF;
  }
  final segments = Float32List(count * 4);
  for (var q = 0; q < count * 4; q++) {
    segments[q] = rng.nextDouble() * 760;
  }
  final shaderPaint = Paint()
    ..shader = ui.ImageShader(
        image, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage,
        filterQuality: FilterQuality.low);
  final atlasPaint = Paint()..filterQuality = FilterQuality.low;
  final linePaint = Paint()
    ..strokeWidth = 1.2
    ..color = const Color(0x80FFFFFF);

  void time(String name, void Function(Canvas canvas) draw) {
    double round() {
      const paints = 40;
      final watch = Stopwatch()..start();
      for (var i = 0; i < paints; i++) {
        final recorder = ui.PictureRecorder();
        draw(Canvas(recorder));
        recorder.endRecording().dispose();
      }
      return watch.elapsedMicroseconds / paints;
    }

    round();
    final rounds = [for (var i = 0; i < 9; i++) round()]..sort();
    // ignore: avoid_print
    print('BENCH_API $name x$count '
        '${rounds[rounds.length ~/ 2].toStringAsFixed(1)} us');
  }

  time('nothing', (canvas) {});
  time('drawVertices(pos+uv+colors+indices)', (canvas) {
    for (var from = 0; from < count; from += 16384) {
      final to = min(count, from + 16384);
      final vertices = ui.Vertices.raw(
        ui.VertexMode.triangles,
        Float32List.sublistView(positions, from * 8, to * 8),
        textureCoordinates: Float32List.sublistView(uvs, from * 8, to * 8),
        colors: Int32List.sublistView(vertexColors, from * 4, to * 4),
        indices: Uint16List.sublistView(indices, 0, (to - from) * 6),
      );
      canvas.drawVertices(vertices, BlendMode.modulate, shaderPaint);
      vertices.dispose();
    }
  });
  time('drawVertices(pos+colors+indices)', (canvas) {
    for (var from = 0; from < count; from += 16384) {
      final to = min(count, from + 16384);
      final vertices = ui.Vertices.raw(
        ui.VertexMode.triangles,
        Float32List.sublistView(positions, from * 8, to * 8),
        colors: Int32List.sublistView(vertexColors, from * 4, to * 4),
        indices: Uint16List.sublistView(indices, 0, (to - from) * 6),
      );
      canvas.drawVertices(vertices, BlendMode.dst, linePaint);
      vertices.dispose();
    }
  });
  time('drawRawAtlas', (canvas) {
    canvas.drawRawAtlas(image, transforms, rects, spriteColors,
        BlendMode.modulate, null, atlasPaint);
  });
  time('drawRawAtlas(cullRect)', (canvas) {
    canvas.drawRawAtlas(image, transforms, rects, spriteColors,
        BlendMode.modulate, const Rect.fromLTWH(0, 0, 1280, 800), atlasPaint);
  });
  time('drawRawPoints(lines) in 16 calls', (canvas) {
    final per = count ~/ 16;
    for (var b = 0; b < 16; b++) {
      canvas.drawRawPoints(
          ui.PointMode.lines,
          Float32List.sublistView(segments, b * per * 4, (b + 1) * per * 4),
          linePaint);
    }
  });
  time('fill pos+colors only', (canvas) {
    for (var q = 0; q < count; q++) {
      final at = q * 8;
      final x = segments[q * 4], y = segments[q * 4 + 1];
      positions[at] = x;
      positions[at + 1] = y;
      positions[at + 2] = x + 60;
      positions[at + 3] = y + 2;
      positions[at + 4] = x + 59;
      positions[at + 5] = y + 5;
      positions[at + 6] = x - 1;
      positions[at + 7] = y + 3;
      final c = q * 4;
      vertexColors[c] = 0x80FFFFFF;
      vertexColors[c + 1] = 0x80FFFFFF;
      vertexColors[c + 2] = 0x80FFFFFF;
      vertexColors[c + 3] = 0x80FFFFFF;
    }
  });
}

ui.Image? _disc;
ui.Image _discImage() => _disc ??= () {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawCircle(
          const Offset(64, 64), 60, Paint()..color = const Color(0xFFFFFFFF));
      return recorder.endRecording().toImageSync(128, 128);
    }();

const _colors = [Color(0xFFFF0000), Color(0xFF00FF00), Color(0xFF0000FF)];
const _offsets = [Offset(-40, 20), Offset(40, 20), Offset(0, -50)];

class _Blend extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final image = _discImage();
    for (var mode = 0; mode < 2; mode++) {
      final blend = mode == 0 ? BlendMode.plus : BlendMode.srcOver;
      final y = 200.0 + mode * 380;

      // 1. Plain circles.
      for (var i = 0; i < 3; i++) {
        canvas.drawCircle(
          Offset(200, y) + _offsets[i],
          80,
          Paint()
            ..color = _colors[i]
            ..blendMode = blend,
        );
      }

      // 2. drawRawAtlas, tinted per sprite.
      final transforms = Float32List(12), rects = Float32List(12);
      final colors = Int32List(3);
      for (var i = 0; i < 3; i++) {
        final c = Offset(520, y) + _offsets[i];
        const scale = 160 / 128;
        transforms
          ..[i * 4] = scale
          ..[i * 4 + 1] = 0
          ..[i * 4 + 2] = c.dx - 80
          ..[i * 4 + 3] = c.dy - 80;
        rects
          ..[i * 4] = 0
          ..[i * 4 + 1] = 0
          ..[i * 4 + 2] = 128
          ..[i * 4 + 3] = 128;
        colors[i] = _colors[i].toARGB32();
      }
      canvas.drawRawAtlas(image, transforms, rects, colors, BlendMode.modulate,
          null, Paint()..blendMode = blend);

      // 3. drawVertices with the image as a shader, tinted per vertex.
      final positions = Float32List(24), uvs = Float32List(24);
      final vertexColors = Int32List(12);
      final indices = Uint16List(18);
      for (var i = 0; i < 3; i++) {
        final c = Offset(840, y) + _offsets[i];
        final p = [
          c + const Offset(-80, -80),
          c + const Offset(80, -80),
          c + const Offset(80, 80),
          c + const Offset(-80, 80),
        ];
        const t = [
          Offset(0, 0),
          Offset(128, 0),
          Offset(128, 128),
          Offset(0, 128)
        ];
        for (var v = 0; v < 4; v++) {
          positions[i * 8 + v * 2] = p[v].dx;
          positions[i * 8 + v * 2 + 1] = p[v].dy;
          uvs[i * 8 + v * 2] = t[v].dx;
          uvs[i * 8 + v * 2 + 1] = t[v].dy;
          vertexColors[i * 4 + v] = _colors[i].toARGB32();
        }
        indices.setAll(
            i * 6, [i * 4, i * 4 + 1, i * 4 + 2, i * 4, i * 4 + 2, i * 4 + 3]);
      }
      canvas.drawVertices(
        ui.Vertices.raw(ui.VertexMode.triangles, positions,
            textureCoordinates: uvs, colors: vertexColors, indices: indices),
        BlendMode.modulate,
        Paint()
          ..blendMode = blend
          ..shader = ui.ImageShader(
              image, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage,
              filterQuality: FilterQuality.low),
      );

      // 4. drawRawAtlas inside a layer that is added to what is below.
      canvas.saveLayer(null, Paint()..blendMode = blend);
      for (var i = 0; i < 3; i++) {
        final c = Offset(1120, y) + _offsets[i];
        canvas.drawRawAtlas(
            image,
            Float32List.fromList([160 / 128, 0, c.dx - 80, c.dy - 80]),
            Float32List.fromList([0, 0, 128, 128]),
            Int32List.fromList([_colors[i].toARGB32()]),
            BlendMode.modulate,
            null,
            Paint());
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Blend oldDelegate) => true;
}

/// Top row: BlendMode.plus. Bottom row: srcOver. Columns: drawCircle,
/// drawRawAtlas, drawVertices, drawRawAtlas in a layer.
final diagnosticScenarios = <Scenario>[
  Scenario(
    package: 'diagnostic',
    scene: 'api-cost',
    count: 17000,
    build: () {
      _measureApiCost(17000);
      return const SizedBox();
    },
  ),
  _mostlyOutside('outside-circles', 20000, confetti: false),
  _mostlyOutside('outside-confetti', 5000, confetti: true),
  _stillSprites,
  _stillEmoji,
  _stillImages,
  _stillNetwork('lines', 300),
  _stillNetwork('lines-hairline', 300, strokeWidth: 0),
  _stillNetwork('lines-thin', 300, strokeWidth: 0.4),
  _stillNetwork('lines-one', 300, strokeWidth: 1),
  _stillNetwork('lines-wide', 300, strokeWidth: 3),
  _stillNetwork('lines-colored', 300, colored: true),
  _stillNetwork('lines-styled', 300,
      lineColor: const Color(0x8040C4FF), blendMode: BlendMode.plus),
  Scenario(
    package: 'diagnostic',
    scene: 'blend',
    count: 3,
    build: () => RepaintBoundary(
      child: CustomPaint(painter: _Blend(), size: Size.infinite),
    ),
  ),
];
