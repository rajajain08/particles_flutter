import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

List<Particle> _drops(int count, {Offset velocity = Offset.zero}) =>
    List.generate(
      count,
      (_) => CircularParticle(
        radius: 2,
        color: Colors.white,
        velocity: velocity,
      ),
    );

Widget _engine(
  List<Particle> particles,
  Emitter emitter, {
  bool paused = false,
  BoundType boundType = BoundType.none,
}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Particles(
        particles: particles,
        particleEmitter: emitter,
        boundType: boundType,
        paused: paused,
        width: 400,
        height: 300,
      ),
    );

/// Particles the engine is drawing: every circle on the canvas.
int _released(List<Particle> particles) =>
    particles.where((p) => p.position != Offset.zero).length;

void main() {
  testWidgets('releases clusters over time, on the engine clock',
      (tester) async {
    final particles = _drops(10);
    await tester.pumpWidget(_engine(
      particles,
      const Emitter(
        startPosition: Offset(200, 150),
        clusterSize: 2,
        delay: Duration(milliseconds: 100),
      ),
    ));
    // The first cluster is out immediately.
    expect(_released(particles), 2);
    await tester.pump();
    for (var i = 0; i < 2; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(_released(particles), 4);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(_released(particles), 10);
  });

  testWidgets('a zero delay releases everything at once', (tester) async {
    final particles = _drops(25);
    await tester.pumpWidget(_engine(
      particles,
      const Emitter(startPosition: Offset(200, 150), clusterSize: 3),
    ));
    expect(_released(particles), 25);
  });

  testWidgets('emission pauses with the engine', (tester) async {
    final particles = _drops(10);
    const emitter = Emitter(
      startPosition: Offset(200, 150),
      delay: Duration(milliseconds: 50),
    );
    await tester.pumpWidget(_engine(particles, emitter, paused: true));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(_released(particles), 1, reason: 'only the initial cluster');
    await tester.pumpWidget(_engine(particles, emitter));
    await tester.pump();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(_released(particles), 10);
  });

  testWidgets('scatters spawn points within startPositionRadius',
      (tester) async {
    final particles = _drops(60);
    await tester.pumpWidget(_engine(
      particles,
      const Emitter(
        startPosition: Offset(200, 150),
        startPositionRadius: 20,
        clusterSize: 60,
      ),
    ));
    for (final p in particles) {
      expect(p.position.dx, inInclusiveRange(180, 220));
      expect(p.position.dy, inInclusiveRange(130, 170));
    }
    expect(particles.map((p) => p.position).toSet().length, greaterThan(50));
  });

  testWidgets('Emitter.area spawns inside a rectangle of the canvas',
      (tester) async {
    final particles = _drops(80);
    await tester.pumpWidget(_engine(
      particles,
      Emitter.area(
        area: (size) => Rect.fromLTWH(0, size.height - 10, size.width, 10),
        clusterSize: 80,
      ),
    ));
    for (final p in particles) {
      expect(p.position.dx, inInclusiveRange(0, 400));
      expect(p.position.dy, inInclusiveRange(290, 300));
    }
    // Spread across the whole strip, not bunched at a point.
    final xs = particles.map((p) => p.position.dx);
    expect(xs.reduce(max) - xs.reduce(min), greaterThan(250));
  });

  testWidgets('recycles particles that leave the canvas', (tester) async {
    final particles = _drops(1, velocity: const Offset(0, -1000));
    await tester.pumpWidget(_engine(
      particles,
      const Emitter(startPosition: Offset(200, 150), recycles: true),
    ));
    await tester.pump();
    var returned = 0;
    for (var i = 0; i < 20; i++) {
      final before = particles.first.position.dy;
      await tester.pump(const Duration(milliseconds: 50));
      if (particles.first.position.dy > before) returned++;
      expect(particles.first.position.dy, greaterThan(-60));
    }
    expect(returned, greaterThan(2));
    expect(particles.first.currentVelocity, const Offset(0, -1000));
  });

  testWidgets('recycles particles that outlive their lifetime', (tester) async {
    final particle = CircularParticle(
      radius: 2,
      color: Colors.white,
      velocity: const Offset(40, 0),
      lifetime: 0.5,
    );
    await tester.pumpWidget(_engine(
      [particle],
      const Emitter(startPosition: Offset(100, 100), recycles: true),
    ));
    await tester.pump();
    var maxX = 0.0;
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      maxX = max(maxX, particle.position.dx);
    }
    // 0.5 s at 40 px/s: never gets further than ~20 px from the emitter.
    expect(maxX, lessThan(125));
    expect(maxX, greaterThan(110));
  });

  test('emit() can still be driven by hand', () async {
    final particles = _drops(4);
    final render = <Particle>[];
    await const Emitter(startPosition: Offset(7, 9), clusterSize: 2)
        .emit(particles, render);
    expect(render, hasLength(4));
    expect(render.every((p) => p.position == const Offset(7, 9)), isTrue);
  });

  test('recycle() resets position, velocity and age', () {
    final p = CircularParticle(
      radius: 1,
      color: Colors.white,
      velocity: const Offset(1, 2),
    )
      ..position = const Offset(999, 999)
      ..currentVelocity = const Offset(50, 50)
      ..age = 9;
    const Emitter(startPosition: Offset(3, 4)).recycle(p);
    expect(p.position, const Offset(3, 4));
    expect(p.currentVelocity, const Offset(1, 2));
    expect(p.age, 0);
  });
}
