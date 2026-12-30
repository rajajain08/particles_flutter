// Leaving out what lies outside a clipped canvas: batched particles and
// lines that nobody could see are not written to the batch, and anything
// that shows by so much as its soft edge still is.
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';
import 'package:particles_flutter/src/component/particle_line.dart';
import 'package:particles_flutter/src/painters/particle_painter.dart';

import 'support/pictures.dart';

const _size = Size(240, 160);

List<RecordedInvocation> _paint(ParticlePainter painter) {
  final canvas = TestRecordingCanvas();
  painter.paint(canvas, _size);
  return canvas.invocations.toList();
}

CircularParticle _dot(Offset at, {double radius = 2, double glow = 0}) =>
    CircularParticle(
      radius: radius,
      glowSigma: glow,
      color: Colors.white,
      velocity: Offset.zero,
      startPosition: at,
    );

/// A picture with a transparent border, big enough never to be drawn
/// enlarged.
ui.Image _picture() {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(const Rect.fromLTWH(4, 4, 88, 88),
      Paint()..color = const Color(0xFF40C4FF));
  final picture = recorder.endRecording();
  final image = picture.toImageSync(96, 96);
  picture.dispose();
  return image;
}

/// Particles of every batchable kind scattered over the canvas and a wide
/// margin around it, with lines between some of them.
({List<Particle> particles, List<ParticleLine> lines}) _scene(
  int seed,
  ui.Image image,
) {
  final rng = Random(seed);
  Offset anywhere() => Offset(
        -90 + rng.nextDouble() * (_size.width + 180),
        -90 + rng.nextDouble() * (_size.height + 180),
      );
  double turn() => rng.nextDouble() * 6.3;
  // Shapes a sprite can show, so that all of them stay in their batch: a
  // halo neither much tighter nor much wider than its circle, a rectangle
  // that is no streak, corners no rounder than a fifth of a side.
  CircularParticle glowing(double radius, {required bool scaled}) =>
      CircularParticle(
        radius: radius,
        glowSigma: radius * (0.4 + rng.nextDouble() * 0.9),
        color: Colors.white,
        velocity: Offset.zero,
        startPosition: anywhere(),
        lifetime: scaled ? 1000 : null,
        startScale: scaled ? 0.5 + rng.nextDouble() * 2 : 1,
        endScale: 1,
      );
  RectangularParticle oblong(double width) => RectangularParticle(
        width: width,
        height: width * (0.45 + rng.nextDouble() * 1.7),
        color: const Color(0xFF69F0AE),
        velocity: Offset.zero,
        startPosition: anywhere(),
      );
  final particles = <Particle>[
    // Sprites: plain, glowing and soft circles.
    for (var i = 0; i < 80; i++)
      if (i % 4 == 3)
        CircularParticle.soft(
          radius: 3 + rng.nextDouble() * 14,
          softness: 0.3 + rng.nextDouble(),
          color: const Color(0xFFFFAB40),
          velocity: Offset.zero,
          startPosition: anywhere(),
        )
      else if (i.isEven)
        CircularParticle(
          radius: 0.5 + rng.nextDouble() * 9,
          color: Colors.white,
          velocity: Offset.zero,
          startPosition: anywhere(),
          lifetime: 1000,
          startScale: 0.5 + rng.nextDouble() * 2,
          endScale: 1,
        )
      else
        glowing(0.5 + rng.nextDouble() * 9, scaled: true),
    // Quads: rectangles, confetti and the circles among them.
    for (var i = 0; i < 90; i++)
      if (i % 3 == 0)
        oblong(2 + rng.nextDouble() * 40)..rotation = turn()
      else if (i % 3 == 1)
        ConfettiParticle(
          width: 5 + rng.nextDouble() * 20,
          height: 6 + rng.nextDouble() * 20,
          color: const Color(0xFFFF4081),
          velocity: Offset.zero,
          startPosition: anywhere(),
          flipSpeed: 0,
          flipPhase: turn(),
        )..rotation = turn()
      else
        glowing(1 + rng.nextDouble() * 6, scaled: false),
    // Something that paints itself, to end the run.
    TriangularParticle(
      width: 6,
      height: 6,
      color: Colors.white,
      velocity: Offset.zero,
      startPosition: const Offset(20, 20),
    ),
    // Images and text.
    for (var i = 0; i < 70; i++)
      if (i.isEven)
        ImageParticle(
          particleImage: image,
          width: 4 + rng.nextDouble() * 24,
          height: 4 + rng.nextDouble() * 24,
          color: Colors.white,
          velocity: Offset.zero,
          startPosition: anywhere(),
        )..rotation = turn()
      else
        TextParticle(
          text: const ['Ab', '#', 'Wy'][i % 3],
          fontSize: 10 + rng.nextDouble() * 20,
          velocity: Offset.zero,
          startPosition: anywhere(),
        )..rotation = turn(),
  ];
  const style = ConnectionStyle(maxDistance: 200, strokeWidth: 3);
  final lines = <ParticleLine>[
    for (var i = 0; i + 7 < particles.length; i += 2)
      ParticleLine(
        particles[i],
        particles[i + 7],
        (particles[i].position - particles[i + 7].position).distance,
        style,
      ),
  ];
  return (particles: particles, lines: lines);
}

