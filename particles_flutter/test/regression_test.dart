// One test per defect found in review of the 3.5.0 rewrite, so none of them
// can come back unnoticed.
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

CircularParticle _dot({
  Offset velocity = Offset.zero,
  Offset? at,
  double? lifetime,
  Color color = Colors.white,
}) =>
    CircularParticle(
      radius: 2,
      color: color,
      velocity: velocity,
      startPosition: at,
      lifetime: lifetime,
    );

Particle _spark(int index, int total) => CircularParticle(
      radius: 2,
      color: Colors.orange,
      velocity: Offset.zero,
      lifetime: 100,
    );

Widget _host(Widget child) =>
    Directionality(textDirection: TextDirection.ltr, child: child);

Finder get _canvas => find.descendant(
      of: find.byType(Particles),
      matching: find.byType(CustomPaint),
    );

int _alive(Iterable<BurstEmitter> emitters) =>
    emitters.expand((e) => e.particles).where((p) => !p.isExpired).length;

class _CrossedCircle extends CircularParticle {
  _CrossedCircle({super.startPosition})
      : super(radius: 5, color: Colors.white, velocity: Offset.zero);

  int draws = 0;

  @override
  void drawParticle(Canvas canvas, Size size) {
    draws++;
    super.drawParticle(canvas, size);
    canvas.drawLine(const Offset(-5, 0), const Offset(5, 0), fillPaint);
  }
}

class _CountingPhysics extends ParticlePhysics {
  _CountingPhysics() : super(gravityScale: 10);

  static int gravity = 0, attract = 0, clamp = 0;

  @override
  Offset applyGravity(Offset velocity, double deltaTime) {
    gravity++;
    return super.applyGravity(velocity, deltaTime);
  }

  @override
  Offset applyAttractors(Offset position, double deltaTime) {
    attract++;
    return super.applyAttractors(position, deltaTime);
  }

  @override
  Offset clampSpeed(Offset velocity) {
    clamp++;
    return super.clampSpeed(velocity);
  }
}

class _FixedSpotEmitter extends Emitter {
  const _FixedSpotEmitter() : super(startPosition: Offset.zero, recycles: true);

  @override
  void recycle(Particle particle) {
    particle
      ..position = const Offset(33, 44)
      ..currentVelocity = particle.velocity
      ..age = 0;
  }
}

