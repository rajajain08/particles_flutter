// Not a benchmark: draws the same three overlapping discs with additive
// blending in different ways, to see what a rendering backend does with
// each. Run with --dart-define=ONLY=diagnostic --dart-define=SNAPSHOT=true.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../scenario.dart';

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
    scene: 'blend',
    count: 3,
    build: () => RepaintBoundary(
      child: CustomPaint(painter: _Blend(), size: Size.infinite),
    ),
  ),
];
