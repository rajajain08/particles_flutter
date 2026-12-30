import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: deprecated_member_use_from_same_package
import 'package:particles_flutter/engine.dart' show from_lifetime;
import 'package:particles_flutter/particles_flutter.dart';
import 'package:particles_flutter/src/painters/particle_painter.dart';

CircularParticle _dot({
  Offset velocity = Offset.zero,
  Offset? at,
  double? lifetime,
}) =>
    CircularParticle(
      radius: 2,
      color: Colors.white,
      velocity: velocity,
      startPosition: at,
      lifetime: lifetime,
    );

Widget _host(Widget child) => Directionality(
      textDirection: TextDirection.ltr,
      child: child,
    );

void main() {
  group('sizing', () {
    testWidgets('fills its parent when width and height are omitted',
        (tester) async {
      final particles = List.generate(50, (_) => _dot());
      await tester.pumpWidget(_host(
        Center(
          child: SizedBox(
            width: 300,
            height: 200,
            child: Particles(particles: particles),
          ),
        ),
      ));
      expect(tester.getSize(find.byType(Particles)), const Size(300, 200));
      for (final p in particles) {
        expect(p.position.dx, inInclusiveRange(0, 300));
        expect(p.position.dy, inInclusiveRange(0, 200));
      }
      // Scattered, not stacked at the origin.
      expect(particles.map((p) => p.position).toSet().length, greaterThan(40));
    });

    testWidgets('explicit width and height still win', (tester) async {
      await tester.pumpWidget(_host(
        Center(
          child: Particles(particles: [_dot()], width: 120, height: 80),
        ),
      ));
      expect(tester.getSize(find.byType(Particles)), const Size(120, 80));
    });

    testWidgets('one explicit dimension, the other from the parent',
        (tester) async {
      await tester.pumpWidget(_host(
        Center(
          child: SizedBox(
            width: 300,
            child: Particles(particles: [_dot()], height: 50),
          ),
        ),
      ));
      expect(tester.getSize(find.byType(Particles)), const Size(300, 50));
    });

    testWidgets('waits for a non-empty size before scattering particles',
        (tester) async {
      final particles = List.generate(30, (_) => _dot());
      final size = ValueNotifier<double>(0);
      await tester.pumpWidget(_host(
        Center(
          child: ValueListenableBuilder<double>(
            valueListenable: size,
            builder: (context, value, _) => SizedBox(
              width: value,
              height: value,
              child: Particles(particles: particles),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 16));
      expect(particles.every((p) => p.position == Offset.zero), isTrue);

      size.value = 400;
      await tester.pump();
      expect(particles.where((p) => p.position != Offset.zero).length,
          greaterThan(25));
      size.dispose();
    });

    testWidgets('unbounded parent falls back to the screen size',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: ListView(children: [
          Particles(particles: [_dot()]),
        ]),
      ));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(Particles)).height, 600);
    });
  });

  group('overlay behaviour', () {
    testWidgets('taps pass through to widgets underneath', (tester) async {
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        home: Stack(
          children: [
            Center(
              child: ElevatedButton(
                onPressed: () => taps++,
                child: const Text('tap me'),
              ),
            ),
            Positioned.fill(
              child: Particles(particles: List.generate(20, (_) => _dot())),
            ),
          ],
        ),
      ));
      await tester.tap(find.text('tap me'), warnIfMissed: true);
      expect(taps, 1);
    });

    testWidgets('repaints in its own layer', (tester) async {
      await tester.pumpWidget(_host(Particles(particles: [_dot()])));
      expect(
        find.descendant(
          of: find.byType(Particles),
          matching: find.byType(RepaintBoundary),
        ),
        findsOneWidget,
      );
    });

    testWidgets('clipBehavior clips the canvas', (tester) async {
      await tester.pumpWidget(_host(
        Particles(particles: [_dot()], clipBehavior: Clip.hardEdge),
      ));
      expect(
        find.descendant(
          of: find.byType(Particles),
          matching: find.byType(ClipRect),
        ),
        findsOneWidget,
      );
    });
  });

  group('time', () {
    testWidgets('velocity is in pixels per second', (tester) async {
      final p =
          _dot(velocity: const Offset(100, -50), at: const Offset(50, 50));
      await tester.pumpWidget(_host(Particles(particles: [p])));
      await tester.pump(); // first tick: zero delta
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(p.position.dx, closeTo(60, 1e-6));
      expect(p.position.dy, closeTo(45, 1e-6));
    });

    testWidgets('a long frame cannot fling particles across the screen',
        (tester) async {
      final p = _dot(velocity: const Offset(100, 0), at: const Offset(10, 10));
      await tester.pumpWidget(_host(Particles(particles: [p])));
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      // Clamped to a tenth of a second.
      expect(p.position.dx, closeTo(20, 1e-6));
    });

    testWidgets('timeScale speeds the simulation up and down', (tester) async {
      final fast = _dot(velocity: const Offset(100, 0), at: Offset.zero);
      final slow = _dot(velocity: const Offset(100, 0), at: Offset.zero);
      await tester.pumpWidget(_host(Column(children: [
        Expanded(child: Particles(particles: [fast], timeScale: 2)),
        Expanded(child: Particles(particles: [slow], timeScale: 0.5)),
      ])));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(fast.position.dx, closeTo(20, 1e-6));
      expect(slow.position.dx, closeTo(5, 1e-6));
    });

    testWidgets('paused freezes particles and schedules no frames',
        (tester) async {
      final p = _dot(velocity: const Offset(100, 0), at: Offset.zero);
      final paused = ValueNotifier(false);
      await tester.pumpWidget(_host(
        ValueListenableBuilder<bool>(
          valueListenable: paused,
          builder: (context, value, _) =>
              Particles(particles: [p], paused: value),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(p.position.dx, closeTo(10, 1e-6));
      expect(tester.binding.hasScheduledFrame, isTrue);

      paused.value = true;
      await tester.pump(); // rebuild stops the ticker...
      await tester.pump(const Duration(milliseconds: 16)); // ...last frame
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pump(const Duration(seconds: 1));
      expect(p.position.dx, closeTo(10, 1e-6));

      paused.value = false;
      await tester.pump(); // rebuild + restart ticker
      await tester.pump(const Duration(milliseconds: 16)); // zero-delta tick
      await tester.pump(const Duration(milliseconds: 100));
      expect(p.position.dx, closeTo(20, 1e-6));
      paused.dispose();
    });

    testWidgets('starts paused when asked to', (tester) async {
      final p = _dot(velocity: const Offset(100, 0), at: Offset.zero);
      await tester.pumpWidget(_host(Particles(particles: [p], paused: true)));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(p.position, Offset.zero);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('determinism', () {
    testWidgets('a seeded Random reproduces the scene', (tester) async {
      Future<List<Offset>> run(int seed) async {
        final particles = List.generate(20,
            (i) => _dot(velocity: Offset(i * 3.0, 20), lifetime: 1 + i / 10));
        await tester.pumpWidget(_host(
          Particles(
            key: UniqueKey(),
            particles: particles,
            random: Random(seed),
            boundType: BoundType.wrapAround,
          ),
        ));
        await tester.pump();
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        return [for (final p in particles) p.position];
      }

      final a = await run(42);
      final b = await run(42);
      final c = await run(43);
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });

  group('particles', () {
    test('start moving at their velocity without engine seeding', () {
      final p = _dot(velocity: const Offset(3, 4));
      expect(p.currentVelocity, const Offset(3, 4));
    });

    testWidgets('a particle swapped into a running list moves', (tester) async {
      final particles = <Particle>[_dot(at: const Offset(10, 10))];
      await tester.pumpWidget(_host(Particles(particles: particles)));
      await tester.pump();
      final late = _dot(velocity: const Offset(100, 0), at: const Offset(0, 5));
      particles[0] = late;
      await tester.pump(const Duration(milliseconds: 100));
      expect(late.position.dx, closeTo(10, 1e-6));
    });

    test('opacity multiplies the color alpha instead of replacing it', () {
      final p = CircularParticle(
        radius: 2,
        color: Colors.white.withValues(alpha: 0.5),
        velocity: Offset.zero,
        lifetime: 1,
        endOpacity: 0,
      );
      expect(p.paintColor.a, closeTo(0.5, 1e-3));
      p.updateCurrentOpacity = 0.5;
      expect(p.paintColor.a, closeTo(0.25, 1e-3));
      p.updateCurrentOpacity = 0;
      expect(p.paintColor.a, 0);
    });

    test('natural setters and legacy update* setters are the same thing', () {
      final p = _dot();
      p.position = const Offset(1, 2);
      expect(p.position, const Offset(1, 2));
      p.updatePosition = const Offset(3, 4);
      expect(p.position, const Offset(3, 4));
      p.rotation = 1;
      p.updateRotation = 2;
      expect(p.rotation, 2);
      p.currentVelocity = const Offset(5, 6);
      p.updateVelocity = const Offset(7, 8);
      expect(p.currentVelocity, const Offset(7, 8));
      p.age = 3;
      p.updateAge = 4;
      expect(p.age, 4);
    });

    testWidgets('lifetime animates color, scale and opacity', (tester) async {
      final p = CircularParticle(
        radius: 2,
        color: const Color(0xFFFF0000),
        velocity: Offset.zero,
        startPosition: const Offset(20, 20),
        lifetime: 1000, // so the staggered start age is the only progress
        endColor: const Color(0xFF0000FF),
        startScale: 1,
        endScale: 3,
        startOpacity: 1,
        endOpacity: 0,
      );
      await tester.pumpWidget(_host(Particles(particles: [p])));
      final t = p.lifetimeProgress;
      expect(p.currentScale, closeTo(1 + 2 * t, 1e-6));
      expect(p.currentOpacity, closeTo(1 - t, 1e-6));
      expect(p.currentColor.r, closeTo(1 - t, 0.01));
      expect(p.currentColor.b, closeTo(t, 0.01));
    });

    test('triangle fade peaks at mid-life', () {
      final p = CircularParticle(
        radius: 2,
        color: Colors.white,
        velocity: Offset.zero,
        lifetime: 2,
        startOpacity: 0,
        endOpacity: 0,
      );
      expect(p.currentOpacity, 0);
      p.age = 1;
      // ignore: deprecated_member_use_from_same_package
      from_lifetime(p);
      expect(p.currentOpacity, closeTo(1, 1e-6));
      p.age = 0.5;
      // ignore: deprecated_member_use_from_same_package
      from_lifetime(p);
      expect(p.currentOpacity, closeTo(0.5, 1e-6));
    });

    testWidgets('expired particles respawn and report through the callback',
        (tester) async {
      final expired = <Particle>[];
      final p = _dot(at: const Offset(5, 5), lifetime: 0.2);
      await tester.pumpWidget(_host(
        Particles(particles: [p], onParticleExpired: expired.add),
      ));
      await tester.pump();
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(expired, isNotEmpty);
      expect(expired.first, same(p));
      expect(p.age, lessThan(0.2));
    });
  });

  group('bounds', () {
    test('lowerCamelCase aliases equal the original values', () {
      expect(BoundType.none, BoundType.None);
      expect(BoundType.wrapAround, BoundType.WrapAround);
      expect(BoundType.bounce, BoundType.Bounce);
      expect(BoundType.values, hasLength(3));
    });

    testWidgets('wrapAround re-enters from the opposite edge', (tester) async {
      final p = _dot(velocity: const Offset(100, 0), at: const Offset(95, 50));
      await tester.pumpWidget(_host(
        Center(
          child: Particles(
            particles: [p],
            width: 100,
            height: 100,
            boundType: BoundType.wrapAround,
          ),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(p.position.dx, closeTo(5, 1e-6));
    });

    testWidgets('bounce reflects the velocity', (tester) async {
      final p = _dot(velocity: const Offset(100, 0), at: const Offset(95, 50));
      await tester.pumpWidget(_host(
        Center(
          child: Particles(
            particles: [p],
            width: 100,
            height: 100,
            boundType: BoundType.bounce,
          ),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // A dot of radius 2: its side touches the edge, its middle is 2 short.
      expect(p.position.dx, 98);
      expect(p.currentVelocity.dx, -100);
    });

    testWidgets('a particle bounces on its side, whatever its shape and size',
        (tester) async {
      final particles = <Particle>[
        CircularParticle(
            radius: 10, color: Colors.white, velocity: const Offset(300, 0)),
        RectangularParticle(
            width: 30,
            height: 8,
            color: Colors.white,
            velocity: const Offset(300, 200)),
        // Half size: half the reach.
        CircularParticle(
            radius: 10,
            startScale: 0.5,
            color: Colors.white,
            velocity: const Offset(-300, -200)),
        PathParticle(
            path: ParticlePaths.star(radius: 12),
            color: Colors.white,
            velocity: const Offset(200, 300)),
        TextParticle(text: 'A', fontSize: 20, velocity: const Offset(250, 250)),
      ];
      final halves = [
        const Size(10, 10),
        const Size(15, 4),
        const Size(5, 5),
        particles[3].bodySize / 2,
        const Size(10, 10),
      ];
      expect(halves[3].width, inInclusiveRange(10, 12.1));
      await tester.pumpWidget(_host(
        Center(
          child: Particles(
            particles: particles,
            width: 200,
            height: 120,
            boundType: BoundType.bounce,
            random: Random(3),
          ),
        ),
      ));
      final touched = List.generate(particles.length, (_) => <String>{});
      for (var frame = 0; frame < 400; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        for (var i = 0; i < particles.length; i++) {
          final at = particles[i].position, half = halves[i];
          // Never further out than where its side meets the edge...
          expect(at.dx, inInclusiveRange(half.width, 200 - half.width));
          expect(at.dy, inInclusiveRange(half.height, 120 - half.height));
          // ...and it does get that far.
          if (at.dx == half.width) touched[i].add('left');
          if (at.dx == 200 - half.width) touched[i].add('right');
          if (at.dy == half.height) touched[i].add('top');
          if (at.dy == 120 - half.height) touched[i].add('bottom');
        }
      }
      expect(touched.first, {'left', 'right'});
      for (final edges in touched.skip(1)) {
        expect(edges, {'left', 'right', 'top', 'bottom'});
      }
    });

    testWidgets('a shape that does not say how big it is bounces on its middle',
        (tester) async {
      final p = _Sizeless()..position = const Offset(95, 50);
      await tester.pumpWidget(_host(
        Center(
          child: Particles(
            particles: [p],
            width: 100,
            height: 100,
            boundType: BoundType.bounce,
          ),
        ),
      ));
      await tester.pump();
      p.position = const Offset(95, 50);
      await tester.pump(const Duration(milliseconds: 100));
      expect(p.bodySize, Size.zero);
      expect(p.position.dx, 100);
      expect(p.currentVelocity.dx, -100);
    });

    testWidgets('a particle wider than the canvas stays in the middle of it',
        (tester) async {
      final p = CircularParticle(
          radius: 80, color: Colors.white, velocity: const Offset(50, 30));
      await tester.pumpWidget(_host(
        Center(
          child: Particles(
            particles: [p],
            width: 100,
            height: 100,
            boundType: BoundType.bounce,
          ),
        ),
      ));
      for (var frame = 0; frame < 30; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(p.position, const Offset(50, 50));
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('connectDots', () {
    int bruteForcePairs(List<Particle> particles, double maxDistance) {
      var pairs = 0;
      for (var i = 0; i < particles.length; i++) {
        for (var j = i + 1; j < particles.length; j++) {
          if ((particles[i].position - particles[j].position).distance <
              maxDistance) {
            pairs++;
          }
        }
      }
      return pairs;
    }

    /// Number of line segments the engine draws in one frame, whether they
    /// go out one `drawLine` at a time, batched through `drawRawPoints`, or
    /// as one batch of quads (`drawVertices`, which cannot be read back:
    /// the painter says how many lines went into it).
    int drawnLines(WidgetTester tester) {
      final paint = tester.widget<CustomPaint>(find.descendant(
        of: find.byType(Particles),
        matching: find.byType(CustomPaint),
      ));
      final canvas = TestRecordingCanvas();
      paint.painter!.paint(canvas, paint.size);
      var lines = ParticlePainter.debugBatchedLineCount;
      for (final call in canvas.invocations) {
        final invocation = call.invocation;
        if (invocation.memberName == #drawLine) {
          lines++;
        } else if (invocation.memberName == #drawRawPoints) {
          lines +=
              (invocation.positionalArguments[1] as Float32List).length ~/ 4;
        }
      }
      return lines;
    }

    Future<void> expectLines(
      WidgetTester tester,
      List<Particle> particles,
      double maxDistance, {
      Color? lineColor,
      bool batched = true,
    }) async {
      await tester.pumpWidget(_host(
        Particles(
          key: UniqueKey(),
          particles: particles,
          batched: batched,
          connectDots: true,
          connectionStyle:
              ConnectionStyle(maxDistance: maxDistance, color: lineColor),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final expected = bruteForcePairs(particles, maxDistance);
      expect(expected, greaterThan(0), reason: 'test needs some pairs');
      expect(drawnLines(tester), expected);
    }

    testWidgets('small scenes (brute force) connect every close pair',
        (tester) async {
      final rng = Random(1);
      final particles = List.generate(
        30,
        (_) => _dot(at: Offset(rng.nextDouble() * 300, rng.nextDouble() * 300)),
      );
      await expectLines(tester, particles, 80);
    });

    testWidgets('large scenes (spatial grid) find exactly the same pairs',
        (tester) async {
      final rng = Random(2);
      final particles = List.generate(
        400,
        (_) => _dot(at: Offset(rng.nextDouble() * 800, rng.nextDouble() * 600)),
      );
      await expectLines(tester, particles, 60);
    });

    testWidgets('grid copes with particles far outside the canvas',
        (tester) async {
      final rng = Random(3);
      final particles = List.generate(
        200,
        (_) => _dot(
            at: Offset(rng.nextDouble() * 400 - 200, rng.nextDouble() * 400)),
      )
        ..add(_dot(at: const Offset(-90000, 120000)))
        ..add(_dot(at: const Offset(250000, -40000)));
      await expectLines(tester, particles, 45);
    });

    testWidgets('mixed particle colors still draw every line', (tester) async {
      final rng = Random(6);
      final particles = List.generate(
        120,
        (i) => CircularParticle(
          radius: 2,
          color: i.isEven ? Colors.red : Colors.blue,
          velocity: Offset.zero,
          startPosition: Offset(rng.nextDouble() * 500, rng.nextDouble() * 400),
        ),
      );
      final canvas = find.descendant(
        of: find.byType(Particles),
        matching: find.byType(CustomPaint),
      );
      // Every line has its own color in a batch of quads: one draw call.
      await expectLines(tester, particles, 70);
      expect(canvas, paintsExactlyCountTimes(#drawLine, 0));
      expect(canvas, paintsExactlyCountTimes(#drawVertices, 1));
      // Without batching, different colors cannot share a call: one
      // drawLine per pair.
      await expectLines(tester, particles, 70, batched: false);
      expect(
        canvas,
        paintsExactlyCountTimes(#drawLine, bruteForcePairs(particles, 70)),
      );
    });

    testWidgets('same-colored lines are batched into a few draw calls',
        (tester) async {
      final rng = Random(7);
      final particles = List.generate(
        300,
        (_) => _dot(at: Offset(rng.nextDouble() * 800, rng.nextDouble() * 600)),
      );
      final canvas = find.descendant(
        of: find.byType(Particles),
        matching: find.byType(CustomPaint),
      );
      // One call for all of them...
      await expectLines(tester, particles, 90, lineColor: Colors.white24);
      expect(canvas, paintsExactlyCountTimes(#drawLine, 0));
      expect(canvas, paintsExactlyCountTimes(#drawRawPoints, 0));
      expect(canvas, paintsExactlyCountTimes(#drawVertices, 1));
      // ...and with batching off, one per step of the distance fade, as
      // before.
      await expectLines(tester, particles, 90,
          lineColor: Colors.white24, batched: false);
      expect(canvas, paintsExactlyCountTimes(#drawLine, 0));
      expect(canvas, isNot(paintsExactlyCountTimes(#drawRawPoints, 0)));
      expect(canvas, paintsExactlyCountTimes(#drawVertices, 0));
    });

    testWidgets('grid copes with every particle on one spot', (tester) async {
      final particles =
          List.generate(80, (_) => _dot(at: const Offset(50, 50)));
      await expectLines(tester, particles, 30);
    });
  });

  group('interaction', () {
    testWidgets('a tap pushes nearby particles out to the tap radius',
        (tester) async {
      final near = _dot(at: const Offset(110, 100));
      final far = _dot(at: const Offset(300, 300));
      await tester.pumpWidget(_host(
        Particles(
          particles: [near, far],
          interaction: const ParticleInteraction(
            awayRadius: 50,
            onTapAnimation: false,
          ),
        ),
      ));
      await tester.tapAt(const Offset(100, 100));
      await tester.pump();
      expect(near.position.dx, closeTo(150, 1e-6));
      expect(near.position.dy, closeTo(100, 1e-6));
      expect(far.position, const Offset(300, 300));
    });

    testWidgets('an animated tap glides particles away and cleans up',
        (tester) async {
      final near = _dot(at: const Offset(110, 100));
      await tester.pumpWidget(_host(
        Particles(
          particles: [near],
          interaction: const ParticleInteraction(
            awayRadius: 50,
            awayAnimationDuration: Duration(milliseconds: 200),
            awayAnimationCurve: Curves.linear,
          ),
        ),
      ));
      await tester.tapAt(const Offset(100, 100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(near.position.dx, closeTo(130, 1));
      await tester.pump(const Duration(milliseconds: 150));
      expect(near.position.dx, closeTo(150, 1e-6));
      // Removing the widget mid-way through another tap must not leak tickers.
      await tester.tapAt(const Offset(140, 100));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });

    testWidgets('a particle exactly under the tap does not become NaN',
        (tester) async {
      final p = _dot(at: const Offset(100, 100));
      await tester.pumpWidget(_host(
        Particles(
          particles: [p],
          interaction:
              const ParticleInteraction(awayRadius: 50, onTapAnimation: false),
        ),
      ));
      await tester.tapAt(const Offset(100, 100));
      await tester.pump();
      expect(p.position.dx.isFinite && p.position.dy.isFinite, isTrue);
    });
  });
}

/// A custom shape that does not override [Particle.bodySize].
class _Sizeless extends Particle {
  _Sizeless()
      : super(color: const Color(0xFFFFFFFF), velocity: const Offset(100, 0));

  @override
  void drawParticle(Canvas canvas, Size size) {}
}