void main() {
  test(
      'far outside a clipped canvas, a sprite is left out; at its edge, '
      'never', () {
    final inside = [
      const Offset(120, 80),
      // The center is outside; the disc, or just its soft edge, is not.
      const Offset(-1.5, 80),
      const Offset(241.9, 80),
      const Offset(120, -2.4),
      const Offset(120, 162.4),
      const Offset(-2, -2),
    ];
    final outside = [
      const Offset(-40, 80),
      const Offset(300, 80),
      const Offset(120, -40),
      const Offset(120, 500),
      const Offset(-1000, -1000),
    ];
    final particles = <Particle>[
      for (var i = 0; i < 7; i++) ...[
        for (final at in inside) _dot(at),
        for (final at in outside) _dot(at),
      ],
    ];
    final all = _paint(ParticlePainter(particles: particles, lines: const []));
    expect(atlasSizes(all), [particles.length]);
    final culled = _paint(
        ParticlePainter(particles: particles, lines: const [], clipped: true));
    expect(atlasSizes(culled), [7 * inside.length]);
    // Those that are left are the ones at and inside the edge, in order.
    final transforms = culled
        .singleWhere((c) => c.invocation.memberName == #drawRawAtlas)
        .invocation
        .positionalArguments[1] as Float32List;
    final rects = culled
        .singleWhere((c) => c.invocation.memberName == #drawRawAtlas)
        .invocation
        .positionalArguments[2] as Float32List;
    for (var i = 0; i < inside.length; i++) {
      final half = transforms[i * 4] * (rects[i * 4 + 2] - rects[i * 4]) / 2;
      expect(transforms[i * 4 + 2] + half, closeTo(inside[i].dx, 0.01));
      expect(transforms[i * 4 + 3] + half, closeTo(inside[i].dy, 0.01));
    }
  });

  test('a halo that reaches into the canvas keeps its particle', () {
    final particles = <Particle>[
      for (var i = 0; i < 40; i++)
        // 30 px outside: the disc is long gone, a wide halo is not.
        _dot(Offset(-30, 10.0 + i * 3), glow: i.isEven ? 12 : 0.5),
    ];
    final culled = _paint(
        ParticlePainter(particles: particles, lines: const [], clipped: true));
    // Halo and disc for each of the twenty with a wide blur.
    expect(atlasSizes(culled), [40]);
  });

  test('without a clip nothing is left out, however far away', () {
    final particles = <Particle>[
      for (var i = 0; i < 40; i++) _dot(Offset(-5000.0 - i, 9000)),
    ];
    final calls =
        _paint(ParticlePainter(particles: particles, lines: const []));
    expect(atlasSizes(calls), [40]);
  });

  test('lines with both ends past the same edge are left out', () {
    final a = _dot(const Offset(-50, 20)), b = _dot(const Offset(-20, 140));
    final c = _dot(const Offset(120, 80)), d = _dot(const Offset(300, 80));
    const style = ConnectionStyle(maxDistance: 1000, strokeWidth: 2);
    final lines = [
      for (var i = 0; i < 30; i++) ...[
        ParticleLine(a, b, 100, style), // both left of the canvas
        ParticleLine(a, c, 100, style), // comes in from the left
        ParticleLine(a, d, 100, style), // crosses it, both ends outside
      ],
    ];
    var calls = _paint(
        ParticlePainter(particles: const [], lines: lines, clipped: true));
    expect(countOf(calls, #drawVertices), 1);
    expect(ParticlePainter.debugBatchedLineCount, 90);
    expect(ParticlePainter.debugDrawnLineQuads, 60);
    // Without a clip, all of them.
    calls = _paint(ParticlePainter(particles: const [], lines: lines));
    expect(countOf(calls, #drawVertices), 1);
    expect(ParticlePainter.debugDrawnLineQuads, 90);
  });

  testWidgets(
      'a clipped scene is pixel for pixel the same with and without '
      'culling', (tester) async {
    final image = _picture();
    addTearDown(image.dispose);
    for (final seed in [1, 2, 3]) {
      final scene = _scene(seed, image);
      // Image particles are batched once the edge of their image has been
      // read back, which the second paint that draws it asks for and which
      // takes real time.
      for (var i = 0; i < 2; i++) {
        _paint(ParticlePainter(
            particles: scene.particles,
            lines: scene.lines,
            devicePixelRatio: 1));
      }
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)));
      Widget stage({required bool clipped}) => ClipRect(
            key: ValueKey('$seed $clipped'),
            child: CustomPaint(
              size: _size,
              painter: ParticlePainter(
                particles: scene.particles,
                lines: scene.lines,
                clipped: clipped,
                devicePixelRatio: 1,
              ),
            ),
          );
      final everything = await render(tester, stage(clipped: false));
      final culled = await render(tester, stage(clipped: true));
      // What the culling painter sent is less...
      final full = _paint(ParticlePainter(
          particles: scene.particles, lines: scene.lines, devicePixelRatio: 1));
      final less = _paint(ParticlePainter(
          particles: scene.particles,
          lines: scene.lines,
          clipped: true,
          devicePixelRatio: 1));
      expect(atlasSizes(less).first, lessThan(atlasSizes(full).first));
      expect(countOf(less, #drawImageRect), 0, reason: 'images are batched');
      // ...and what is on the canvas is exactly the same.
      final d = await compare(tester, everything, culled, 'culled_$seed');
      expect(d.lit, greaterThan(20000), reason: 'something was drawn');
      expect(d.worst, 0, reason: 'seed $seed: $d');
    }
  });
}
