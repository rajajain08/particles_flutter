// Particles.restitution: bounces that lose energy, so that a scene with
// gravity can come to rest.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

const _width = 400.0, _height = 300.0;

/// Radius of [_ball]. A ball bounces where its side meets an edge, so its
/// middle travels between [_left]/[_top] and [_right]/[_floor].
const _radius = 4.0;
const _left = _radius, _top = _radius;
const _right = _width - _radius, _floor = _height - _radius;

/// A 400 x 300 box with bouncing edges.
Widget _box(
  List<Particle> particles, {
  double? restitution,
  ParticlePhysics? physics = const ParticlePhysics(gravityScale: 800),
  Key? key,
}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: restitution == null
            ? Particles(
                key: key,
                width: _width,
                height: _height,
                particles: particles,
                boundType: BoundType.bounce,
                particlePhysics: physics,
              )
            : Particles(
                key: key,
                width: _width,
                height: _height,
                particles: particles,
                boundType: BoundType.bounce,
                restitution: restitution,
                particlePhysics: physics,
              ),
      ),
    );

CircularParticle _ball({
  Offset at = const Offset(50, 50),
  Offset velocity = Offset.zero,
}) =>
    CircularParticle(
      radius: _radius,
      color: Colors.white,
      velocity: velocity,
      startPosition: at,
    );

