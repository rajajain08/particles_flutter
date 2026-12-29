// Micro-benchmark for the engine: time per frame (simulation tick + paint
// recording, no rasterization) for a few representative scenes.
//
//   flutter test tool/benchmark.dart
//
// Uses only API that has existed since 3.0, so the same file can be run
// against an older checkout of the package to compare.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/engine.dart';
import 'package:particles_flutter/shapes.dart';

const _size = Size(1200, 800);
const _frames = 600;

Future<double> _measure(
  WidgetTester tester,
  String label,
  Widget Function() build,
) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(Directionality(
    textDirection: TextDirection.ltr,
    child: build(),
  ));
  // Warm up: init, JIT, first paints.
  for (var i = 0; i < 120; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  final watch = Stopwatch()..start();
  for (var i = 0; i < _frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  watch.stop();
  final perFrame = watch.elapsedMicroseconds / _frames / 1000;
  // ignore: avoid_print
  print(
      'BENCH | ${label.padRight(44)} | ${perFrame.toStringAsFixed(3)} ms/frame');
  return perFrame;
}

void main() {
  testWidgets('2000 drifting circles, wrap-around', (tester) async {
    final rng = Random(1);
    await _measure(
      tester,
      '2000 circles, wrap-around',
      () => Particles(
        width: _size.width,
        height: _size.height,
        boundType: BoundType.WrapAround,
        particles: List.generate(
          2000,
          (_) => CircularParticle(
            radius: 1 + rng.nextDouble() * 3,
            color: Colors.white,
            velocity: Offset(
              (rng.nextDouble() - 0.5) * 80,
              (rng.nextDouble() - 0.5) * 80,
            ),
          ),
        ),
      ),
    );
  });

  testWidgets('1000 fading circles with lifetimes', (tester) async {
    final rng = Random(2);
    await _measure(
      tester,
      '1000 circles, color+scale+fade lifetime',
      () => Particles(
        width: _size.width,
        height: _size.height,
        boundType: BoundType.WrapAround,
        particles: List.generate(
          1000,
          (_) => CircularParticle(
            radius: 2 + rng.nextDouble() * 3,
            color: Colors.amber,
            velocity: Offset(
              (rng.nextDouble() - 0.5) * 60,
              (rng.nextDouble() - 0.5) * 60,
            ),
            lifetime: 1 + rng.nextDouble() * 3,
            endColor: Colors.deepOrange,
            startScale: 0.4,
            endScale: 1.6,
            startOpacity: 0,
            endOpacity: 0,
          ),
        ),
      ),
    );
  });

  testWidgets('1000 spinning rectangles', (tester) async {
    final rng = Random(3);
    await _measure(
      tester,
      '1000 spinning rectangles',
      () => Particles(
        width: _size.width,
        height: _size.height,
        boundType: BoundType.Bounce,
        particles: List.generate(
          1000,
          (_) => RectangularParticle(
            width: 6,
            height: 10,
            color: Colors.pink,
            rotationSpeed: rng.nextDouble() * 4,
            velocity: Offset(
              (rng.nextDouble() - 0.5) * 120,
              (rng.nextDouble() - 0.5) * 120,
            ),
          ),
        ),
      ),
    );
  });

  for (final count in const [150, 500, 1500]) {
    testWidgets('$count connected dots', (tester) async {
      final rng = Random(4);
      await _measure(
        tester,
        '$count particles, connectDots',
        () => Particles(
          width: _size.width,
          height: _size.height,
          boundType: BoundType.Bounce,
          connectDots: true,
          particles: List.generate(
            count,
            (_) => CircularParticle(
              radius: 2,
              color: Colors.white,
              velocity: Offset(
                (rng.nextDouble() - 0.5) * 40,
                (rng.nextDouble() - 0.5) * 40,
              ),
            ),
          ),
        ),
      );
    });
  }
}
