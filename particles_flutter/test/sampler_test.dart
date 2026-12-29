import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

void main() {
  testWidgets('samples non-empty points from text', (tester) async {
    late List<Offset> points;
    await tester.runAsync(() async {
      points = await ParticleShapeSampler.fromText(
        'HI',
        style: const TextStyle(fontSize: 80, color: Colors.white),
        step: 3,
      );
    });
    expect(points, isNotEmpty);
    for (final p in points) {
      expect(p.dx.isFinite, true);
      expect(p.dy.isFinite, true);
    }
  });

  testWidgets('maxPoints caps result', (tester) async {
    late List<Offset> points;
    await tester.runAsync(() async {
      points = await ParticleShapeSampler.fromText(
        'WORLD',
        style: const TextStyle(fontSize: 120, color: Colors.white),
        step: 2,
        maxPoints: 50,
      );
    });
    expect(points.length, lessThanOrEqualTo(50));
  });

  testWidgets('empty text returns empty list', (tester) async {
    late List<Offset> points;
    await tester.runAsync(() async {
      points = await ParticleShapeSampler.fromText('');
    });
    expect(points, isEmpty);
  });

  testWidgets('a seeded random makes the thinning reproducible',
      (tester) async {
    late List<Offset> a, b;
    await tester.runAsync(() async {
      Future<List<Offset>> sample() => ParticleShapeSampler.fromText(
            'SEED',
            step: 2,
            maxPoints: 40,
            random: Random(9),
          );
      a = await sample();
      b = await sample();
    });
    expect(a, hasLength(40));
    expect(a, equals(b));
  });

  testWidgets('offset shifts every point', (tester) async {
    late List<Offset> plain, shifted;
    await tester.runAsync(() async {
      plain = await ParticleShapeSampler.fromText('X', step: 3);
      shifted = await ParticleShapeSampler.fromText('X',
          step: 3, offset: const Offset(100, 50));
    });
    expect(shifted, hasLength(plain.length));
    expect(shifted.first, plain.first + const Offset(100, 50));
  });

  testWidgets('fromIcon samples an icon glyph', (tester) async {
    late List<Offset> points;
    await tester.runAsync(() async {
      points = await ParticleShapeSampler.fromIcon(Icons.favorite,
          size: 100, step: 4);
    });
    expect(points, isNotEmpty);
    for (final p in points) {
      expect(p.dx, inInclusiveRange(0, 101));
      expect(p.dy, inInclusiveRange(0, 101));
    }
  });

  testWidgets('fromImage samples only the opaque pixels', (tester) async {
    late List<Offset> points;
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      // Left half opaque, right half untouched (transparent).
      Canvas(recorder).drawRect(
          const Rect.fromLTWH(0, 0, 20, 40), Paint()..color = Colors.white);
      final picture = recorder.endRecording();
      final image = await picture.toImage(40, 40);
      picture.dispose();
      points = await ParticleShapeSampler.fromImage(image, step: 2);
      image.dispose();
    });
    expect(points, hasLength(10 * 20));
    expect(points.every((p) => p.dx < 20), isTrue);
  });

  test('centered() centers the bounding box of the points', () {
    final points = [
      const Offset(0, 0),
      const Offset(100, 0),
      const Offset(100, 40),
    ];
    final centered =
        ParticleShapeSampler.centered(points, const Size(300, 200));
    expect(centered.first, const Offset(100, 80));
    expect(centered.last, const Offset(200, 120));
    expect(ParticleShapeSampler.centered(const [], const Size(1, 1)), isEmpty);
  });

  testWidgets('sampled points make a particle shape that stays put',
      (tester) async {
    late List<Offset> points;
    await tester.runAsync(() async {
      points = await ParticleShapeSampler.fromText('GO', step: 4);
    });
    final particles = [
      for (final point in points)
        CircularParticle(
          radius: 1,
          color: Colors.white,
          velocity: Offset.zero,
          startPosition: point,
        ),
    ];
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Particles(particles: particles),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect([for (final p in particles) p.position], equals(points));
  });
}
