// Flock: the boids rules, the grid behind the neighbour search, and what a
// frame of it costs.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';
import 'package:particles_flutter/physics.dart' as physics;

const _world = Size(600, 400);

List<Particle> _birds(
  int count, {
  int seed = 1,
  Size within = _world,
  double speed = 100,
  Offset origin = Offset.zero,
}) {
  final rng = Random(seed);
  return [
    for (var i = 0; i < count; i++)
      CircularParticle(
        radius: 2,
        color: Colors.white,
        velocity: Offset.fromDirection(
          rng.nextDouble() * 2 * pi,
          speed * (0.5 + rng.nextDouble()),
        ),
        startPosition: origin +
            Offset(
              rng.nextDouble() * within.width,
              rng.nextDouble() * within.height,
            ),
      ),
  ];
}

/// What the engine does between two calls of `onTick`: move, and wrap.
void _move(List<Particle> birds, double dt, {Size? wrap}) {
  for (final bird in birds) {
    var position = bird.position + bird.currentVelocity * dt;
    if (wrap != null) {
      position = Offset(position.dx % wrap.width, position.dy % wrap.height);
    }
    bird.position = position;
  }
}

void _fly(Flock flock, List<Particle> birds, double seconds, {Size? wrap}) {
  const dt = 1 / 60;
  for (var i = 0; i < (seconds * 60).round(); i++) {
    _move(birds, dt, wrap: wrap);
    flock.update(birds, dt);
  }
}

/// 1 when every bird flies the same way, near 0 when they fly every which
/// way.
double _order(List<Particle> birds) {
  var x = 0.0, y = 0.0;
  for (final bird in birds) {
    final v = bird.currentVelocity;
    final speed = v.distance;
    if (speed == 0) continue;
    x += v.dx / speed;
    y += v.dy / speed;
  }
  return sqrt(x * x + y * y) / birds.length;
}

/// Neighbour counts the slow, obvious way, written out again here.
List<int> _countNeighbours(List<Particle> birds, double radius, {Size? wrap}) {
  final counts = List.filled(birds.length, 0);
  for (var i = 0; i < birds.length; i++) {
    for (var j = 0; j < birds.length; j++) {
      if (i == j) continue;
      var dx = (birds[j].position.dx - birds[i].position.dx).abs();
      var dy = (birds[j].position.dy - birds[i].position.dy).abs();
      if (wrap != null) {
        dx = min(dx, wrap.width - dx);
        dy = min(dy, wrap.height - dy);
      }
      if (dx * dx + dy * dy < radius * radius) counts[i]++;
    }
  }
  return counts;
}