Future<void> _run(WidgetTester tester, double seconds, {int fps = 60}) async {
  final step = Duration(microseconds: (1e6 / fps).round());
  final frames = (seconds * fps).round();
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

/// Runs until [ball], once it has got going, lies still again; returns
/// after how many seconds, or null if it has not within [limit] seconds.
Future<double?> _untilRest(
  WidgetTester tester,
  Particle ball, {
  int fps = 60,
  double limit = 20,
}) async {
  final step = Duration(microseconds: (1e6 / fps).round());
  var moving = ball.currentVelocity != Offset.zero;
  for (var frame = 1; frame <= limit * fps; frame++) {
    await tester.pump(step);
    if (ball.currentVelocity != Offset.zero) {
      moving = true;
    } else if (moving) {
      return frame / fps;
    }
  }
  return null;
}

void main() {
  test('restitution defaults to a perfect bounce and stays within 0..1', () {
    expect(const Particles(particles: []).restitution, 1);
    expect(const Particles(particles: [], restitution: 0).restitution, 0);
    expect(() => Particles(particles: const [], restitution: 1.2),
        throwsAssertionError);
    expect(() => Particles(particles: const [], restitution: -0.1),
        throwsAssertionError);
  });

  group('the default', () {
    testWidgets('a bouncing particle keeps every bit of its speed',
        (tester) async {
      final ball = _ball(velocity: const Offset(170, -230));
      await tester.pumpWidget(_box([ball], physics: null));
      var turns = 0;
      var last = ball.currentVelocity;
      for (var i = 0; i < 600; i++) {
        await tester.pump(const Duration(microseconds: 16667));
        if (ball.currentVelocity != last) turns++;
        last = ball.currentVelocity;
        expect(ball.currentVelocity.dx.abs(), 170);
        expect(ball.currentVelocity.dy.abs(), 230);
      }
      expect(turns, greaterThan(10));
    });

    testWidgets('under gravity it never settles', (tester) async {
      final ball = _ball();
      await tester.pumpWidget(_box([ball]));
      expect(await _untilRest(tester, ball, limit: 15), isNull);
      // Still getting most of the way back up.
      var highest = _height;
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(microseconds: 16667));
        highest = min(highest, ball.position.dy);
      }
      expect(highest, lessThan(120));
    });

    testWidgets('restitution: 1 is the same as leaving it out', (tester) async {
      Future<List<Offset>> path(double? restitution) async {
        final ball = _ball(velocity: const Offset(140, 0));
        await tester.pumpWidget(
            _box([ball], restitution: restitution, key: UniqueKey()));
        final seen = <Offset>[];
        for (var i = 0; i < 300; i++) {
          await tester.pump(const Duration(microseconds: 16667));
          seen.add(ball.position);
        }
        return seen;
      }

      expect(await path(1), await path(null));
    });
  });

  group('a bounce that loses speed', () {
    testWidgets('returns restitution times the speed it met the edge with',
        (tester) async {
      // No forces: straight at the right-hand edge.
      final ball =
          _ball(at: const Offset(380, 150), velocity: const Offset(100, 0));
      await tester.pumpWidget(_box([ball], restitution: 0.6, physics: null));
      await _run(tester, 0.5);
      expect(ball.currentVelocity.dx, closeTo(-60, 1e-9));
      expect(ball.currentVelocity.dy, 0);
      // Across to the other side: 60% again.
      await _run(tester, 8);
      expect(ball.currentVelocity.dx, closeTo(36, 1e-9));
    });

    testWidgets('rubs speed along the edge off in proportion to the impact',
        (tester) async {
      final ball =
          _ball(at: const Offset(380, 150), velocity: const Offset(100, 30));
      await tester.pumpWidget(_box([ball], restitution: 0.6, physics: null));
      await _run(tester, 0.5);
      expect(ball.currentVelocity.dx, closeTo(-60, 1e-9));
      // The edge takes an impulse of 100 + 60; a restitution of 0.6 makes
      // for a friction of (1 - 0.6) / 4 = 0.1: 16 px/s come off.
      expect(ball.currentVelocity.dy, closeTo(14, 1e-9));
    });

    testWidgets('friction stops sideways motion, it never reverses it',
        (tester) async {
      final ball =
          _ball(at: const Offset(380, 150), velocity: const Offset(300, 5));
      await tester.pumpWidget(_box([ball], restitution: 0.2, physics: null));
      await _run(tester, 0.5);
      expect(ball.currentVelocity, const Offset(-60, 0));
    });

    testWidgets('every edge does it', (tester) async {
      for (final (at, velocity, after) in [
        (const Offset(200, 290), const Offset(0, 100), const Offset(0, -50)),
        (const Offset(200, 10), const Offset(0, -100), const Offset(0, 50)),
        (const Offset(10, 150), const Offset(-100, 0), const Offset(50, 0)),
        (const Offset(390, 150), const Offset(100, 0), const Offset(-50, 0)),
      ]) {
        final ball = _ball(at: at, velocity: velocity);
        await tester.pumpWidget(
            _box([ball], restitution: 0.5, physics: null, key: UniqueKey()));
        await _run(tester, 0.3);
        expect((ball.currentVelocity - after).distance, lessThan(1e-9),
            reason: 'from $at at $velocity');
      }
    });

    testWidgets('a particle that is outside but heading back is let in',
        (tester) async {
      final ball = _ball(velocity: const Offset(40, 0));
      await tester.pumpWidget(_box([ball], restitution: 0.5, physics: null));
      await tester.pump();
      // Something (a push, a resize) put it beyond the left edge.
      ball.position = const Offset(-30, 150);
      await tester.pump(const Duration(microseconds: 16667));
      expect(ball.position.dx, _left);
      expect(ball.currentVelocity, const Offset(40, 0));
    });
  });

  group('coming to rest', () {
    testWidgets('a dropped particle bounces lower each time, then lies still',
        (tester) async {
      final ball = _ball(at: const Offset(200, 50));
      await tester.pumpWidget(_box([ball], restitution: 0.5));
      // The top of each bounce.
      final peaks = <double>[];
      var highest = _height, rising = false;
      double? restedAt;
      for (var frame = 1; frame <= 600; frame++) {
        await tester.pump(const Duration(microseconds: 16667));
        final vy = ball.currentVelocity.dy;
        if (vy < 0) {
          rising = true;
          highest = min(highest, ball.position.dy);
        } else if (rising) {
          rising = false;
          peaks.add(_height - highest);
          highest = _height;
        }
        if (restedAt == null && ball.currentVelocity == Offset.zero) {
          restedAt = frame / 60;
        }
      }
      // It fell 250 px. Half the speed back is a quarter of the height.
      expect(peaks.length, greaterThanOrEqualTo(4));
      expect(peaks[0], closeTo(250 / 4, 6));
      expect(peaks[1], closeTo(250 / 16, 4));
      for (var i = 1; i < peaks.length; i++) {
        expect(peaks[i], lessThan(peaks[i - 1]));
      }
      expect(restedAt, isNotNull);
      expect(restedAt, lessThan(3.5));
      expect(ball.position, const Offset(200, _floor));
      expect(ball.currentVelocity, Offset.zero);
    });

    testWidgets('once at rest it does not jitter, whatever the frame times',
        (tester) async {
      final ball =
          _ball(at: const Offset(200, 50), velocity: const Offset(90, 0));
      await tester.pumpWidget(_box([ball], restitution: 0.4));
      expect(await _untilRest(tester, ball), isNotNull);
      final resting = ball.position;
      expect(resting.dy, _floor);
      final rng = Random(3);
      for (var i = 0; i < 400; i++) {
        // From a 240 Hz frame to a badly dropped one.
        await tester.pump(Duration(microseconds: 4000 + rng.nextInt(120000)));
        expect(ball.position, resting);
        expect(ball.currentVelocity, Offset.zero);
      }
    });

    testWidgets('a perfect bounce next to it goes on for ever', (tester) async {
      final lossy = _ball(at: const Offset(200, 50));
      final lively = _ball(at: const Offset(200, 50));
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          children: [
            Particles(
              width: 300,
              height: _height,
              particles: [lossy],
              boundType: BoundType.bounce,
              restitution: 0.5,
              particlePhysics: const ParticlePhysics(gravityScale: 800),
            ),
            Particles(
              width: 300,
              height: _height,
              particles: [lively],
              boundType: BoundType.bounce,
              particlePhysics: const ParticlePhysics(gravityScale: 800),
            ),
          ],
        ),
      ));
      await _run(tester, 8);
      expect(lossy.currentVelocity, Offset.zero);
      expect(lively.currentVelocity.dy.abs(), greaterThan(50));
    });

    testWidgets('a particle sliding along the floor is slowed to a stop',
        (tester) async {
      // On the floor already, moving right at 200 px/s.
      final ball =
          _ball(at: const Offset(20, _floor), velocity: const Offset(200, 0));
      await tester.pumpWidget(_box([ball], restitution: 0.5));
      // Friction is (1 - 0.5) / 4 of the 800 px/s² pressing it down: it
      // loses 100 px/s every second.
      await _run(tester, 1);
      expect(ball.position.dy, _floor);
      expect(ball.currentVelocity.dy, 0);
      expect(ball.currentVelocity.dx, closeTo(100, 2));
      await _run(tester, 1.2);
      expect(ball.currentVelocity, Offset.zero);
      // v² / 2a = 200 px.
      expect(ball.position.dx, closeTo(220, 3));
    });

    testWidgets('a breeze cannot move what friction holds, a gale can',
        (tester) async {
      Future<double> pushedBy(double wind) async {
        final ball = _ball(at: const Offset(200, _floor));
        await tester.pumpWidget(_box(
          [ball],
          restitution: 0.5,
          physics: ParticlePhysics(gravityScale: 800, wind: Offset(wind, 0)),
          key: UniqueKey(),
        ));
        await _run(tester, 1);
        return ball.position.dx - 200;
      }

      // The floor holds with up to 100 px/s².
      expect(await pushedBy(60), 0);
      expect(await pushedBy(-60), 0);
      expect(await pushedBy(300), greaterThan(60));
    });

    testWidgets('balls of any size come to rest, not only round numbers',
        (tester) async {
      // Sizes whose floor (height - radius) is not what a rounded sum of
      // the same numbers gives: a ball that is parked a hair above the
      // floor would never be seen as lying on it.
      for (final radius in [2.4, 3.4, 5.9, 1.1, 7.3, 9.7]) {
        final ball = CircularParticle(
          radius: radius,
          color: Colors.white,
          velocity: const Offset(30, 0),
          rotationSpeed: 3,
          startPosition: const Offset(50, 50),
        );
        await tester
            .pumpWidget(_box([ball], restitution: 0.5, key: UniqueKey()));
        expect(await _untilRest(tester, ball, limit: 30), isNotNull,
            reason: 'radius $radius');
        expect(ball.position.dy, _height - radius);
        final lying = ball.rotation;
        await _run(tester, 1);
        expect(ball.currentVelocity, Offset.zero);
        expect(ball.rotation, lying, reason: 'what lies still stops turning');
      }
    });

    testWidgets('a particle whose side grows into a wall is not turned round',
        (tester) async {
      // Moving away from the left wall, slowly, while it grows fast: its
      // side passes the wall although it is leaving it.
      final dart = TriangularParticle(
        width: 40,
        height: 40,
        color: Colors.white,
        velocity: const Offset(10, 0),
        alignToVelocity: true,
        startPosition: const Offset(22, 150),
        lifetime: 100,
        endScale: 100,
      );
      await tester.pumpWidget(_box([dart], physics: null));
      await tester.pump();
      dart.age = 0;
      var turns = 0;
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(microseconds: 16667));
        if (dart.currentVelocity.dx < 0) turns++;
      }
      expect(turns, 0);
      expect(dart.currentVelocity, const Offset(10, 0));
    });

    testWidgets('restitution 0 lands without a bounce', (tester) async {
      final ball =
          _ball(at: const Offset(200, 50), velocity: const Offset(60, 0));
      await tester.pumpWidget(_box([ball], restitution: 0));
      var landed = false;
      for (var i = 0; i < 300; i++) {
        await tester.pump(const Duration(microseconds: 16667));
        if (ball.position.dy == _floor) landed = true;
        if (landed) {
          expect(ball.position.dy, _floor, reason: 'never leaves the floor');
          expect(ball.currentVelocity.dy, 0);
        }
      }
      expect(landed, isTrue);
      expect(ball.currentVelocity, Offset.zero);
    });

    testWidgets('it settles the same at 30, 60 and 120 frames per second',
        (tester) async {
      Future<(double, Offset)> settle(int fps) async {
        final ball =
            _ball(at: const Offset(50, 50), velocity: const Offset(160, 0));
        await tester
            .pumpWidget(_box([ball], restitution: 0.5, key: UniqueKey()));
        final after = await _untilRest(tester, ball, fps: fps);
        expect(after, isNotNull, reason: '$fps fps');
        return (after!, ball.position);
      }

      final (time60, at60) = await settle(60);
      final (time120, at120) = await settle(120);
      final (time30, at30) = await settle(30);
      expect(at60.dy, _floor);
      expect(at120.dy, _floor);
      expect(at30.dy, _floor);
      // It travelled some 160 px sideways on the way.
      expect(at60.dx, inInclusiveRange(180, 240));
      expect(at120.dx, closeTo(at60.dx, 4));
      expect(at30.dx, closeTo(at60.dx, 6));
      expect(time120, closeTo(time60, 0.15));
      expect(time30, closeTo(time60, 0.25));
    });

    testWidgets('gravity that points up settles on the ceiling, wind on a wall',
        (tester) async {
      final riser =
          _ball(at: const Offset(200, 250), velocity: const Offset(50, 0));
      await tester.pumpWidget(_box(
        [riser],
        restitution: 0.4,
        physics: const ParticlePhysics(gravityScale: -700),
      ));
      expect(await _untilRest(tester, riser), isNotNull);
      expect(riser.position.dy, _top);

      final blown = _ball(at: const Offset(100, 150));
      await tester.pumpWidget(_box(
        [blown],
        restitution: 0.4,
        physics: const ParticlePhysics(gravityScale: 0, wind: Offset(600, 0)),
        key: UniqueKey(),
      ));
      expect(await _untilRest(tester, blown), isNotNull);
      expect(blown.position, const Offset(_right, 150));
      await _run(tester, 1);
      expect(blown.position, const Offset(_right, 150));
    });

    testWidgets('a whole scene of confetti ends up lying on the floor',
        (tester) async {
      final rng = Random(8);
      final pieces = [
        for (var i = 0; i < 120; i++)
          RectangularParticle(
            width: 6,
            height: 10,
            color: Colors.pink,
            rotationSpeed: rng.nextDouble() * 6 - 3,
            velocity:
                Offset(rng.nextDouble() * 300 - 150, -rng.nextDouble() * 300),
            startPosition:
                Offset(rng.nextDouble() * _width, rng.nextDouble() * 150),
          ),
      ];
      await tester.pumpWidget(_box(
        pieces,
        restitution: 0.2,
        physics: const ParticlePhysics(gravityScale: 600, drag: 1.2),
      ));
      await _run(tester, 12);
      for (final piece in pieces) {
        // A 6 x 10 piece: its middle is 5 above the floor it lies on.
        expect(piece.position.dy, _height - 5);
        expect(piece.currentVelocity, Offset.zero);
        expect(piece.position.dx, inInclusiveRange(3, _width - 3));
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('rotation', () {
    testWidgets('a particle stops turning when it lies still', (tester) async {
      final piece = RectangularParticle(
        width: 6,
        height: 10,
        color: Colors.pink,
        rotationSpeed: 4,
        velocity: const Offset(40, 0),
        startPosition: const Offset(100, 200),
      );
      await tester.pumpWidget(_box([piece], restitution: 0.3));
      await _run(tester, 0.2);
      final inFlight = piece.rotation;
      expect(inFlight, greaterThan(0.5), reason: 'it tumbles as it falls');
      expect(await _untilRest(tester, piece), isNotNull);
      final lying = piece.rotation;
      await _run(tester, 2);
      expect(piece.rotation, lying);
    });

    testWidgets('with the default restitution nothing ever stops turning',
        (tester) async {
      final piece = RectangularParticle(
        width: 6,
        height: 10,
        color: Colors.pink,
        rotationSpeed: 4,
        velocity: Offset.zero,
        startPosition: const Offset(100, _height),
      );
      await tester.pumpWidget(_box([piece]));
      await tester.pump();
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(microseconds: 16667));
      }
      expect(piece.rotation, closeTo(4 * 120 * 0.016667, 1e-6));
    });
  });

  group('live', () {
    testWidgets('restitution is read every frame', (tester) async {
      final ball = _ball(at: const Offset(200, 50));
      await tester.pumpWidget(_box([ball]));
      await _run(tester, 3);
      expect(ball.currentVelocity, isNot(Offset.zero));
      await tester.pumpWidget(_box([ball], restitution: 0.3));
      expect(await _untilRest(tester, ball, limit: 6), isNotNull);
      // And back: gravity alone does not lift it off the floor again.
      await tester.pumpWidget(_box([ball], restitution: 1));
      await _run(tester, 1);
      expect(ball.position.dy, _floor);
    });

    testWidgets('burst particles pass the edges as before', (tester) async {
      final burst = BurstEmitter(
        particleCount: 12,
        position: (size) => Offset(size.width / 2, size.height - 20),
        pattern: const DirectionalBurst(
            angle: pi / 2, spreadVariance: 0, minSpeed: 300, maxSpeed: 300),
        particleFactory: (_, __) => CircularParticle(
          radius: 2,
          color: Colors.white,
          velocity: Offset.zero,
          lifetime: 2,
        ),
      );
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Particles(
          width: _width,
          height: _height,
          particles: const [],
          burstEmitters: [burst],
          boundType: BoundType.bounce,
          restitution: 0.5,
        ),
      ));
      await _run(tester, 1);
      final flying = burst.particles.where((p) => !p.isExpired).toList();
      expect(flying, hasLength(12));
      expect(flying.every((p) => p.position.dy > _height + 100), isTrue);
    });
  });
}