void main() {
  group('shapes', () {
    testWidgets('a CircularParticle subclass still has drawParticle called',
        (tester) async {
      final particle = _CrossedCircle(startPosition: const Offset(40, 40));
      await tester.pumpWidget(_host(Particles(particles: [particle])));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(particle.draws, greaterThan(0));
      expect(_canvas, paints..line());
    });

    testWidgets('fading text fades through the paint, without a layer',
        (tester) async {
      for (final particle in [
        TextParticle(
          text: 'A',
          velocity: Offset.zero,
          startPosition: const Offset(50, 50),
          startOpacity: 0.5,
        ),
        TextParticle(
          text: 'A',
          color: const Color(0x80FFFFFF),
          velocity: Offset.zero,
          startPosition: const Offset(50, 50),
          startOpacity: 0.5,
        ),
      ]) {
        await tester.pumpWidget(
            _host(Particles(key: UniqueKey(), particles: [particle])));
        await tester.pump();
        final canvas = TestRecordingCanvas();
        particle.drawParticle(canvas, Size.zero);
        final names = canvas.invocations.map((c) => c.invocation.memberName);
        expect(names, isNot(contains(#saveLayer)));
        final draw = canvas.invocations
            .singleWhere((c) => c.invocation.memberName == #drawImageRect);
        final box = draw.invocation.positionalArguments[2] as Rect;
        final paint = draw.invocation.positionalArguments[3] as Paint;
        // The image fades by the lifetime opacity alone (the glyph was
        // drawn into it with the color's own alpha)...
        expect(paint.color.a, closeTo(0.5, 0.01));
        // ...and is roomier than the layout box, so overhanging ink (tall
        // emoji, accents) is not cut off.
        final painter = TextPainter(
          text: TextSpan(text: 'A', style: particle.style),
          textDirection: TextDirection.ltr,
        )..layout();
        expect(box.height, greaterThan(painter.height * 1.5));
        expect(box.width, greaterThan(painter.width));
        expect(box.center, Offset.zero);
        painter.dispose();
      }
    });

    testWidgets('particles with the same text and style share one image',
        (tester) async {
      ui.Image imageOf(TextParticle particle) {
        final canvas = TestRecordingCanvas();
        particle.drawParticle(canvas, Size.zero);
        return canvas.invocations
            .singleWhere((c) => c.invocation.memberName == #drawImageRect)
            .invocation
            .positionalArguments[0] as ui.Image;
      }

      TextParticle make(String text, double fontSize) =>
          TextParticle(text: text, fontSize: fontSize, velocity: Offset.zero);
      await tester.pumpWidget(_host(const SizedBox()));
      final a = imageOf(make('A', 20));
      expect(identical(imageOf(make('A', 20)), a), isTrue);
      expect(identical(imageOf(make('B', 20)), a), isFalse);
      expect(identical(imageOf(make('A', 30)), a), isFalse);
    });

    testWidgets('text is drawn again when fonts finish loading',
        (tester) async {
      // On the web an emoji is first laid out as placeholder boxes; the real
      // glyphs arrive later with a downloaded fallback font.
      final particle = TextParticle(
        text: 'A',
        velocity: Offset.zero,
        startPosition: const Offset(50, 50),
      );
      // Paused: nothing but the font change can cause a repaint.
      await tester
          .pumpWidget(_host(Particles(particles: [particle], paused: true)));
      await tester.pump();

      ui.Image imageOf() {
        final canvas = TestRecordingCanvas();
        particle.drawParticle(canvas, Size.zero);
        return canvas.invocations
            .singleWhere((c) => c.invocation.memberName == #drawImageRect)
            .invocation
            .positionalArguments[0] as ui.Image;
      }

      final before = imageOf();
      expect(identical(imageOf(), before), isTrue, reason: 'cached');
      expect(tester.binding.hasScheduledFrame, isFalse);

      // What the engine sends when a font has been (down)loaded.
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'flutter/system',
        const JSONMessageCodec().encodeMessage({'type': 'fontsChange'}),
        (_) {},
      );
      expect(tester.binding.hasScheduledFrame, isTrue,
          reason: 'a paused scene still repaints with the new glyphs');
      expect(identical(imageOf(), before), isFalse,
          reason: 'a font change must invalidate the cached image');
    });

    test('trailLength is only validated when trails are on', () {
      expect(
        CircularParticle(
          radius: 1,
          color: Colors.white,
          velocity: Offset.zero,
          trailLength: 0,
        ).trailCount,
        0,
      );
    });

    testWidgets('a ring scales its stroke with the particle', (tester) async {
      await tester.pumpWidget(_host(Particles(particles: [
        CircularParticle(
          radius: 10,
          strokeWidth: 4,
          color: Colors.white,
          velocity: Offset.zero,
          startPosition: const Offset(60, 60),
          lifetime: 1000,
          startScale: 0.5,
          endScale: 0.5,
        ),
      ])));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        _canvas,
        paints..circle(radius: 5, strokeWidth: 2, style: PaintingStyle.stroke),
      );
    });

    testWidgets('ImageParticle smooths by default and can be told not to',
        (tester) async {
      late ui.Image image;
      await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawPaint(Paint()..color = Colors.red);
        final picture = recorder.endRecording();
        image = await picture.toImage(4, 4);
        picture.dispose();
      });
      addTearDown(image.dispose);
      ImageParticle make([FilterQuality? quality]) => quality == null
          ? ImageParticle(
              particleImage: image,
              width: 16,
              height: 16,
              color: Colors.white,
              velocity: Offset.zero,
            )
          : ImageParticle(
              particleImage: image,
              width: 16,
              height: 16,
              filterQuality: quality,
              color: Colors.white,
              velocity: Offset.zero,
            );
      expect(make().filterQuality, FilterQuality.low);
      final crisp = make(FilterQuality.none);
      final canvas = TestRecordingCanvas();
      crisp.drawParticle(canvas, Size.zero);
      final paint =
          canvas.invocations.single.invocation.positionalArguments[3] as Paint;
      expect(paint.filterQuality, FilterQuality.none);
    });
  });

  group('engine', () {
    testWidgets('an infinite explicit size means "fill the parent"',
        (tester) async {
      final particle =
          _dot(velocity: const Offset(100, 0), at: const Offset(10, 10));
      await tester.pumpWidget(_host(Center(
        child: SizedBox(
          width: 300,
          height: 200,
          child: Particles(
            particles: [particle],
            width: double.infinity,
            height: double.infinity,
          ),
        ),
      )));
      expect(tester.getSize(find.byType(Particles)), const Size(300, 200));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(particle.position.dx, closeTo(20, 1e-6));
    });

    testWidgets('moving a recycling emitter moves where particles respawn',
        (tester) async {
      final particle = _dot(velocity: const Offset(0, -2000));
      final spot = ValueNotifier(const Offset(50, 50));
      await tester.pumpWidget(_host(
        ValueListenableBuilder<Offset>(
          valueListenable: spot,
          builder: (context, value, _) => Particles(
            particles: [particle],
            width: 400,
            height: 300,
            particleEmitter: Emitter(startPosition: value, recycles: true),
          ),
        ),
      ));
      await tester.pump();
      spot.value = const Offset(250, 250);
      await tester.pump();
      final seenX = <double>{};
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        seenX.add(particle.position.dx);
      }
      expect(seenX, contains(250));
      spot.dispose();
    });

    testWidgets('a subclass override of Emitter.recycle is honoured',
        (tester) async {
      final particle = _dot(velocity: const Offset(0, -2000));
      await tester.pumpWidget(_host(Particles(
        particles: [particle],
        width: 400,
        height: 300,
        particleEmitter: const _FixedSpotEmitter(),
      )));
      await tester.pump();
      final seen = <Offset>{};
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        seen.add(particle.position);
      }
      expect(seen, contains(const Offset(33, 44)));
    });

    testWidgets('connectionStyle is read live', (tester) async {
      final particles = [
        _dot(at: const Offset(50, 50)),
        _dot(at: const Offset(150, 50)),
      ];
      Widget build(double maxDistance, {bool connect = true}) =>
          _host(Particles(
            particles: particles,
            connectDots: connect,
            connectionStyle: ConnectionStyle(maxDistance: maxDistance),
          ));
      await tester.pumpWidget(build(50));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(_canvas, paintsExactlyCountTimes(#drawLine, 0));

      await tester.pumpWidget(build(150));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(_canvas, paintsExactlyCountTimes(#drawLine, 1));

      // Turning the lines off removes them (no stale lines linger).
      await tester.pumpWidget(build(150, connect: false));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(_canvas, paintsExactlyCountTimes(#drawLine, 0));
    });

    testWidgets('a line is never more opaque than its fainter end',
        (tester) async {
      final bright = _dot(at: const Offset(50, 50));
      final faint = CircularParticle(
        radius: 2,
        color: Colors.white,
        velocity: Offset.zero,
        startPosition: const Offset(60, 50),
        startOpacity: 0.25,
      );
      await tester.pumpWidget(_host(Particles(
        particles: [bright, faint],
        connectDots: true,
        connectionStyle: const ConnectionStyle(distanceFade: false),
      )));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        _canvas,
        paints..line(color: Colors.white.withValues(alpha: 0.25)),
      );
    });

    testWidgets('a parent squeezing to zero does not squash the particles',
        (tester) async {
      final particles =
          List.generate(20, (_) => _dot(velocity: const Offset(30, 0)));
      final width = ValueNotifier<double>(400);
      await tester.pumpWidget(_host(Center(
        child: ValueListenableBuilder<double>(
          valueListenable: width,
          builder: (context, value, _) => SizedBox(
            width: value,
            height: 300,
            child: Particles(
              particles: particles,
              boundType: BoundType.bounce,
              random: Random(1),
            ),
          ),
        ),
      )));
      await tester.pump();
      width.value = 0;
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      width.value = 400;
      await tester.pump(const Duration(milliseconds: 50));
      final xs = particles.map((p) => p.position.dx);
      expect(xs.reduce(max) - xs.reduce(min), greaterThan(150));
      width.dispose();
    });

    testWidgets('initializing during an update does not attach emitters twice',
        (tester) async {
      final controller = BurstEmitterController();
      BurstEmitter make() => BurstEmitter(
          controller: controller, particleCount: 3, particleFactory: _spark);
      final first = make(), second = make();
      Widget build(double side, List<BurstEmitter> emitters) => _host(Center(
            child: Particles(
              particles: const [],
              width: side,
              height: side,
              burstEmitters: emitters,
            ),
          ));
      // Zero size first (nothing initializes), then a real size together
      // with a different emitter list.
      await tester.pumpWidget(build(0, [first]));
      await tester.pumpWidget(build(200, [second]));
      await tester.pump();
      controller.trigger();
      await tester.pump(const Duration(milliseconds: 16));
      expect(second.particles, hasLength(3));
      expect(first.particles, isEmpty);

      await tester.pumpWidget(const SizedBox());
      // Fully detached: a trigger now has nobody to go to, so it queues.
      controller.trigger();
      expect(controller.consumeTrigger(), isTrue);
    });

    testWidgets('BoundType.none lets particles leave instead of sticking',
        (tester) async {
      final particle =
          _dot(velocity: const Offset(100, 0), at: const Offset(190, 50));
      await tester.pumpWidget(_host(Center(
        child: Particles(particles: [particle], width: 200, height: 200),
      )));
      await tester.pump();
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(particle.position.dx, closeTo(290, 1e-6));
    });

    testWidgets('a tap still moves and repaints particles while paused',
        (tester) async {
      final particle = _dot(at: const Offset(110, 100));
      await tester.pumpWidget(_host(Particles(
        particles: [particle],
        paused: true,
        interaction:
            const ParticleInteraction(awayRadius: 50, onTapAnimation: false),
      )));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.tapAt(const Offset(100, 100));
      expect(particle.position.dx, closeTo(150, 1e-6));
      expect(tester.binding.hasScheduledFrame, isTrue,
          reason: 'the moved particle must be repainted');
      await tester.pump();
      expect(_canvas, paints..circle(x: 150, y: 100));
    });

    testWidgets('absurd inputs to connectDots do not throw', (tester) async {
      final rng = Random(8);
      final particles = List.generate(
        80,
        (_) => _dot(at: Offset(rng.nextDouble() * 300, rng.nextDouble() * 300)),
      )..add(_dot(at: const Offset(1e30, 0)));
      for (final distance in [double.nan, double.infinity, 0.0, -5.0, 60.0]) {
        await tester.pumpWidget(_host(Particles(
          key: UniqueKey(),
          particles: particles,
          connectDots: true,
          connectionStyle: ConnectionStyle(maxDistance: distance),
        )));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull, reason: 'maxDistance $distance');
      }
    });
  });

  group('physics', () {
    test('overridden force methods are still used', () {
      _CountingPhysics.gravity = 0;
      _CountingPhysics.attract = 0;
      _CountingPhysics.clamp = 0;
      final physics = _CountingPhysics();
      final v = physics.integrate(Offset.zero, Offset.zero, 1);
      expect(v.dy, closeTo(10, 1e-9));
      expect(_CountingPhysics.gravity, 1);
      expect(_CountingPhysics.attract, 1);
      expect(_CountingPhysics.clamp, 1);
    });
  });

  group('bursts', () {
    test('an emitter driven by hand needs no initialize()', () {
      final controller = BurstEmitterController();
      final emitter = BurstEmitter(
          controller: controller, particleCount: 5, particleFactory: _spark);
      const size = Size(100, 100);
      emitter.updateParticles(0.016, 100, 100, size);
      controller.trigger();
      emitter.updateParticles(0.016, 100, 100, size);
      expect(emitter.particles, hasLength(5));
    });

    testWidgets('BurstEmitter.trigger fires that emitter alone',
        (tester) async {
      BurstEmitter make() => BurstEmitter(
            particleCount: 4,
            repeatCount: 1,
            initialDelay: const Duration(days: 1), // never, on its own
            particleFactory: _spark,
          );
      final a = make(), b = make();
      await tester.pumpWidget(
          _host(Particles(particles: const [], burstEmitters: [a, b])));
      await tester.pump();
      a.trigger(at: const Offset(12, 34));
      await tester.pump(const Duration(milliseconds: 16));
      expect(a.particles, hasLength(4));
      expect(b.particles, isEmpty);
    });
  });

  group('presets', () {
    Widget host(List<Widget> effects) => MaterialApp(
          home: Column(
            children: [for (final e in effects) Expanded(child: e)],
          ),
        );

    List<Particles> engines(WidgetTester tester) =>
        tester.widgetList<Particles>(find.byType(Particles)).toList();

    testWidgets('two confetti effects sharing a controller each fire once',
        (tester) async {
      final controller = BurstEmitterController();
      await tester.pumpWidget(host([
        ParticleEffect.confetti(
            controller: controller, autoPlay: true, count: 20),
        ParticleEffect.confetti(
            controller: controller, autoPlay: true, count: 20),
      ]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        [for (final e in engines(tester)) _alive(e.burstEmitters)],
        [20, 20],
      );
    });

    testWidgets(
        'confetti autoplay does not launch a firework on the same '
        'controller', (tester) async {
      final controller = BurstEmitterController();
      await tester.pumpWidget(host([
        ParticleEffect.fireworks(
            controller: controller, autoPlay: false, count: 10),
        ParticleEffect.confetti(
            controller: controller, autoPlay: true, count: 20),
      ]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        [for (final e in engines(tester)) _alive(e.burstEmitters)],
        [0, 20],
      );
    });

    testWidgets(
        'changing an option of a mounted confetti neither replays it nor '
        'removes what is flying', (tester) async {
      // A theme switch that changes `colors` must not set the confetti off
      // again, and must not make the pieces in the air vanish.
      final controller = BurstEmitterController();
      Widget confetti(Color color, int count) => host([
            ParticleEffect.confetti(
              controller: controller,
              autoPlay: true,
              count: count,
              colors: [color],
            ),
          ]);
      await tester.pumpWidget(confetti(Colors.red, 20));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(_alive(engines(tester).single.burstEmitters), 20);

      await tester.pumpWidget(confetti(Colors.blue, 30));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final flying = engines(tester)
          .single
          .burstEmitters
          .expand((e) => e.particles)
          .where((p) => !p.isExpired)
          .toList();
      expect(flying, hasLength(20), reason: 'no second volley, nothing lost');
      expect(flying.every((p) => p.color == Colors.red), isTrue);

      // The next volley uses the new options.
      controller.trigger();
      await tester.pump(const Duration(milliseconds: 16));
      final after = engines(tester)
          .single
          .burstEmitters
          .expand((e) => e.particles)
          .where((p) => !p.isExpired)
          .toList();
      expect(after.where((p) => p.color == Colors.blue), hasLength(30));
      expect(after.where((p) => p.color == Colors.red), hasLength(20));
    });

    testWidgets('an infinite dimension fills the parent', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Center(
          child: SizedBox(
            width: 320,
            height: 240,
            child: ParticleEffect.snow(
                width: double.infinity, height: double.infinity),
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(Particles)), const Size(320, 240));
    });

    testWidgets('embers accept a single color', (tester) async {
      await tester.pumpWidget(host([
        const ParticleEffect.embers(colors: [Color(0xFF00FF00)]),
      ]));
      final particles = engines(tester).single.particles;
      expect(particles, isNotEmpty);
      for (final p in particles) {
        expect(p.color, const Color(0xFF00FF00));
      }
    });
  });
}