void main() {
  group('the rules', () {
    test('birds keep between the slowest and the fastest speed', () {
      final birds = _birds(150);
      // Some far too fast, some standing still.
      birds[0].currentVelocity = const Offset(4000, -900);
      birds[1].currentVelocity = Offset.zero;
      birds[2].currentVelocity = const Offset(0.01, 0);
      final flock = Flock(minSpeed: 60, maxSpeed: 140, worldSize: _world);
      for (var frame = 0; frame < 240; frame++) {
        _move(birds, 1 / 60, wrap: _world);
        flock.update(birds, 1 / 60);
        for (final bird in birds) {
          expect(bird.currentVelocity.distance,
              inInclusiveRange(60 - 1e-6, 140 + 1e-6));
        }
      }
    });

    test('a random crowd lines up: the order parameter rises', () {
      final birds = _birds(220, seed: 3);
      final flock = Flock(worldSize: _world);
      final before = _order(birds);
      expect(before, lessThan(0.2), reason: 'starts out flying every way');
      _fly(flock, birds, 2, wrap: _world);
      final early = _order(birds);
      _fly(flock, birds, 10, wrap: _world);
      final later = _order(birds);
      expect(early, greaterThan(before + 0.15));
      expect(later, greaterThan(0.8));
    });

    test('without alignment they never line up', () {
      final birds = _birds(220, seed: 3);
      final flock = Flock(alignment: 0, worldSize: _world);
      _fly(flock, birds, 12, wrap: _world);
      expect(_order(birds), lessThan(0.5));
    });

    test('separation keeps birds apart; without it they pile up', () {
      double closestPair(Flock flock) {
        final birds = _birds(60, seed: 5, within: const Size(60, 60));
        _fly(flock, birds, 6);
        // The typical distance to the nearest neighbour.
        final nearest = <double>[];
        for (final a in birds) {
          var best = double.infinity;
          for (final b in birds) {
            if (identical(a, b)) continue;
            best = min(best, (a.position - b.position).distance);
          }
          nearest.add(best);
        }
        nearest.sort();
        return nearest[nearest.length ~/ 2];
      }

      final spaced = closestPair(Flock(separation: 2));
      final piled = closestPair(Flock(separation: 0));
      expect(spaced, greaterThan(8));
      expect(spaced, greaterThan(piled * 2));
    });

    test('cohesion holds a group together', () {
      // A compact group, all flying the same way, each bird a little
      // restless.
      double spread(Flock flock) {
        final rng = Random(8);
        final birds = [
          for (var i = 0; i < 40; i++)
            CircularParticle(
              radius: 2,
              color: Colors.white,
              velocity: const Offset(100, 0),
              startPosition:
                  Offset(rng.nextDouble() * 100, rng.nextDouble() * 100),
            ),
        ];
        _fly(flock, birds, 10);
        var centre = Offset.zero;
        for (final bird in birds) {
          centre += bird.position / birds.length.toDouble();
        }
        var total = 0.0;
        for (final bird in birds) {
          total += (bird.position - centre).distance;
        }
        return total / birds.length;
      }

      final together = spread(Flock(wander: 80, random: Random(3)));
      final apart = spread(Flock(cohesion: 0, wander: 80, random: Random(3)));
      expect(together, lessThan(90), reason: 'still one group');
      expect(apart, greaterThan(together * 3), reason: 'drifted apart');
    });

    test('the flock flees from the point it is told to avoid', () {
      const world = Size(300, 300);
      const danger = Offset(150, 150);
      // How many birds are near the point, on average, over four seconds.
      double visitors(Flock flock) {
        final birds = _birds(80, seed: 2, within: world);
        _fly(flock, birds, 1, wrap: world);
        var total = 0;
        for (var frame = 0; frame < 240; frame++) {
          _move(birds, 1 / 60, wrap: world);
          flock.update(birds, 1 / 60);
          total +=
              birds.where((b) => (b.position - danger).distance < 50).length;
        }
        return total / 240;
      }

      final calm = visitors(Flock(worldSize: world));
      final scared =
          visitors(Flock(worldSize: world, avoid: danger, avoidRadius: 100));
      expect(calm, greaterThan(3), reason: 'they fly through it');
      expect(scared, lessThan(calm / 10), reason: 'they fly around it');
    });

    test('wander keeps a lone bird from flying in a straight line', () {
      final straight = _birds(1, seed: 4);
      final meandering = _birds(1, seed: 4);
      final start = straight.single.currentVelocity.direction;
      _fly(Flock(), straight, 5);
      _fly(Flock(wander: 120, random: Random(1)), meandering, 5);
      expect(straight.single.currentVelocity.direction, closeTo(start, 1e-9));
      expect(
        (meandering.single.currentVelocity.direction - start).abs(),
        greaterThan(0.05),
      );
    });

    test('a seeded flock is reproducible', () {
      List<Offset> run() {
        final birds = _birds(50, seed: 6);
        _fly(Flock(wander: 60, random: Random(9), worldSize: _world), birds, 3,
            wrap: _world);
        return [for (final bird in birds) bird.position];
      }

      expect(run(), equals(run()));
    });

    test('it only steers: positions are left to the engine', () {
      final birds = _birds(30);
      final before = [for (final bird in birds) bird.position];
      Flock().update(birds, 1 / 60);
      expect([for (final bird in birds) bird.position], equals(before));
    });

    test('nothing to do is fine: no birds, one bird, no time', () {
      final flock = Flock();
      flock.update([], 1 / 60);
      final one = _birds(1);
      flock.update(one, 1 / 60);
      expect(one.single.currentVelocity.distance, inInclusiveRange(70, 150));
      final still = _birds(5);
      final velocities = [for (final bird in still) bird.currentVelocity];
      flock.update(still, 0);
      expect([for (final bird in still) bird.currentVelocity], velocities);
      expect(flock.neighborCount(99), 0);
    });

    test('neighborCount is safe on a frame in which no time has passed', () {
      // The engine's first frame, and the first after every pause, has a
      // time step of zero.
      final flock = Flock();
      final birds = _birds(30, within: const Size(100, 100));
      flock.update(birds, 0);
      expect([for (var i = 0; i < 30; i++) flock.neighborCount(i)],
          everyElement(0));
      flock.update(birds, 1 / 60);
      final seen = [for (var i = 0; i < 30; i++) flock.neighborCount(i)];
      expect(seen, _countNeighbours(birds, flock.perceptionRadius));
      // More birds, and again no time: what was seen last still stands,
      // and the newcomers have seen nobody yet.
      birds.addAll(_birds(200, seed: 9, within: const Size(100, 100)));
      flock.update(birds, 0);
      expect([for (var i = 0; i < 30; i++) flock.neighborCount(i)], seen);
      expect(flock.neighborCount(229), 0);
      expect(flock.neighborCount(-1), 0);
    });

    test('a particle that is nowhere does not poison the others', () {
      final birds = _birds(40, within: const Size(100, 100));
      birds[7].position = const Offset(double.nan, 10);
      birds[9].position = const Offset(20, double.infinity);
      final flock = Flock();
      for (var i = 0; i < 30; i++) {
        flock.update(birds, 1 / 60);
        _move(birds, 1 / 60);
      }
      for (var i = 0; i < birds.length; i++) {
        final v = birds[i].currentVelocity;
        expect(v.dx.isFinite && v.dy.isFinite, isTrue);
        if (i != 7 && i != 9) {
          expect(birds[i].position.dx.isFinite, isTrue);
          expect(birds[i].position.dy.isFinite, isTrue);
        }
      }
      expect(flock.neighborCount(7), 0);
    });

    test('it is exported with the physics', () {
      expect(physics.Flock(), isA<Flock>());
    });

    test('bad settings are rejected', () {
      expect(() => Flock(perceptionRadius: -1), throwsAssertionError);
      expect(() => Flock(minSpeed: 200, maxSpeed: 100), throwsAssertionError);
      expect(() => Flock(maxForce: -1), throwsAssertionError);
    });
  });

  group('the grid', () {
    // Layouts that stress it: spread out, bunched into one cell, a world
    // of exactly three cells, a stray bird far away, birds on the edges.
    final layouts = <String, (List<Particle>, Flock, Size?)>{
      'spread over a wrapping world': (
        _birds(400, seed: 11),
        Flock(worldSize: _world),
        _world,
      ),
      'spread, no wrapping': (_birds(400, seed: 12), Flock(), null),
      'bunched together': (
        _birds(300, seed: 13, within: const Size(90, 70)),
        Flock(worldSize: _world),
        _world,
      ),
      'a world three cells across': (
        _birds(200, seed: 14, within: const Size(180, 180)),
        Flock(perceptionRadius: 60, worldSize: const Size(180, 180)),
        const Size(180, 180),
      ),
      'a world too small for a grid': (
        _birds(120, seed: 15, within: const Size(100, 100)),
        Flock(perceptionRadius: 60, worldSize: const Size(100, 100)),
        const Size(100, 100),
      ),
      'far from the origin, with a stray': (
        _birds(250, seed: 16, origin: const Offset(-5000, 9000))
          ..last.position = const Offset(4e6, -3e6),
        Flock(),
        null,
      ),
      'a long thin world': (
        _birds(300, seed: 17, within: const Size(2000, 190)),
        Flock(perceptionRadius: 47, worldSize: const Size(2000, 190)),
        const Size(2000, 190),
      ),
    };

    for (final MapEntry(key: name, value: (birds, flock, wrap))
        in layouts.entries) {
      test('finds exactly the neighbours a brute-force search finds: $name',
          () {
        // Birds sitting exactly on the edges and corners of the world.
        if (wrap != null) {
          birds[0].position = Offset.zero;
          birds[1].position = Offset(wrap.width - 1e-9, wrap.height - 1e-9);
          birds[2].position = Offset(wrap.width / 2, 0);
        }
        for (var frame = 0; frame < 40; frame++) {
          flock.update(birds, 1 / 60);
          final expected =
              _countNeighbours(birds, flock.perceptionRadius, wrap: wrap);
          expect(
            [for (var i = 0; i < birds.length; i++) flock.neighborCount(i)],
            expected,
            reason: 'frame $frame',
          );
          _move(birds, 1 / 60, wrap: wrap);
        }
        expect(
          [for (var i = 0; i < birds.length; i++) flock.neighborCount(i)]
              .reduce(max),
          greaterThan(0),
          reason: 'the layout has neighbours to find',
        );
      });
    }

    test('steers exactly as comparing every pair would', () {
      for (final wrap in [_world, null]) {
        final viaGrid = _birds(350, seed: 21);
        final viaPairs = _birds(350, seed: 21);
        final grid = Flock(worldSize: wrap, random: Random(4), wander: 30);
        final pairs = Flock(worldSize: wrap, random: Random(4), wander: 30)
          ..debugCompareAllPairs = true;
        for (var frame = 0; frame < 30; frame++) {
          grid.update(viaGrid, 1 / 60);
          pairs.update(viaPairs, 1 / 60);
          for (var i = 0; i < viaGrid.length; i++) {
            final a = viaGrid[i].currentVelocity;
            final b = viaPairs[i].currentVelocity;
            // The two visit the neighbours in a different order, so the
            // sums differ in their last bits and no more.
            expect(a.dx, closeTo(b.dx, 1e-6), reason: 'bird $i, frame $frame');
            expect(a.dy, closeTo(b.dy, 1e-6), reason: 'bird $i, frame $frame');
          }
          _move(viaGrid, 1 / 60, wrap: wrap);
          _move(viaPairs, 1 / 60, wrap: wrap);
        }
      }
    });

    test('the flock can grow and shrink between frames', () {
      final birds = _birds(20);
      final flock = Flock(worldSize: _world);
      flock.update(birds, 1 / 60);
      birds.addAll(_birds(500, seed: 30));
      flock.update(birds, 1 / 60);
      expect(
        [for (var i = 0; i < birds.length; i++) flock.neighborCount(i)],
        _countNeighbours(birds, flock.perceptionRadius, wrap: _world),
      );
      birds.removeRange(5, 500);
      flock.update(birds, 1 / 60);
      expect(
        [for (var i = 0; i < birds.length; i++) flock.neighborCount(i)],
        _countNeighbours(birds, flock.perceptionRadius, wrap: _world),
      );
      expect(flock.neighborCount(birds.length), 0);
    });
  });

  group('in the engine', () {
    testWidgets('neighborCount can be read from the very first tick',
        (tester) async {
      final flock = Flock();
      final birds = _birds(40, seed: 41, within: const Size(200, 150));
      var most = 0;
      await tester.pumpWidget(MaterialApp(
        home: Particles(
          boundType: BoundType.wrapAround,
          particles: birds,
          onTick: (particles, dt) {
            flock.update(particles, dt);
            for (var i = 0; i < particles.length; i++) {
              most = max(most, flock.neighborCount(i));
            }
          },
        ),
      ));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(microseconds: 16667));
      }
      expect(tester.takeException(), isNull);
      expect(most, greaterThan(0));
    });

    testWidgets('Particles(onTick: flock.update) flies a flock',
        (tester) async {
      final flock = Flock(worldSize: const Size(400, 300));
      final birds = _birds(120, seed: 40, within: const Size(400, 300));
      await tester.pumpWidget(MaterialApp(
        home: Center(
          child: SizedBox(
            width: 400,
            height: 300,
            child: Particles(
              boundType: BoundType.wrapAround,
              onTick: flock.update,
              particles: birds,
            ),
          ),
        ),
      ));
      final before = _order(birds);
      for (var i = 0; i < 480; i++) {
        await tester.pump(const Duration(microseconds: 16667));
      }
      expect(_order(birds), greaterThan(before + 0.3));
      for (final bird in birds) {
        expect(bird.currentVelocity.distance, inInclusiveRange(69.9, 150.1));
        expect(bird.position.dx, inInclusiveRange(0, 400));
        expect(bird.position.dy, inInclusiveRange(0, 300));
      }
    });
  });

  test('2,000 birds: cost of a frame', () {
    const size = Size(1280, 800);
    final birds = _birds(2000, seed: 50, within: size);
    final flock = Flock(worldSize: size, wander: 40, random: Random(2));
    // Let it settle into flocks (the crowded, expensive state) and let the
    // VM warm up.
    _fly(flock, birds, 5, wrap: size);
    const frames = 300;
    final watch = Stopwatch();
    for (var i = 0; i < frames; i++) {
      // Moving is the engine's work and is not counted, but the birds have
      // to keep flying for the measurement to mean something.
      _move(birds, 1 / 60, wrap: size);
      watch.start();
      flock.update(birds, 1 / 60);
      watch.stop();
    }
    var neighbours = 0;
    for (var i = 0; i < birds.length; i++) {
      neighbours += flock.neighborCount(i);
    }
    final perFrame = watch.elapsedMicroseconds / frames;
    final perBird = perFrame / birds.length;
    // ignore: avoid_print
    print('Flock.update, 2,000 birds in 1280x800: '
        '${(perFrame / 1000).toStringAsFixed(3)} ms per frame, '
        '${perBird.toStringAsFixed(3)} µs per bird per frame '
        '(${(neighbours / birds.length).toStringAsFixed(1)} neighbours each)');
    // A frame at 120 Hz is 8.3 ms; this has to stay far inside it, even on
    // a slow CI machine in debug mode.
    expect(perFrame, lessThan(4000));
  });
}
