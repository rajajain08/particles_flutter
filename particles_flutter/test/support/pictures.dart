// Shared by the batching tests: paint a scene into a recording canvas, or
// render it to pixels and compare two renderings.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

/// A 400×300 home for a scene whose draw calls are looked at.
Widget host(Widget child) => MaterialApp(
      home: Center(child: SizedBox(width: 400, height: 300, child: child)),
    );

/// What the engine's painter sends to a canvas for the current frame.
List<RecordedInvocation> paintCalls(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(find.descendant(
    of: find.byType(Particles),
    matching: find.byType(CustomPaint),
  ));
  final canvas = TestRecordingCanvas();
  paint.painter!.paint(canvas, const Size(400, 300));
  return canvas.invocations.toList();
}

/// How often [name] was called.
int countOf(List<RecordedInvocation> calls, Symbol name) =>
    calls.where((c) => c.invocation.memberName == name).length;

/// The calls that put something on the canvas, in order.
List<Symbol> drawing(List<RecordedInvocation> calls) => [
      for (final c in calls)
        if (const {
          #drawVertices,
          #drawRawAtlas,
          #drawRawPoints,
          #drawImageRect,
          #drawCircle,
          #drawRect,
          #drawRRect,
          #drawLine,
          #drawPath,
        }.contains(c.invocation.memberName))
          c.invocation.memberName,
    ];

/// Number of sprites in every drawRawAtlas call, in order.
List<int> atlasSizes(List<RecordedInvocation> calls) => [
      for (final c in calls)
        if (c.invocation.memberName == #drawRawAtlas)
          (c.invocation.positionalArguments[3] as Int32List).length,
    ];

final GlobalKey _stage = GlobalKey();

/// Size of the box [render] draws a scene in.
const Size stageSize = Size(240, 160);

/// Renders [child] in a 240×160 black box, at [pixelRatio] pixels per
/// logical pixel, and returns the picture. A [child] with the key of the
/// one rendered before keeps its state.
Future<ui.Image> render(
  WidgetTester tester,
  Widget child, {
  double pixelRatio = 1,
}) async {
  await tester.pumpWidget(MaterialApp(
    home: Center(
      child: RepaintBoundary(
        key: _stage,
        child: ColoredBox(
          color: Colors.black,
          child: SizedBox.fromSize(size: stageSize, child: child),
        ),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 16));
  final boundary =
      _stage.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late ui.Image image;
  await tester.runAsync(
      () async => image = await boundary.toImage(pixelRatio: pixelRatio));
  return image;
}

/// How far apart two pictures are.
class Difference {
  /// Creates a comparison result.
  Difference(
      this.mean, this.worst, this.brightnessA, this.brightnessB, this.lit);

  /// Mean difference of a color channel, of 255.
  final double mean;

  /// Largest difference of a color channel, of 255.
  final int worst;

  /// Mean value of a color channel in each picture: how much light there
  /// is in it.
  final double brightnessA, brightnessB;

  /// Color channels that are not black in the first picture: whether
  /// anything was drawn at all.
  final int lit;

  /// How much brighter the second picture is than the first: 0.02 is 2 %.
  double get brightnessChange => (brightnessB - brightnessA) / brightnessA;

  @override
  String toString() => 'mean ${mean.toStringAsFixed(3)}, worst $worst, '
      'brightness ${brightnessA.toStringAsFixed(3)} vs '
      '${brightnessB.toStringAsFixed(3)}, lit $lit';
}

/// Compares [a] with [b] and disposes both. With the environment variable
/// `BATCH_DUMP` set to a directory, the two pictures are saved there as
/// `<dumpAs>_a.png` and `<dumpAs>_b.png`.
Future<Difference> compare(
  WidgetTester tester,
  ui.Image a,
  ui.Image b, [
  String? dumpAs,
]) async {
  late ByteData da, db;
  await tester.runAsync(() async {
    da = (await a.toByteData())!;
    db = (await b.toByteData())!;
    final dump = Platform.environment['BATCH_DUMP'];
    if (dump != null && dumpAs != null) {
      for (final (name, image) in [('a', a), ('b', b)]) {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$dump/${dumpAs}_$name.png')
            .writeAsBytesSync(png!.buffer.asUint8List());
      }
    }
  });
  expect(da.lengthInBytes, db.lengthInBytes);
  var total = 0, worst = 0, lit = 0, sumA = 0, sumB = 0;
  for (var i = 0; i < da.lengthInBytes; i++) {
    if (i % 4 == 3) continue;
    final x = da.getUint8(i), y = db.getUint8(i);
    final d = (x - y).abs();
    total += d;
    sumA += x;
    sumB += y;
    if (d > worst) worst = d;
    if (x > 0) lit++;
  }
  final channels = da.lengthInBytes * 3 / 4;
  a.dispose();
  b.dispose();
  return Difference(
      total / channels, worst, sumA / channels, sumB / channels, lit);
}
