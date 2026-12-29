import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

Future<ui.Image> _solidImage(WidgetTester tester) async {
  late ui.Image image;
  await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
        .drawRect(const Rect.fromLTWH(0, 0, 8, 8), Paint()..color = Colors.red);
    final picture = recorder.endRecording();
    image = await picture.toImage(8, 8);
    picture.dispose();
  });
  return image;
}

Finder get _canvas => find.descendant(
      of: find.byType(Particles),
      matching: find.byType(CustomPaint),
    );

Future<void> _show(WidgetTester tester, List<Particle> particles) async {
  await tester.pumpWidget(Directionality(
    textDirection: TextDirection.ltr,
    child: Particles(particles: particles, width: 300, height: 300),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
}

void main() {
  const at = Offset(100, 120);

  testWidgets('circle draws at its position with its radius', (tester) async {
    await _show(tester, [
      CircularParticle(
          radius: 7,
          color: Colors.red,
          velocity: Offset.zero,
          startPosition: at),
    ]);
    expect(_canvas, paints..circle(x: 100, y: 120, radius: 7));
  });

  testWidgets('circle scale-over-lifetime scales the radius', (tester) async {
    final p = CircularParticle(
      radius: 10,
      color: Colors.red,
      velocity: Offset.zero,
      startPosition: at,
      lifetime: 1000,
      startScale: 0.5,
      endScale: 0.5,
    );
    await _show(tester, [p]);
    expect(_canvas, paints..circle(x: 100, y: 120, radius: 5));
  });

  testWidgets('circle with strokeWidth draws a ring', (tester) async {
    await _show(tester, [
      CircularParticle(
        radius: 9,
        strokeWidth: 2,
        color: Colors.red,
        velocity: Offset.zero,
        startPosition: at,
      ),
    ]);
    expect(
      _canvas,
      paints
        ..circle(
          x: 100,
          y: 120,
          radius: 9,
          style: PaintingStyle.stroke,
          strokeWidth: 2,
        ),
    );
  });

  testWidgets('circle with a glow draws a halo then the core', (tester) async {
    await _show(tester, [
      CircularParticle(
        radius: 5,
        glowSigma: 4,
        color: Colors.red,
        velocity: Offset.zero,
        startPosition: at,
      ),
    ]);
    expect(
      _canvas,
      paints
        ..circle(x: 100, y: 120, radius: 9)
        ..circle(x: 100, y: 120, radius: 5),
    );
  });

  testWidgets('invisible particles are not painted at all', (tester) async {
    final p = CircularParticle(
      radius: 5,
      color: Colors.red,
      velocity: Offset.zero,
      startPosition: at,
      startOpacity: 0,
    );
    await _show(tester, [p]);
    expect(_canvas, isNot(paints..circle()));
  });

  testWidgets('every built-in shape paints without throwing', (tester) async {
    final image = await _solidImage(tester);
    addTearDown(image.dispose);
    Particle with_(Particle p) => p;
    final particles = <Particle>[
      with_(RectangularParticle(
          width: 6,
          height: 12,
          color: Colors.blue,
          velocity: Offset.zero,
          startPosition: at,
          rotationSpeed: 2)),
      with_(RoundRectangularParticle(
          width: 6,
          height: 12,
          cornerRadius: 2,
          color: Colors.blue,
          velocity: Offset.zero,
          startPosition: at)),
      with_(TriangularParticle(
          width: 8,
          height: 8,
          color: Colors.blue,
          velocity: Offset.zero,
          startPosition: at)),
      with_(OvoidalParticle(
          width: 8,
          height: 4,
          color: Colors.blue,
          velocity: Offset.zero,
          startPosition: at)),
      with_(ImageParticle(
          particleImage: image,
          width: 16,
          height: 16,
          color: Colors.white,
          velocity: Offset.zero,
          startPosition: at)),
      with_(ImageParticle.ratio(
          particleImage: image,
          sizeRatio: 2,
          color: Colors.white,
          velocity: Offset.zero,
          startPosition: at)),
      with_(PathParticle(
          path: ParticlePaths.star(),
          color: Colors.amber,
          velocity: Offset.zero,
          startPosition: at)),
      with_(PathParticle(
          path: ParticlePaths.snowflake(),
          strokeWidth: 1,
          color: Colors.white,
          velocity: Offset.zero,
          startPosition: at)),
      with_(TextParticle(text: 'A', velocity: Offset.zero, startPosition: at)),
      with_(TextParticle(
          text: 'B',
          velocity: Offset.zero,
          startPosition: at,
          startOpacity: 0.5)),
      with_(ConfettiParticle(
          width: 8,
          height: 12,
          color: Colors.pink,
          velocity: Offset.zero,
          startPosition: at,
          lifetime: 3,
          rotationSpeed: 3)),
      with_(CircularParticle(
          radius: 3,
          color: Colors.white,
          velocity: const Offset(200, 0),
          startPosition: at,
          trailEnabled: true,
          trailLength: 5,
          trailWidth: 4)),
    ];
    await _show(tester, particles);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.takeException(), isNull);
    expect(
      _canvas,
      paints
        ..rect()
        ..rrect()
        ..path()
        ..something((method, arguments) => method == #drawOval)
        ..something((method, arguments) => method == #drawImageRect)
        ..something((method, arguments) => method == #drawImageRect)
        ..path()
        ..path()
        // Text is drawn from a cached image of the glyph.
        ..something((method, arguments) => method == #drawImageRect)
        ..something((method, arguments) => method == #drawImageRect),
    );
    final ratio = particles[5] as ImageParticle;
    expect(ratio.width, 16);
    expect(ratio.height, 16);
  });

  testWidgets('rotating shapes rotate around their own center', (tester) async {
    await _show(tester, [
      RectangularParticle(
        width: 10,
        height: 4,
        color: Colors.blue,
        velocity: Offset.zero,
        startPosition: at,
      )..rotation = 1.2,
    ]);
    expect(
      _canvas,
      paints
        ..save()
        ..translate(x: 100, y: 120)
        ..rotate(angle: 1.2)
        ..rect(rect: const Rect.fromLTRB(-5, -2, 5, 2))
        ..restore(),
    );
  });

  testWidgets('custom particles draw around the origin and get a zero size',
      (tester) async {
    final custom = _Probe(startPosition: at);
    await _show(tester, [custom]);
    expect(custom.sizes, isNotEmpty);
    expect(custom.sizes.toSet(), {Size.zero});
    expect(
      _canvas,
      paints
        ..translate(x: 100, y: 120)
        ..circle(x: 0, y: 0, radius: 3),
    );
  });

  testWidgets('confetti flips: its drawn height changes over time',
      (tester) async {
    final piece = ConfettiParticle(
      width: 10,
      height: 20,
      color: Colors.pink,
      velocity: Offset.zero,
      startPosition: at,
      lifetime: 100,
      flipSpeed: 6,
      cornerRadius: 0,
    );
    await _show(tester, [piece]);
    final heights = <double>{};
    for (var i = 0; i < 30; i++) {
      piece.age = i * 0.05;
      final canvas = TestRecordingCanvas();
      piece.drawParticle(canvas, Size.zero);
      for (final call in canvas.invocations) {
        if (call.invocation.memberName == #drawRect) {
          heights.add((call.invocation.positionalArguments[0] as Rect).height);
        }
      }
    }
    expect(heights.length, greaterThan(10));
    expect(heights.every((h) => h <= 20 + 1e-9), isTrue);
  });

  test('ParticlePaths are centered on the origin', () {
    for (final path in [
      ParticlePaths.star(radius: 10),
      ParticlePaths.heart(radius: 10),
      ParticlePaths.polygon(radius: 10, sides: 6),
      ParticlePaths.sparkle(radius: 10),
      ParticlePaths.snowflake(radius: 10),
    ]) {
      final bounds = path.getBounds();
      expect(bounds.center.dx, closeTo(0, 1.5));
      expect(bounds.center.dy.abs(), lessThan(4));
      expect(bounds.longestSide, inInclusiveRange(14, 26));
    }
  });

  test('trail arguments are validated; a zero lifetime is allowed', () {
    // 3.2.0 accepted lifetime: 0 (the particle respawns every frame).
    final blink = CircularParticle(
        radius: 1, color: Colors.white, velocity: Offset.zero, lifetime: 0);
    expect(blink.isExpired, isTrue);
    expect(blink.lifetimeProgress, 0);
    expect(
      () => CircularParticle(
          radius: 1,
          color: Colors.white,
          velocity: Offset.zero,
          trailEnabled: true,
          trailLength: 0),
      throwsAssertionError,
    );
  });
}

class _Probe extends Particle {
  _Probe({super.startPosition})
      : super(color: Colors.green, velocity: Offset.zero);

  final sizes = <Size>[];

  @override
  void drawParticle(Canvas canvas, Size size) {
    sizes.add(size);
    canvas.drawCircle(Offset.zero, 3, fillPaint);
  }
}
