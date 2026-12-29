// What a particle looks like the moment it starts over: no pop into view,
// no leftover size from its last life, and the tilt its factory gave it.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

Widget _host(Widget child, {Size size = const Size(400, 300)}) => MaterialApp(
      home: Center(
        child: SizedBox(width: size.width, height: size.height, child: child),
      ),
    );

Future<void> _run(WidgetTester tester, double seconds, {int fps = 60}) async {
  final frames = (seconds * fps).round();
  for (var i = 0; i < frames; i++) {
    await tester.pump(Duration(microseconds: 1000000 ~/ fps));
  }
}

void main() {
  testWidgets('a particle that fades in does not pop into view on a respawn',
      (tester) async {
    final particles = [
      for (var i = 0; i < 40; i++)
        CircularParticle(
          radius: 3,
          color: Colors.white,
          velocity: Offset.zero,
          lifetime: 1,
          startOpacity: 0,
          endOpacity: 0,
        ),
    ];
    var respawns = 0;
    var brightestStart = 0.0;
    final wasOld = List<bool>.filled(particles.length, false);
    await tester.pumpWidget(_host(Particles(
      particles: particles,
      random: Random(4),
      onTick: (list, _) {
        for (var i = 0; i < list.length; i++) {
          final p = list[i];
          final old = p.lifetimeProgress > 0.5;
          if (wasOld[i] && !old) {
            respawns++;
            brightestStart = max(brightestStart, p.currentOpacity);
          }
          wasOld[i] = old;
        }
      },
    )));
    await _run(tester, 4);
    expect(respawns, greaterThan(80));
    // One frame into a one-second fade is 1/60 of the way to mid-life.
    expect(brightestStart, lessThan(0.05));
  });

  testWidgets('respawned particles still drift apart in time', (tester) async {
    final particles = [
      for (var i = 0; i < 30; i++)
        CircularParticle(
          radius: 3,
          color: Colors.white,
          velocity: Offset.zero,
          lifetime: 1,
          endOpacity: 0,
        ),
    ];
    await tester.pumpWidget(_host(Particles(
      particles: particles,
      random: Random(9),
    )));
    await _run(tester, 3.5);
    final ages = particles.map((p) => p.age).toList()..sort();
    expect(ages.last - ages.first, greaterThan(0.1));
  });

  testWidgets(
      'a particle recycled at the edge is back to its first look that frame',
      (tester) async {
    final particle = CircularParticle(
      radius: 3,
      color: Colors.white,
      velocity: const Offset(0, -400),
      lifetime: 10,
      endScale: 5,
      endOpacity: 0.2,
    );
    Offset? last;
    final looks = <(double, double)>[];
    await tester.pumpWidget(_host(Particles(
      particles: [particle],
      particleEmitter: const Emitter(
        startPosition: Offset(200, 290),
        recycles: true,
      ),
      onTick: (list, _) {
        final p = list.isEmpty ? null : list.first;
        if (p == null) return;
        final before = last;
        // It jumped back down to the emitter: this is the recycle frame.
        if (before != null && p.position.dy > before.dy + 100) {
          looks.add((p.currentScale, p.currentOpacity));
        }
        last = p.position;
      },
    )));
    await _run(tester, 3);
    expect(looks, isNotEmpty);
    for (final (scale, opacity) in looks) {
      expect(scale, closeTo(1, 0.02));
      expect(opacity, closeTo(1, 0.02));
    }
  });

  testWidgets('burst particles keep the rotation their factory gave them',
      (tester) async {
    final controller = BurstEmitterController();
    final emitter = BurstEmitter(
      controller: controller,
      position: (size) => size.center(Offset.zero),
      particleCount: 12,
      maxPoolSize: 12,
      particleFactory: (index, total) => RectangularParticle(
        width: 6,
        height: 3,
        color: Colors.white,
        velocity: Offset.zero,
        lifetime: 0.4,
      )..rotation = 0.1 + index * 0.1,
    );
    await tester.pumpWidget(_host(Particles(
      particles: const [],
      burstEmitters: [emitter],
    )));
    controller.trigger();
    await _run(tester, 0.05);
    final first = [for (final p in emitter.particles) p.rotation];
    expect(first.where((r) => r == 0), isEmpty);
    expect(first.toSet().length, 12);

    // The pool is full: the second burst reuses the same particles, which
    // start from their own tilt again.
    await _run(tester, 0.6);
    controller.trigger();
    await _run(tester, 0.05);
    expect([for (final p in emitter.particles) p.rotation], first);
  });

  test('a radial burst of one fires in any direction', () {
    const pattern = RadialBurst(minSpeed: 100, maxSpeed: 100);
    final rng = Random(2);
    final angles = [
      for (var i = 0; i < 200; i++)
        pattern.resolveVelocity(0, 1, rng).direction,
    ];
    expect(angles.where((a) => a.abs() > pi / 2).length, greaterThan(40));
    expect(angles.where((a) => a < 0).length, greaterThan(40));
    expect(angles.where((a) => a > 0).length, greaterThan(40));

    // A ring of several is still an even ring.
    final ring = [
      for (var i = 0; i < 8; i++) pattern.resolveVelocity(i, 8, Random(1)),
    ];
    for (var i = 0; i < 8; i++) {
      var turn = (ring[i].direction - i * pi / 4) % (2 * pi);
      if (turn > pi) turn -= 2 * pi;
      expect(turn.abs(), lessThan(0.11));
    }
  });
}
