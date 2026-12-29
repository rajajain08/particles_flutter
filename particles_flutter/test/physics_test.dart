import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

void main() {
  const dt = 1 / 60;

  group('ParticlePhysics.integrate', () {
    test('gravity accelerates downward', () {
      const physics = ParticlePhysics(gravityScale: 100);
      final v = physics.integrate(Offset.zero, Offset.zero, 0.5);
      expect(v.dx, 0);
      expect(v.dy, closeTo(50, 1e-9));
    });

    test('matches the legacy helpers for gravity + attractors + cap', () {
      final physics = ParticlePhysics(
        gravityScale: 30,
        maxSpeed: 50,
        attractors: [
          Attractor(
            position: () => const Offset(100, 0),
            strength: 500,
            radius: 400,
          ),
        ],
      );
      const velocity = Offset(10, -5);
      const position = Offset(20, 30);
      var legacy = physics.applyGravity(velocity, dt);
      legacy += physics.applyAttractors(position, dt);
      legacy = physics.clampSpeed(legacy);
      final modern = physics.integrate(velocity, position, dt);
      expect(modern.dx, closeTo(legacy.dx, 1e-9));
      expect(modern.dy, closeTo(legacy.dy, 1e-9));
    });

    test('wind is a constant acceleration', () {
      const physics = ParticlePhysics(gravityScale: 0, wind: Offset(40, -10));
      final v = physics.integrate(Offset.zero, Offset.zero, 0.25);
      expect(v.dx, closeTo(10, 1e-9));
      expect(v.dy, closeTo(-2.5, 1e-9));
    });

    test('drag bleeds speed and gives gravity a terminal velocity', () {
      const physics = ParticlePhysics(gravityScale: 400, drag: 2);
      var v = const Offset(900, 0);
      for (var i = 0; i < 600; i++) {
        v = physics.integrate(v, Offset.zero, dt);
      }
      expect(v.dx.abs(), lessThan(1));
      expect(v.dy, closeTo(400 / 2, 2)); // g / drag
    });

    test('steering returns a disturbed particle to its cruise velocity', () {
      const physics = ParticlePhysics(gravityScale: 0, steering: 2);
      const cruise = Offset(0, 40);
      var v = const Offset(300, -200);
      for (var i = 0; i < 600; i++) {
        v = physics.integrate(v, Offset.zero, dt, cruiseVelocity: cruise);
      }
      expect(v.dx, closeTo(0, 0.01));
      expect(v.dy, closeTo(40, 0.01));
    });

    test('steering stays stable with a huge time step', () {
      const physics = ParticlePhysics(gravityScale: 0, steering: 50);
      final v = physics.integrate(const Offset(100, 0), Offset.zero, 10);
      expect(v.dx, inInclusiveRange(0, 100));
    });

    test('the tabulated turbulence field follows the exact formula', () {
      const physics = ParticlePhysics(
          gravityScale: 0, turbulence: 100, turbulenceScale: 120);
      const dt = 0.01;
      final k = 2 * pi / 120;
      final rng = Random(4);
      for (var n = 0; n < 500; n++) {
        final x = (rng.nextDouble() - 0.5) * 4000;
        final y = (rng.nextDouble() - 0.5) * 4000;
        final time = rng.nextDouble() * 5000;
        final x1 = x * k + time * 0.31, y1 = y * k - time * 0.23;
        final x2 = (x * 0.8 + y * 0.6) * k * 1.9 - time * 0.4;
        final y2 = (y * 0.8 - x * 0.6) * k * 1.9 + time * 0.29;
        final ax2 = -sin(x2) * sin(y2), ay2 = -cos(x2) * cos(y2);
        final exact = Offset(
          (-sin(x1) * sin(y1) * 0.65 + (ax2 * 0.8 - ay2 * 0.6) * 0.35) *
              100 *
              dt,
          (-cos(x1) * cos(y1) * 0.65 + (ax2 * 0.6 + ay2 * 0.8) * 0.35) *
              100 *
              dt,
        );
        final got =
            physics.integrate(Offset.zero, Offset(x, y), dt, time: time);
        // A table step is under a tenth of a degree: within 0.3% of the
        // strongest push.
        expect((got - exact).distance, lessThan(100 * dt * 0.003));
      }
    });

    test('turbulence survives positions that are not numbers', () {
      const physics = ParticlePhysics(gravityScale: 0, turbulence: 100);
      for (final position in const [
        Offset(double.nan, 0),
        Offset(double.infinity, double.negativeInfinity),
        Offset(1e300, -1e300),
      ]) {
        expect(
          () => physics.integrate(Offset.zero, position, 0.016, time: 3),
          returnsNormally,
        );
      }
    });

    test('turbulence pushes, stays bounded and varies across space', () {
      const physics = ParticlePhysics(
          gravityScale: 0, turbulence: 60, turbulenceScale: 100);
      final seen = <Offset>{};
      final rng = Random(4);
      for (var i = 0; i < 200; i++) {
        final position = Offset(rng.nextDouble() * 500, rng.nextDouble() * 500);
        final v = physics.integrate(Offset.zero, position, 1, time: i * 0.1);
        expect(v.dx.isFinite && v.dy.isFinite, isTrue);
        expect(v.distance, lessThanOrEqualTo(60 + 1e-9));
        seen.add(v);
      }
      expect(seen.length, greaterThan(150));
    });

    test('maxSpeed caps the result', () {
      const physics = ParticlePhysics(gravityScale: 10000, maxSpeed: 25);
      final v = physics.integrate(const Offset(30, 0), Offset.zero, 1);
      expect(v.distance, closeTo(25, 1e-9));
    });

    test('a default-constructed physics is just light gravity', () {
      const physics = ParticlePhysics();
      final v = physics.integrate(const Offset(5, 5), Offset.zero, 1);
      expect(v, const Offset(5, 5 + 9.8));
    });
  });

  group('Attractor', () {
    test('pulls toward its center and repels with negative strength', () {
      final pull = Attractor(
          position: () => const Offset(100, 0), strength: 100, radius: 200);
      final push = Attractor(
          position: () => const Offset(100, 0), strength: -100, radius: 200);
      expect(pull.forceOn(Offset.zero, 1).dx, greaterThan(0));
      expect(push.forceOn(Offset.zero, 1).dx, lessThan(0));
    });

    test('has no effect outside its radius or dead on its center', () {
      final a = Attractor(
          position: () => const Offset(100, 0), strength: 100, radius: 50);
      expect(a.forceOn(Offset.zero, 1), Offset.zero);
      expect(a.forceOn(const Offset(100, 0), 1), Offset.zero);
    });
  });

  group('in the engine', () {
    testWidgets('physics applies to the main particle list', (tester) async {
      final p = CircularParticle(
        radius: 2,
        color: Colors.white,
        velocity: Offset.zero,
        startPosition: const Offset(50, 0),
      );
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Particles(
          particles: [p],
          particlePhysics: const ParticlePhysics(gravityScale: 100),
        ),
      ));
      await tester.pump();
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(p.currentVelocity.dy, closeTo(100, 1e-6));
      expect(p.position.dy, greaterThan(40));
    });

    testWidgets('steering uses each particle\'s own initial velocity',
        (tester) async {
      final p = CircularParticle(
        radius: 2,
        color: Colors.white,
        velocity: const Offset(0, 30),
        startPosition: const Offset(400, 0),
      );
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Particles(
          particles: [p],
          particlePhysics: const ParticlePhysics(gravityScale: 0, steering: 3),
        ),
      ));
      await tester.pump();
      p.currentVelocity = const Offset(500, -500); // a gust
      for (var i = 0; i < 100; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(p.currentVelocity.dx, closeTo(0, 0.5));
      expect(p.currentVelocity.dy, closeTo(30, 0.5));
    });
  });
}
