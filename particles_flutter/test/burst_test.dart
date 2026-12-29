import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

Particle _spark(int index, int total, {double lifetime = 1}) =>
    CircularParticle(
      radius: 2,
      color: Colors.orange,
      velocity: Offset.zero,
      lifetime: lifetime,
      endOpacity: 0,
    );

Widget _engine(List<BurstEmitter> emitters, {Key? key, bool paused = false}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Particles(
        key: key,
        particles: const [],
        burstEmitters: emitters,
        paused: paused,
        width: 400,
        height: 300,
      ),
    );

int _alive(BurstEmitter emitter) =>
    emitter.particles.where((p) => !p.isExpired).length;

Future<void> _run(WidgetTester tester, double seconds) async {
  final ticks = (seconds * 20).round();
  for (var i = 0; i < ticks; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  group('automatic bursts', () {
    testWidgets('fire once by default, from the canvas center', (tester) async {
      final emitter = BurstEmitter(
        particleCount: 12,
        pattern: const RadialBurst(minSpeed: 0, maxSpeed: 0),
        particleFactory: (i, t) => _spark(i, t, lifetime: 100),
      );
      await tester.pumpWidget(_engine([emitter]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(emitter.particles, hasLength(12));
      for (final p in emitter.particles) {
        expect(p.position, const Offset(200, 150));
      }
      await _run(tester, 2);
      expect(emitter.particles, hasLength(12), reason: 'only one burst');
    });

    testWidgets('respect initialDelay, repeatCount and repeatInterval',
        (tester) async {
      final emitter = BurstEmitter(
        particleCount: 5,
        initialDelay: const Duration(milliseconds: 500),
        repeatCount: 3,
        repeatInterval: const Duration(seconds: 1),
        particleFactory: (i, t) => _spark(i, t, lifetime: 100),
      );
      await tester.pumpWidget(_engine([emitter]));
      await tester.pump();
      await _run(tester, 0.4);
      expect(emitter.particles, isEmpty);
      await _run(tester, 0.2); // t = 0.6
      expect(emitter.particles, hasLength(5));
      await _run(tester, 1.0); // t = 1.6
      expect(emitter.particles, hasLength(10));
      await _run(tester, 1.0); // t = 2.6
      expect(emitter.particles, hasLength(15));
      await _run(tester, 3.0);
      expect(emitter.particles, hasLength(15), reason: 'three bursts only');
    });

    testWidgets('repeatCount 0 repeats forever, reusing expired slots',
        (tester) async {
      final emitter = BurstEmitter(
        particleCount: 10,
        repeatCount: 0,
        repeatInterval: const Duration(milliseconds: 500),
        particleFactory: (i, t) => _spark(i, t, lifetime: 0.3),
      );
      await tester.pumpWidget(_engine([emitter]));
      await tester.pump();
      await _run(tester, 5);
      // Each burst is dead before the next one fires, so the pool never
      // needs more than one burst worth of slots.
      expect(emitter.particles, hasLength(10));
    });

    testWidgets('run on the engine clock: pausing pauses the schedule',
        (tester) async {
      final emitter = BurstEmitter(
        particleCount: 4,
        initialDelay: const Duration(milliseconds: 300),
        particleFactory: (i, t) => _spark(i, t, lifetime: 100),
      );
      await tester.pumpWidget(_engine([emitter], paused: true));
      await _run(tester, 2);
      expect(emitter.particles, isEmpty);
      await tester.pumpWidget(_engine([emitter]));
      await tester.pump();
      await _run(tester, 0.5);
      expect(emitter.particles, hasLength(4));
    });

    testWidgets('leave no timers behind when the widget goes away',
        (tester) async {
      final emitter = BurstEmitter(
        particleCount: 4,
        repeatCount: 0,
        repeatInterval: const Duration(milliseconds: 100),
        particleFactory: _spark,
      );
      await tester.pumpWidget(_engine([emitter]));
      await _run(tester, 0.5);
      await tester.pumpWidget(const SizedBox());
      // The test binding fails the test if a Timer is still pending here.
      expect(emitter.particles, isEmpty, reason: 'pool released on dispose');
    });
  });

  group('BurstEmitterController', () {
    testWidgets('an emitter with a controller only fires when triggered',
        (tester) async {
      final controller = BurstEmitterController();
      final emitter = BurstEmitter(
        controller: controller,
        particleCount: 6,
        particleFactory: (i, t) => _spark(i, t, lifetime: 100),
      );
      await tester.pumpWidget(_engine([emitter]));
      await tester.pump();
      await _run(tester, 1);
      expect(emitter.particles, isEmpty);

      controller.trigger();
      expect(controller.hasPendingTrigger, isTrue);
      await tester.pump(const Duration(milliseconds: 16));
      expect(emitter.particles, hasLength(6));
      expect(controller.hasPendingTrigger, isFalse);

      controller
        ..trigger()
        ..trigger();
      await tester.pump(const Duration(milliseconds: 16));
      expect(emitter.particles, hasLength(18));
    });

    testWidgets('trigger(at:) bursts at that point', (tester) async {
      final controller = BurstEmitterController();
      final emitter = BurstEmitter(
        controller: controller,
        particleCount: 3,
        pattern: const RadialBurst(minSpeed: 0, maxSpeed: 0),
        position: (size) => const Offset(1, 1),
        particleFactory: (i, t) => _spark(i, t, lifetime: 100),
      );
      await tester.pumpWidget(_engine([emitter]));
      await tester.pump();
      controller.trigger(at: const Offset(77, 33));
      await tester.pump(const Duration(milliseconds: 16));
      expect(emitter.particles.map((p) => p.position).toSet(),
          {const Offset(77, 33)});

      controller.trigger();
      await tester.pump(const Duration(milliseconds: 16));
      expect(emitter.particles.map((p) => p.position).toSet(),
          {const Offset(77, 33), const Offset(1, 1)});
    });

    testWidgets('one controller fires every emitter attached to it',
        (tester) async {
      final controller = BurstEmitterController();
      BurstEmitter make() => BurstEmitter(
            controller: controller,
            particleCount: 5,
            particleFactory: (i, t) => _spark(i, t, lifetime: 100),
          );
      final a = make(), b = make(), c = make();
      await tester.pumpWidget(_engine([a, b, c]));
      await tester.pump();
      controller.trigger();
      await tester.pump(const Duration(milliseconds: 16));
      expect(a.particles, hasLength(5));
      expect(b.particles, hasLength(5));
      expect(c.particles, hasLength(5));
    });

    testWidgets('triggers sent before the emitters exist are not lost',
        (tester) async {
      final controller = BurstEmitterController()..trigger();
      BurstEmitter make() => BurstEmitter(
            controller: controller,
            particleCount: 5,
            particleFactory: (i, t) => _spark(i, t, lifetime: 100),
          );
      final a = make(), b = make();
      await tester.pumpWidget(_engine([a, b]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(a.particles, hasLength(5));
      expect(b.particles, hasLength(5));
      // ...and they are not replayed afterwards.
      await _run(tester, 1);
      expect(a.particles, hasLength(5));
    });

    testWidgets('stop ignores triggers until reset', (tester) async {
      final controller = BurstEmitterController();
      final emitter = BurstEmitter(
        controller: controller,
        particleCount: 2,
        particleFactory: (i, t) => _spark(i, t, lifetime: 100),
      );
      await tester.pumpWidget(_engine([emitter]));
      await tester.pump();
      controller.trigger();
      controller.stop();
      expect(controller.isStopped, isTrue);
      controller.trigger();
      await tester.pump(const Duration(milliseconds: 16));
      expect(emitter.particles, isEmpty);

      controller.reset();
      controller.trigger();
      await tester.pump(const Duration(milliseconds: 16));
      expect(emitter.particles, hasLength(2));
    });

    test('consumeTrigger drains triggers queued with no emitter attached', () {
      final controller = BurstEmitterController()
        ..trigger()
        ..trigger();
      expect(controller.consumeTrigger(), isTrue);
      expect(controller.consumeTrigger(), isTrue);
      expect(controller.consumeTrigger(), isFalse);
    });
  });

  group('pool', () {
    testWidgets('never grows beyond maxPoolSize; oldest sparks are reclaimed',
        (tester) async {
      final controller = BurstEmitterController();
      final emitter = BurstEmitter(
        controller: controller,
        particleCount: 10,
        maxPoolSize: 25,
        particleFactory: (i, t) => _spark(i, t, lifetime: 100),
      );
      await tester.pumpWidget(_engine([emitter]));
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        controller.trigger();
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(emitter.particles, hasLength(25));
      expect(_alive(emitter), 25);
    });

    testWidgets('expired particles are skipped and their slots reused',
        (tester) async {
      final controller = BurstEmitterController();
      var built = 0;
      final emitter = BurstEmitter(
        controller: controller,
        particleCount: 8,
        particleFactory: (i, t) {
          built++;
          return _spark(i, t, lifetime: 0.2);
        },
      );
      await tester.pumpWidget(_engine([emitter]));
      await tester.pump();
      controller.trigger();
      await _run(tester, 0.5);
      expect(_alive(emitter), 0);
      controller.trigger();
      await tester.pump(const Duration(milliseconds: 16));
      expect(_alive(emitter), 8);
      expect(built, 8, reason: 'second burst reuses the first burst\'s slots');
    });

    testWidgets('survives the engine being re-keyed around it', (tester) async {
      final controller = BurstEmitterController();
      final emitter = BurstEmitter(
        controller: controller,
        particleCount: 4,
        particleFactory: (i, t) => _spark(i, t, lifetime: 100),
      );
      final emitters = [emitter];
      await tester.pumpWidget(_engine(emitters, key: const ValueKey(1)));
      await tester.pump();
      // New engine state is created before the old one is disposed.
      await tester.pumpWidget(_engine(emitters, key: const ValueKey(2)));
      await tester.pump();
      controller.trigger();
      await tester.pump(const Duration(milliseconds: 16));
      expect(emitter.particles, hasLength(4));
    });

    testWidgets('an emitter can be reused after its engine is gone',
        (tester) async {
      final emitter = BurstEmitter(
        particleCount: 4,
        particleFactory: (i, t) => _spark(i, t, lifetime: 100),
      );
      await tester.pumpWidget(_engine([emitter]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(emitter.particles, hasLength(4));
      await tester.pumpWidget(const SizedBox());
      expect(emitter.particles, isEmpty);
      await tester.pumpWidget(_engine([emitter]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(emitter.particles, hasLength(4), reason: 'schedule restarted');
    });

    testWidgets('swapping the emitter list detaches the old emitters',
        (tester) async {
      BurstEmitter make() => BurstEmitter(
            particleCount: 4,
            particleFactory: (i, t) => _spark(i, t, lifetime: 100),
          );
      final first = make(), second = make();
      await tester.pumpWidget(_engine([first]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(first.particles, hasLength(4));
      await tester.pumpWidget(_engine([second]));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(first.particles, isEmpty);
      expect(second.particles, hasLength(4));
    });
  });

  group('burst physics and patterns', () {
    testWidgets('bursts get the full physics, not just gravity',
        (tester) async {
      final emitter = BurstEmitter(
        particleCount: 20,
        pattern: const RadialBurst(minSpeed: 400, maxSpeed: 400),
        physics: const ParticlePhysics(gravityScale: 0, drag: 5),
        particleFactory: (i, t) => _spark(i, t, lifetime: 100),
      );
      await tester.pumpWidget(_engine([emitter]));
      await tester.pump();
      await _run(tester, 3);
      for (final p in emitter.particles) {
        expect(p.currentVelocity.distance, lessThan(5));
      }
    });

    test('patterns produce velocities in the advertised range', () {
      final rng = Random(5);
      for (var i = 0; i < 100; i++) {
        final radial = const RadialBurst(minSpeed: 100, maxSpeed: 200)
            .resolveVelocity(i, 100, rng);
        expect(radial.distance, inInclusiveRange(100, 200));

        final cone = const ConeBurst(
          angle: -pi / 2,
          spread: 0.3,
          minSpeed: 100,
          maxSpeed: 200,
        ).resolveVelocity(i, 100, rng);
        expect(cone.distance, inInclusiveRange(100, 200 + 1e-9));
        expect(cone.dy, lessThan(0), reason: 'cone points up');
        expect(cone.direction, inInclusiveRange(-pi / 2 - 0.3, -pi / 2 + 0.3));

        final jet = const DirectionalBurst(
          angle: 0,
          spreadVariance: 0.1,
          minSpeed: 50,
          maxSpeed: 60,
        ).resolveVelocity(i, 100, rng);
        expect(jet.dx, greaterThan(0));
        expect(jet.direction.abs(), lessThanOrEqualTo(0.1 + 1e-9));
      }
      final custom = CustomBurst((index, total) => Offset(index * 1.0, 7))
          .resolveVelocity(3, 10, rng);
      expect(custom, const Offset(3, 7));
    });

    testWidgets('Emitter.burst is the same as the BurstEmitter constructor',
        (tester) async {
      final emitter = Emitter.burst(
        particleCount: 7,
        particleFactory: (i, t) => _spark(i, t, lifetime: 100),
      );
      await tester.pumpWidget(_engine([emitter]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(emitter.particles, hasLength(7));
    });

    testWidgets('trails are recorded only when the emitter enables them',
        (tester) async {
      BurstEmitter make(bool trails) => BurstEmitter(
            particleCount: 3,
            enableTrails: trails,
            particleFactory: (i, t) => CircularParticle(
              radius: 2,
              color: Colors.white,
              velocity: Offset.zero,
              lifetime: 100,
              trailEnabled: true,
            ),
          );
      final withTrails = make(true), without = make(false);
      await tester.pumpWidget(_engine([withTrails, without]));
      await tester.pump();
      await _run(tester, 0.5);
      expect(withTrails.particles.first.trailCount, greaterThan(1));
      expect(without.particles.first.trailCount, 0);
    });
  });
}
