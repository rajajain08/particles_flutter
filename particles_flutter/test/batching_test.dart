// Sprite batching: long runs of plain circles go to the canvas in one
// drawRawAtlas call; everything else is drawn exactly as before.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

Widget _host(Widget child) => MaterialApp(
      home: Center(child: SizedBox(width: 400, height: 300, child: child)),
    );

CircularParticle _dot(
  int i, {
  double radius = 2,
  double glow = 0,
  double stroke = 0,
  Color color = Colors.white,
}) =>
    CircularParticle(
      radius: radius,
      glowSigma: glow,
      strokeWidth: stroke,
      color: color,
      velocity: Offset.zero,
      startPosition: Offset(10.0 + i * 3, 20.0 + (i % 7) * 10),
    );

/// What the engine's painter sends to a canvas for the current frame.
List<RecordedInvocation> _paint(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(find.descendant(
    of: find.byType(Particles),
    matching: find.byType(CustomPaint),
  ));
  final canvas = TestRecordingCanvas();
  paint.painter!.paint(canvas, const Size(400, 300));
  return canvas.invocations.toList();
}

int _calls(List<RecordedInvocation> calls, Symbol name) =>
    calls.where((c) => c.invocation.memberName == name).length;

/// Number of sprites in every drawRawAtlas call, in order.
List<int> _atlasSizes(List<RecordedInvocation> calls) => [
      for (final c in calls)
        if (c.invocation.memberName == #drawRawAtlas)
          (c.invocation.positionalArguments[3] as Int32List).length,
    ];

void main() {
  blendAndSoftTests();
  quadTests();

  testWidgets('a hundred circles are one draw call', (tester) async {
    await tester.pumpWidget(_host(Particles(
      particles: [for (var i = 0; i < 100; i++) _dot(i)],
    )));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = _paint(tester);
    expect(_atlasSizes(calls), [100]);
    expect(_calls(calls, #drawCircle), 0);
  });

  testWidgets('a small scene is drawn circle by circle, as it always was',
      (tester) async {
    await tester.pumpWidget(_host(Particles(
      particles: [for (var i = 0; i < 31; i++) _dot(i)],
    )));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = _paint(tester);
    expect(_calls(calls, #drawRawAtlas), 0);
    expect(_calls(calls, #drawCircle), 31);
  });

  testWidgets('Particles.batchingEnabled switches batching off everywhere',
      (tester) async {
    addTearDown(() => Particles.batchingEnabled = true);
    expect(Particles.batchingEnabled, isTrue);
    Particles.batchingEnabled = false;
    await tester.pumpWidget(_host(const ParticleEffect.snow(seed: 1)));
    await tester.pump(const Duration(milliseconds: 16));
    var calls = _paint(tester);
    expect(_calls(calls, #drawRawAtlas), 0);
    expect(_calls(calls, #drawCircle), greaterThan(30));

    Particles.batchingEnabled = true;
    await tester.pump(const Duration(milliseconds: 16));
    calls = _paint(tester);
    expect(_calls(calls, #drawRawAtlas), 1);
    expect(_calls(calls, #drawCircle), 0);
  });

  testWidgets('batched: false draws every circle individually', (tester) async {
    await tester.pumpWidget(_host(Particles(
      batched: false,
      particles: [for (var i = 0; i < 100; i++) _dot(i)],
    )));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = _paint(tester);
    expect(_calls(calls, #drawRawAtlas), 0);
    expect(_calls(calls, #drawCircle), 100);
  });

  testWidgets('each sprite sits on its particle, sized and tinted like it',
      (tester) async {
    final particles = [
      for (var i = 0; i < 40; i++)
        _dot(i,
            radius: 1.0 + i % 5, color: Color.fromARGB(200, i * 6, 10, 250)),
    ];
    await tester.pumpWidget(_host(Particles(particles: particles)));
    await tester.pump(const Duration(milliseconds: 16));
    final call = _paint(tester)
        .singleWhere((c) => c.invocation.memberName == #drawRawAtlas);
    final args = call.invocation.positionalArguments;
    final transforms = args[1] as Float32List;
    final rects = args[2] as Float32List;
    final colors = args[3] as Int32List;
    expect(args[4], BlendMode.modulate);
    for (var i = 0; i < particles.length; i++) {
      final p = particles[i];
      final scale = transforms[i * 4];
      final side = rects[i * 4 + 2] - rects[i * 4];
      // No rotation, and the sprite's center lands on the particle.
      expect(transforms[i * 4 + 1], 0);
      expect(transforms[i * 4 + 2] + scale * side / 2,
          closeTo(p.position.dx, 0.01));
      expect(transforms[i * 4 + 3] + scale * side / 2,
          closeTo(p.position.dy, 0.01));
      // The sprite is a disc inside a transparent border; drawn at this
      // scale the disc is the particle's size and is never magnified.
      expect(scale, lessThanOrEqualTo(1.0001));
      expect(scale * side / 2, greaterThan(p.radius));
      expect(scale * side / 2, lessThan(p.radius * 3 + 3));
      expect(colors[i].toUnsigned(32), p.color.toARGB32());
    }
  });

  testWidgets('opacity and scale over lifetime reach the sprites',
      (tester) async {
    final particles = [
      for (var i = 0; i < 40; i++)
        CircularParticle(
          radius: 4,
          color: const Color(0xFFFF0000),
          velocity: Offset.zero,
          startPosition: Offset(10.0 + i * 5, 50),
          lifetime: 100,
          startOpacity: 0.5,
          endOpacity: 0.5,
          startScale: 2,
          endScale: 2,
        ),
    ];
    await tester.pumpWidget(_host(Particles(particles: particles)));
    await tester.pump(const Duration(milliseconds: 16));
    final args = _paint(tester)
        .singleWhere((c) => c.invocation.memberName == #drawRawAtlas)
        .invocation
        .positionalArguments;
    final colors = args[3] as Int32List;
    final transforms = args[1] as Float32List;
    final rects = args[2] as Float32List;
    for (var i = 0; i < particles.length; i++) {
      expect((colors[i] >> 24) & 0xFF, closeTo(128, 1), reason: 'half alpha');
      expect(colors[i] & 0xFFFFFF, 0xFF0000);
      final half = transforms[i * 4] * (rects[i * 4 + 2] - rects[i * 4]) / 2;
      expect(half, greaterThan(8), reason: 'radius 4 at scale 2');
    }
  });

  testWidgets('a glow travels in the same batch, under its particle',
      (tester) async {
    await tester.pumpWidget(_host(Particles(
      particles: [for (var i = 0; i < 50; i++) _dot(i, glow: 4)],
    )));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = _paint(tester);
    // Halo + disc for each particle, and not a single blur.
    expect(_atlasSizes(calls), [100]);
    expect(_calls(calls, #drawCircle), 0);
    final args = calls
        .singleWhere((c) => c.invocation.memberName == #drawRawAtlas)
        .invocation
        .positionalArguments;
    final transforms = args[1] as Float32List;
    final rects = args[2] as Float32List;
    double half(int i) =>
        transforms[i * 4] * (rects[i * 4 + 2] - rects[i * 4]) / 2;
    for (var i = 0; i < 100; i += 2) {
      expect(half(i), greaterThan(half(i + 1) * 2),
          reason: 'the halo comes first and reaches well past the disc');
    }
  });

  testWidgets('rings, subclasses and other shapes break a run, in order',
      (tester) async {
    final particles = <Particle>[
      for (var i = 0; i < 40; i++) _dot(i),
      _dot(40, stroke: 1), // a ring: drawn the ordinary way
      TriangularParticle(
        width: 4,
        height: 4,
        color: Colors.white,
        velocity: Offset.zero,
        startPosition: const Offset(5, 5),
      ),
      for (var i = 0; i < 35; i++) _dot(50 + i),
      for (var i = 0; i < 5; i++) _dot(90 + i, stroke: 1),
      for (var i = 0; i < 10; i++) _dot(100 + i), // too short a run
    ];
    await tester.pumpWidget(_host(Particles(particles: particles)));
    await tester.pump(const Duration(milliseconds: 16));
    final names = [
      for (final c in _paint(tester))
        if (const {#drawRawAtlas, #drawCircle, #drawPath}
            .contains(c.invocation.memberName))
          c.invocation.memberName,
    ];
    expect(names, [
      #drawRawAtlas, // 40 discs
      #drawCircle, // the ring
      #drawPath, // the triangle
      #drawRawAtlas, // 35 discs
      for (var i = 0; i < 5; i++) #drawCircle, // rings
      for (var i = 0; i < 10; i++) #drawCircle, // short run
    ]);
    expect(_atlasSizes(_paint(tester)), [40, 35]);
  });

  testWidgets('a circle too big for a sprite is drawn the ordinary way',
      (tester) async {
    await tester.pumpWidget(_host(Particles(
      particles: [
        for (var i = 0; i < 20; i++) _dot(i),
        _dot(20, radius: 90),
        for (var i = 0; i < 20; i++) _dot(21 + i),
      ],
    )));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = _paint(tester);
    expect(_atlasSizes(calls), [20, 20]);
    expect(_calls(calls, #drawCircle), 1);
  });

  testWidgets('burst particles are batched too, skipping expired ones',
      (tester) async {
    final controller = BurstEmitterController();
    var built = 0;
    await tester.pumpWidget(_host(Particles(
      particles: const [],
      burstEmitters: [
        BurstEmitter(
          controller: controller,
          particleCount: 60,
          particleFactory: (_, __) => CircularParticle(
            radius: 2,
            color: Colors.amber,
            velocity: Offset.zero,
            // Half of them burn out quickly.
            lifetime: (built++).isEven ? 0.2 : 5,
          ),
        ),
      ],
    )));
    controller.trigger();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_atlasSizes(_paint(tester)), [60]);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    // 30 survivors: one short of a batch, so they are drawn one by one.
    final calls = _paint(tester);
    expect(_atlasSizes(calls), isEmpty);
    expect(_calls(calls, #drawCircle), 30);
  });

  testWidgets('a batched scene renders the same picture as an unbatched one',
      (tester) async {
    Future<ui.Image> render({required bool batched}) async {
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: Colors.black,
              child: SizedBox(
                width: 200,
                height: 120,
                child: Particles(
                  key: ValueKey(batched),
                  batched: batched,
                  particles: [
                    for (var i = 0; i < 60; i++)
                      CircularParticle(
                        radius: 2.0 + i % 6,
                        glowSigma: i % 3 == 0 ? 3 : 0,
                        color: Color.fromARGB(255, 80 + i * 2, 200, 255 - i),
                        velocity: Offset.zero,
                        startPosition:
                            Offset(12.0 + (i % 12) * 16, 14.0 + (i ~/ 12) * 22),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 16));
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      late ui.Image image;
      await tester.runAsync(() async => image = await boundary.toImage());
      return image;
    }

    final plain = await render(batched: false);
    final batched = await render(batched: true);
    late ByteData a, b;
    await tester.runAsync(() async {
      a = (await plain.toByteData())!;
      b = (await batched.toByteData())!;
    });
    expect(a.lengthInBytes, b.lengthInBytes);
    final dump = Platform.environment['BATCH_DUMP'];
    if (dump != null) {
      await tester.runAsync(() async {
        for (final (name, image) in [('plain', plain), ('batched', batched)]) {
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$dump/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
        }
      });
    }
    // Sprites are filtered copies of the shapes, so edges may differ by a
    // shade; the pictures as a whole must agree.
    var total = 0, worst = 0;
    for (var i = 0; i < a.lengthInBytes; i++) {
      final d = (a.getUint8(i) - b.getUint8(i)).abs();
      total += d;
      if (d > worst) worst = d;
    }
    final mean = total / a.lengthInBytes;
    expect(mean, lessThan(1.5), reason: 'mean channel difference of 255');
    expect(worst, lessThan(90));
    plain.dispose();
    batched.dispose();
  });
}

// --- Blend mode and soft particles -----------------------------------------

Paint _paintOf(RecordedInvocation call) =>
    call.invocation.positionalArguments.whereType<Paint>().single;

void blendAndSoftTests() {
  testWidgets('blendMode reaches every kind of drawing, then is put back',
      (tester) async {
    final particles = <Particle>[
      for (var i = 0; i < 40; i++) _dot(i), // batched
      _dot(41, stroke: 1),
      RectangularParticle(
        width: 4,
        height: 4,
        color: Colors.white,
        velocity: Offset.zero,
        startPosition: const Offset(5, 5),
      ),
      PathParticle(
        path: ParticlePaths.star(),
        color: Colors.white,
        velocity: Offset.zero,
        startPosition: const Offset(20, 20),
      ),
      CircularParticle(
        radius: 2,
        color: Colors.white,
        velocity: const Offset(60, 0),
        startPosition: const Offset(30, 200),
        trailEnabled: true,
      ),
    ];
    await tester.pumpWidget(_host(Particles(
      blendMode: BlendMode.plus,
      connectDots: true,
      particles: particles,
    )));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final calls = _paint(tester);
    final drawing = calls.where((c) => const {
          #drawRawAtlas,
          #drawCircle,
          #drawRect,
          #drawPath,
          #drawLine,
          #drawRawPoints,
        }.contains(c.invocation.memberName));
    expect(drawing.length, greaterThan(5));
    for (final call in drawing) {
      expect(_paintOf(call).blendMode, BlendMode.plus,
          reason: '${call.invocation.memberName}');
    }

    // A second, ordinary scene is not affected by the first one's choice.
    await tester.pumpWidget(_host(Particles(
      key: const ValueKey('plain'),
      particles: [for (var i = 0; i < 5; i++) _dot(i)],
    )));
    await tester.pump(const Duration(milliseconds: 16));
    for (final call in _paint(tester)
        .where((c) => c.invocation.memberName == #drawCircle)) {
      expect(_paintOf(call).blendMode, BlendMode.srcOver);
    }
  });

  testWidgets('a soft particle is only its blur, alone or in a batch',
      (tester) async {
    CircularParticle puff(int i) => CircularParticle.soft(
          radius: 10,
          softness: 0.5,
          color: Colors.orange,
          velocity: Offset.zero,
          startPosition: Offset(20.0 + i * 8, 100),
        );
    expect(puff(0).isSoft, isTrue);
    expect(puff(0).glowSigma, 5);
    expect(_dot(0).isSoft, isFalse);

    // Alone: one blurred circle of its own radius, no sharp disc on top.
    await tester.pumpWidget(_host(Particles(particles: [puff(0)])));
    await tester.pump(const Duration(milliseconds: 16));
    final alone = _paint(tester)
        .where((c) => c.invocation.memberName == #drawCircle)
        .toList();
    expect(alone, hasLength(1));
    expect(alone.single.invocation.positionalArguments[1], 10);
    expect(_paintOf(alone.single).maskFilter, isNotNull);

    // In a crowd: one sprite each (a glowing circle would use two).
    await tester.pumpWidget(_host(Particles(
      key: const ValueKey('crowd'),
      particles: [for (var i = 0; i < 40; i++) puff(i)],
    )));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = _paint(tester);
    expect(_atlasSizes(calls), [40]);
    expect(_calls(calls, #drawCircle), 0);
  });

  testWidgets('fire burns with additive, batched soft particles',
      (tester) async {
    await tester.pumpWidget(_host(const ParticleEffect.fire(seed: 2)));
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(microseconds: 33333));
    }
    final engine = tester.widget<Particles>(find.byType(Particles));
    expect(engine.blendMode, BlendMode.plus);
    final calls = _paint(tester);
    expect(_calls(calls, #drawCircle), 0, reason: 'everything is batched');
    expect(_atlasSizes(calls).single, greaterThan(100));
    // Flames stay in the lower part of the canvas and rise.
    final painter = tester
        .widget<CustomPaint>(find.descendant(
            of: find.byType(Particles), matching: find.byType(CustomPaint)))
        .painter! as dynamic;
    final live = (painter.particles as List<Particle>)
        .where((p) => p.currentOpacity > 0.05)
        .toList();
    expect(live, isNotEmpty);
    final meanY =
        live.map((p) => p.position.dy).reduce((a, b) => a + b) / live.length;
    expect(meanY, greaterThan(150), reason: 'in the lower half of 300 px');
    expect(tester.takeException(), isNull);
  });
}

// --- Rectangles and confetti ------------------------------------------------

/// Renders [child] in a 240×160 black box and returns its pixels.
Future<ByteData> _pixels(WidgetTester tester, Widget child) async {
  final key = GlobalKey();
  await tester.pumpWidget(MaterialApp(
    home: Center(
      child: RepaintBoundary(
        key: key,
        child: ColoredBox(
          color: Colors.black,
          child: SizedBox(width: 240, height: 160, child: child),
        ),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 16));
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late ByteData data;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    data = (await image.toByteData())!;
    image.dispose();
  });
  return data;
}

void quadTests() {
  List<Particle> paper() => [
        for (var i = 0; i < 60; i++)
          if (i % 5 == 0)
            CircularParticle(
              radius: 3,
              color: Color.fromARGB(255, 255, 80 + i * 2, 40),
              velocity: Offset.zero,
              startPosition:
                  Offset(14.0 + (i % 12) * 19, 16.0 + (i ~/ 12) * 30),
            )
          else
            ConfettiParticle(
              width: 7.0 + i % 4,
              height: 10.0 + i % 6,
              cornerRadius: i.isEven ? 1 : 0,
              color: Color.fromARGB(255, 40 + i * 3, 200 - i, 255 - i * 2),
              velocity: Offset.zero,
              startPosition:
                  Offset(14.0 + (i % 12) * 19, 16.0 + (i ~/ 12) * 30),
              flipSpeed: 0,
              // Every stage of a flip, front and back.
              flipPhase: i * 0.37,
            )..rotation = i * 0.61,
      ];

  testWidgets('confetti and the circles mixed into it are one draw call',
      (tester) async {
    await tester.pumpWidget(_host(Particles(particles: paper())));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = _paint(tester);
    expect(_calls(calls, #drawVertices), 1);
    expect(_calls(calls, #drawRRect) + _calls(calls, #drawRect), 0);
    expect(_calls(calls, #drawCircle), 0);
    expect(_calls(calls, #save), 0, reason: 'no per-particle transforms');
  });

  testWidgets('ParticleEffect.confetti is drawn in one call', (tester) async {
    await tester.pumpWidget(_host(const ParticleEffect.confetti(seed: 3)));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final calls = _paint(tester);
    // Two cannons: one batch per emitter.
    expect(_calls(calls, #drawVertices), 2);
    expect(_calls(calls, #drawRRect), 0);
  });

  testWidgets('batched confetti is the same picture as unbatched confetti',
      (tester) async {
    final plain = await _pixels(tester,
        Particles(key: const ValueKey(0), batched: false, particles: paper()));
    final batched = await _pixels(
        tester, Particles(key: const ValueKey(1), particles: paper()));
    expect(plain.lengthInBytes, batched.lengthInBytes);
    var total = 0, worst = 0, lit = 0;
    for (var i = 0; i < plain.lengthInBytes; i++) {
      final a = plain.getUint8(i), d = (a - batched.getUint8(i)).abs();
      total += d;
      if (d > worst) worst = d;
      if (i % 4 != 3 && a > 0) lit++;
    }
    expect(lit, greaterThan(3000), reason: 'something was drawn');
    // Edges are filtered instead of freshly anti-aliased, so they may
    // differ by a shade; the pictures as a whole must agree.
    expect(total / plain.lengthInBytes, lessThan(1.6));
    expect(worst, lessThan(140));
  });

  testWidgets('rectangles turn and stretch exactly as they do unbatched',
      (tester) async {
    List<Particle> boxes() => [
          for (var i = 0; i < 40; i++)
            RectangularParticle(
              width: 4.0 + i % 9 * 3,
              height: 3.0 + i % 5 * 5,
              color: Color.fromARGB(200, 255, 255 - i * 5, i * 6),
              velocity: Offset.zero,
              startPosition: Offset(20.0 + (i % 8) * 28, 20.0 + (i ~/ 8) * 30),
              lifetime: 1000,
              startScale: 1.0 + (i % 3) * 0.4,
              endScale: 1.0 + (i % 3) * 0.4,
            )..rotation = i * 0.4,
        ];
    final plain = await _pixels(tester,
        Particles(key: const ValueKey(0), batched: false, particles: boxes()));
    final batched = await _pixels(
        tester, Particles(key: const ValueKey(1), particles: boxes()));
    var total = 0;
    for (var i = 0; i < plain.lengthInBytes; i++) {
      total += (plain.getUint8(i) - batched.getUint8(i)).abs();
    }
    expect(total / plain.lengthInBytes, lessThan(1.6));
  });

  testWidgets('a rectangle too big for a sprite is drawn the ordinary way',
      (tester) async {
    await tester.pumpWidget(_host(Particles(
      particles: [
        for (var i = 0; i < 40; i++)
          RectangularParticle(
            // Big both ways: a long thin one is left out of the batch for
            // its shape, whatever its size.
            width: i == 20 ? 300 : 6,
            height: i == 20 ? 260 : 6,
            color: Colors.white,
            velocity: Offset.zero,
            startPosition: Offset(10.0 + i * 8, 40),
          ),
      ],
    )));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = _paint(tester);
    expect(_calls(calls, #drawRect), 1);
    expect(_calls(calls, #drawVertices), 2, reason: 'before it and after it');
  });

  testWidgets('a subclass of a batchable shape still paints itself',
      (tester) async {
    await tester.pumpWidget(_host(Particles(
      particles: [for (var i = 0; i < 40; i++) _CrossedBox(i)],
    )));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = _paint(tester);
    expect(_calls(calls, #drawVertices), 0);
    expect(_calls(calls, #drawLine), 40);
  });
}

class _CrossedBox extends RectangularParticle {
  _CrossedBox(int i)
      : super(
          width: 6,
          height: 6,
          color: Colors.white,
          velocity: Offset.zero,
          startPosition: Offset(10.0 + i * 8, 60),
        );

  @override
  void drawParticle(Canvas canvas, Size size) {
    canvas.drawLine(const Offset(-3, -3), const Offset(3, 3), fillPaint);
  }
}
