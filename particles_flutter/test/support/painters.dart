// Shared by the tests that drive the engine's painter by hand: record what
// it sends to a canvas, or let it paint a real one and look at the pixels.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';
import 'package:particles_flutter/src/component/particle_line.dart';
import 'package:particles_flutter/src/painters/image_atlas.dart';
import 'package:particles_flutter/src/painters/particle_painter.dart';

import 'pictures.dart';

/// What [painter] sends to a canvas of [stageSize].
List<RecordedInvocation> record(ParticlePainter painter) {
  final canvas = TestRecordingCanvas();
  painter.paint(canvas, stageSize);
  return canvas.invocations.toList();
}

/// The picture [painter] paints over [backdrop] on a canvas of [stageSize],
/// at [pixelRatio] pixels per logical pixel. It is made to paint [paints]
/// times and the last picture is kept: text and images are only batched
/// from their second paint on.
Future<ui.Image> shoot(
  WidgetTester tester,
  ParticlePainter painter, {
  double pixelRatio = 1,
  int paints = 1,
  Color backdrop = Colors.black,
}) async {
  late ui.Picture picture;
  for (var i = 0; i < paints; i++) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawPaint(Paint()..color = backdrop)
      ..scale(pixelRatio);
    painter.paint(canvas, stageSize);
    final recorded = recorder.endRecording();
    if (i == paints - 1) {
      picture = recorded;
    } else {
      recorded.dispose();
    }
  }
  late ui.Image image;
  await tester.runAsync(() async => image = await picture.toImage(
        (stageSize.width * pixelRatio).round(),
        (stageSize.height * pixelRatio).round(),
      ));
  picture.dispose();
  return image;
}

/// Paints the scene that [particles] (and [lines], between those particles)
/// build twice over — one by one, then batched — and compares the two
/// pictures: the first is the one drawn one by one.
Future<Difference> batchedAgainstPlain(
  WidgetTester tester,
  List<Particle> Function() particles, {
  List<ParticleLine> Function(List<Particle> particles)? lines,
  double pixelRatio = 1,
  int paints = 1,
  BlendMode blendMode = BlendMode.srcOver,
  Color backdrop = Colors.black,
}) async {
  Future<ui.Image> picture({required bool batched}) async {
    final scene = particles();
    final image = await shoot(
      tester,
      ParticlePainter(
        particles: scene,
        lines: lines?.call(scene) ?? const [],
        batched: batched,
        blendMode: blendMode,
        devicePixelRatio: pixelRatio,
      ),
      pixelRatio: pixelRatio,
      paints: paints,
      backdrop: backdrop,
    );
    // The copies of the images and of the text the scene drew.
    ImageAtlas.release(scene);
    return image;
  }

  return compare(
      tester, await picture(batched: false), await picture(batched: true));
}
