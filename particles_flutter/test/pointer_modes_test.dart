// ParticleInteraction.mode: what the pointer does to the particles. Repel is
// what the package has always done; attract and swirl are forces applied on
// the engine clock.
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/interactions.dart' as interactions;
import 'package:particles_flutter/particles_flutter.dart';

/// The canvas fills the 800 x 600 test surface, so local and global
/// positions are the same.
Widget _host(Widget child) =>
    Directionality(textDirection: TextDirection.ltr, child: child);

CircularParticle _dot({Offset velocity = Offset.zero, Offset? at}) =>
    CircularParticle(
      radius: 2,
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

/// [count] drifting dots in a 400 x 300 patch around (400, 300), the same
/// every time.
List<Particle> _swarm(int count, {int seed = 5}) {
  final rng = Random(seed);
  return List.generate(count, (_) {
    final angle = rng.nextDouble() * 2 * pi;
    final pace = 10 + rng.nextDouble() * 25;
    return _dot(
      velocity: Offset(cos(angle) * pace, sin(angle) * pace),
      at: Offset(200 + rng.nextDouble() * 400, 150 + rng.nextDouble() * 300),
    );
  });
}

const _center = Offset(400, 300);

int _within(List<Particle> particles, Offset point, double distance) =>
    particles.where((p) => (p.position - point).distance < distance).length;

Future<TestGesture> _hover(WidgetTester tester, Offset at) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: at);
  await mouse.moveTo(at);
  return mouse;
}

/// The angle of [p] around [center], in radians; it grows as [p] goes
/// clockwise on screen.
double _angle(Particle p, Offset center) =>
    atan2(p.position.dy - center.dy, p.position.dx - center.dx);

void main() {
  test('the defaults are the interaction the package has always had', () {
    const interaction = ParticleInteraction();
    expect(interaction.mode, PointerMode.repel);
    expect(interaction.strength, 600);
    expect(interaction.connectPointer, isFalse);
    expect(PointerMode.values,
        [PointerMode.repel, PointerMode.attract, PointerMode.swirl]);
    // The mode comes with the interaction from either entry point.
    expect(interactions.PointerMode.swirl, PointerMode.swirl);
    expect(
      const interactions.ParticleInteraction(mode: PointerMode.attract).mode,
      PointerMode.attract,
    );
    const none = ParticleInteraction.none();
    expect(none.mode, PointerMode.repel);
    expect(none.awayRadius, 0);
    expect(none.hoverRadius, 0);
    expect(none.connectPointer, isFalse);
  });

  group('attract', () {
    testWidgets('a held finger gathers the particles within its reach',
        (tester) async {
      final particles = _swarm(60);
      final far = _dot(velocity: const Offset(5, 0), at: const Offset(40, 40));
      await tester.pumpWidget(_host(Particles(
        particles: [...particles, far],
        boundType: BoundType.bounce,
        interaction: const ParticleInteraction(
          mode: PointerMode.attract,
          awayRadius: 150,
        ),
      )));
      await _run(tester, 0.2);
      final before = _within(particles, _center, 60);
      final inReach = _within(particles, _center, 150);
      expect(inReach, greaterThan(before + 8), reason: 'something to gather');

      final finger = await tester.startGesture(_center);
      await _run(tester, 2.5);
      // The middle 40% of the reach is where they mill about.
      expect(
          _within(particles, _center, 70), greaterThanOrEqualTo(inReach - 1));
      expect(_within(particles, _center, 70), greaterThan(before + 8));
      // They keep their own pace in there instead of freezing or racing.
      for (final p in particles) {
        if ((p.position - _center).distance > 55) continue;
        expect(p.currentVelocity.distance, closeTo(p.velocity.distance, 2));
      }
      // Out of reach, nothing happened.
      expect(far.currentVelocity, const Offset(5, 0));
      expect(far.position.dy, 40);
      await finger.up();
    });

    testWidgets('the gathered particles follow a dragged finger',
        (tester) async {
      final particles = _swarm(60);
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        boundType: BoundType.bounce,
        interaction: const ParticleInteraction(
          mode: PointerMode.attract,
          awayRadius: 150,
        ),
      )));
      final finger = await tester.startGesture(_center);
      await _run(tester, 2);
      final gathered = _within(particles, _center, 70);
      expect(gathered, greaterThan(10));
      // 180 px to the right in three seconds.
      for (var i = 1; i <= 180; i++) {
        await finger.moveTo(_center + Offset(i.toDouble(), 0));
        await tester.pump(const Duration(microseconds: 16667));
      }
      await _run(tester, 1);
      const moved = Offset(580, 300);
      expect(_within(particles, moved, 75), greaterThanOrEqualTo(gathered));
      expect(_within(particles, _center, 60), lessThan(4));
      await finger.up();
    });

    testWidgets('a hovering cursor gathers them too, with enableHover',
        (tester) async {
      Future<int> gatheredBy({required bool enableHover}) async {
        final particles = _swarm(60);
        await tester.pumpWidget(_host(Particles(
          key: UniqueKey(),
          particles: particles,
          boundType: BoundType.bounce,
          interaction: ParticleInteraction(
            mode: PointerMode.attract,
            awayRadius: 150,
            enableHover: enableHover,
          ),
        )));
        final mouse = await _hover(tester, _center);
        await _run(tester, 2.5);
        final gathered = _within(particles, _center, 70);
        await mouse.removePointer();
        await tester.pump();
        return gathered;
      }

      final ignored = await gatheredBy(enableHover: false);
      final followed = await gatheredBy(enableHover: true);
      expect(followed, greaterThan(ignored + 8));
    });

    testWidgets('the cursor reaches hoverRadius, a press reaches awayRadius',
        (tester) async {
      // 100 px from the pointer: inside awayRadius, outside hoverRadius.
      final particle = _dot(at: const Offset(500, 300));
      await tester.pumpWidget(_host(Particles(
        particles: [particle],
        interaction: const ParticleInteraction(
          mode: PointerMode.attract,
          awayRadius: 160,
          hoverRadius: 60,
          enableHover: true,
        ),
      )));
      final mouse = await _hover(tester, _center);
      await _run(tester, 1);
      expect(particle.position, const Offset(500, 300));
      expect(particle.currentVelocity, Offset.zero);
      // Holding the button down is a press: the longer reach applies.
      await mouse.down(_center);
      await _run(tester, 0.3);
      expect(particle.currentVelocity.dx, lessThan(-20));
      expect(particle.currentVelocity.dy, closeTo(0, 1e-9));
      expect(particle.position.dx, lessThan(498));
      await mouse.up();
      await mouse.removePointer();
    });

    testWidgets('a mouse without enableHover still works pressed',
        (tester) async {
      final particle = _dot(at: const Offset(500, 300));
      await tester.pumpWidget(_host(Particles(
        particles: [particle],
        interaction: const ParticleInteraction(
          mode: PointerMode.attract,
          awayRadius: 160,
        ),
      )));
      final mouse = await _hover(tester, _center);
      await _run(tester, 1);
      expect(particle.position, const Offset(500, 300));
      await mouse.down(_center);
      await _run(tester, 1);
      expect(particle.position.dx, lessThan(490));
      await mouse.up();
      await mouse.removePointer();
    });

    testWidgets('a particle at rest is drawn in and stops short of the pointer',
        (tester) async {
      final particle = _dot(at: const Offset(520, 300));
      await tester.pumpWidget(_host(Particles(
        particles: [particle],
        interaction: const ParticleInteraction(
          mode: PointerMode.attract,
          awayRadius: 200,
        ),
      )));
      final finger = await tester.startGesture(_center);
      await _run(tester, 3);
      // The pull ends at the edge of the middle 40% of the reach (80 px
      // from the finger); the particle coasts a little way in and, having
      // no pace of its own, stops there.
      expect(particle.position.dx, inInclusiveRange(440, 480));
      expect(particle.position.dy, closeTo(300, 1e-6));
      expect(particle.currentVelocity.distance, lessThan(0.5));
      await finger.up();
    });

    testWidgets('the sign of strength makes no difference', (tester) async {
      Future<Offset> pulled(double strength) async {
        final particle = _dot(at: const Offset(520, 300));
        await tester.pumpWidget(_host(Particles(
          key: UniqueKey(),
          particles: [particle],
          interaction: ParticleInteraction(
            mode: PointerMode.attract,
            awayRadius: 200,
            strength: strength,
          ),
        )));
        final finger = await tester.startGesture(_center);
        await _run(tester, 0.5);
        await finger.up();
        return particle.position;
      }

      final towards = await pulled(600);
      expect(towards.dx, lessThan(510));
      expect(await pulled(-600), towards);
    });
  });

  group('swirl', () {
    testWidgets('a held finger sweeps particles into orbit, clockwise',
        (tester) async {
      final particles = [
        for (var i = 0; i < 8; i++)
          _dot(
            at: _center +
                Offset(cos(i * pi / 4), sin(i * pi / 4)) * (30.0 + i * 5),
          ),
      ];
      final far = _dot(at: const Offset(40, 40));
      await tester.pumpWidget(_host(Particles(
        particles: [...particles, far],
        interaction: const ParticleInteraction(
          mode: PointerMode.swirl,
          awayRadius: 150,
        ),
      )));
      await tester.pump();
      final radii = [
        for (final p in particles) (p.position - _center).distance
      ];
      final finger = await tester.startGesture(_center);
      await _run(tester, 1);
      var turned = 0.0;
      for (var frame = 0; frame < 120; frame++) {
        final before = [for (final p in particles) _angle(p, _center)];
        await tester.pump(const Duration(microseconds: 16667));
        for (var i = 0; i < particles.length; i++) {
          var step = _angle(particles[i], _center) - before[i];
          if (step < -pi) step += 2 * pi;
          if (step > pi) step -= 2 * pi;
          expect(step, greaterThan(0), reason: 'clockwise on screen');
          turned += step;
        }
      }
      // Two seconds: every one of them has gone a good way round...
      expect(turned / particles.length, greaterThan(pi / 2));
      for (var i = 0; i < particles.length; i++) {
        final p = particles[i];
        // ...on its own circle, neither falling in nor flung out...
        expect((p.position - _center).distance, closeTo(radii[i], 4));
        // ...along it, at the speed the pointer asks for there.
        final out = (p.position - _center) / (p.position - _center).distance;
        final outward =
            p.currentVelocity.dx * out.dx + p.currentVelocity.dy * out.dy;
        expect(outward.abs(), lessThan(8));
        expect(p.currentVelocity.distance, lessThanOrEqualTo(150 + 1e-6));
        expect(p.currentVelocity.distance, greaterThan(40));
      }
      expect(far.position, const Offset(40, 40));
      await finger.up();
    });

    testWidgets('a negative strength turns the other way', (tester) async {
      Future<double> turned(double strength) async {
        final particle = _dot(at: _center + const Offset(60, 0));
        await tester.pumpWidget(_host(Particles(
          key: UniqueKey(),
          particles: [particle],
          interaction: ParticleInteraction(
            mode: PointerMode.swirl,
            awayRadius: 150,
            strength: strength,
          ),
        )));
        final finger = await tester.startGesture(_center);
        await _run(tester, 0.6);
        await finger.up();
        return _angle(particle, _center);
      }

      final clockwise = await turned(600);
      final counter = await turned(-600);
      expect(clockwise, greaterThan(0.3));
      expect(counter, closeTo(-clockwise, 1e-9));
    });

    testWidgets('strength sets the speed of the orbit', (tester) async {
      Future<double> speedAt(double strength) async {
        final particle = _dot(at: _center + const Offset(70, 0));
        await tester.pumpWidget(_host(Particles(
          key: UniqueKey(),
          particles: [particle],
          interaction: ParticleInteraction(
            mode: PointerMode.swirl,
            awayRadius: 150,
            strength: strength,
          ),
        )));
        final finger = await tester.startGesture(_center);
        await _run(tester, 5);
        await finger.up();
        return particle.currentVelocity.distance;
      }

      // The pointer's grip is 4 per second: 600 px/s² levels off at 150.
      expect(await speedAt(600), closeTo(150, 2));
      expect(await speedAt(300), closeTo(75, 1));
      expect(await speedAt(0), 0);
    });

    testWidgets('letting the mouse button go leaves the cursor hovering',
        (tester) async {
      // Within reach of the cursor, and within reach of a press only.
      final near = _dot(at: _center + const Offset(40, 0));
      final beyond = _dot(at: _center + const Offset(110, 0));
      await tester.pumpWidget(_host(Particles(
        particles: [near, beyond],
        interaction: const ParticleInteraction(
          mode: PointerMode.swirl,
          awayRadius: 200,
          hoverRadius: 70,
          enableHover: true,
        ),
      )));
      final mouse = await _hover(tester, _center);
      await _run(tester, 1);
      expect(near.currentVelocity.distance, greaterThan(20));
      expect(beyond.currentVelocity, Offset.zero);
      await mouse.down(_center);
      await _run(tester, 1);
      expect(beyond.currentVelocity.distance, greaterThan(20));
      await mouse.up();
      await _run(tester, 4);
      // The press is over: the far one has been let go and has come to
      // rest. The cursor is still there: the near one keeps going round.
      expect(beyond.currentVelocity, Offset.zero);
      expect(near.currentVelocity.distance, greaterThan(20));
      expect((near.position - _center).distance, closeTo(40, 4));
      await mouse.removePointer();
      await _run(tester, 4);
      expect(near.currentVelocity, Offset.zero);
    });

    testWidgets('a hovering cursor stirs too, with enableHover',
        (tester) async {
      Future<double> turnedBy({required bool enableHover}) async {
        final particle = _dot(at: _center + const Offset(60, 0));
        await tester.pumpWidget(_host(Particles(
          key: UniqueKey(),
          particles: [particle],
          interaction: ParticleInteraction(
            mode: PointerMode.swirl,
            awayRadius: 150,
            enableHover: enableHover,
          ),
        )));
        final mouse = await _hover(tester, _center);
        await _run(tester, 0.6);
        await mouse.removePointer();
        await tester.pump();
        return _angle(particle, _center);
      }

      expect(await turnedBy(enableHover: false), 0);
      expect(await turnedBy(enableHover: true), greaterThan(0.3));
    });
  });

  group('forces, not jumps', () {
    for (final mode in [PointerMode.attract, PointerMode.swirl]) {
      testWidgets('$mode moves particles only through their velocity',
          (tester) async {
        final particles = _swarm(60);
        await tester.pumpWidget(_host(Particles(
          particles: particles,
          interaction: ParticleInteraction(mode: mode, awayRadius: 150),
        )));
        await tester.pump();
        final finger = await tester.startGesture(_center);
        const dt = 1 / 60;
        var fastest = 0.0, changed = 0;
        for (var frame = 0; frame < 150; frame++) {
          final before = [for (final p in particles) p.position];
          final speeds = [for (final p in particles) p.currentVelocity];
          await tester.pump(const Duration(microseconds: 16667));
          for (var i = 0; i < particles.length; i++) {
            final p = particles[i];
            // Where it went is where its velocity took it...
            final step = p.position - before[i];
            expect((step - p.currentVelocity * dt).distance, lessThan(1e-3));
            // ...and the velocity changed by a force, not by a leap.
            final kick = (p.currentVelocity - speeds[i]).distance;
            expect(kick, lessThanOrEqualTo(600 * dt * 2.5));
            if (kick > 0.01) changed++;
            fastest = max(fastest, step.distance);
          }
        }
        expect(changed, greaterThan(500), reason: 'the pointer did act');
        expect(fastest, lessThan(6), reason: 'px per frame');
        await finger.up();
      });
    }

    for (final mode in [PointerMode.attract, PointerMode.swirl]) {
      testWidgets('$mode gives the same result at 30, 60 and 120 fps',
          (tester) async {
        Future<List<Offset>> after(int fps, {bool act = true}) async {
          final particles = _swarm(60);
          await tester.pumpWidget(_host(Particles(
            key: UniqueKey(),
            particles: particles,
            boundType: BoundType.bounce,
            interaction: ParticleInteraction(mode: mode, awayRadius: 150),
          )));
          await tester.pump();
          final finger = act ? await tester.startGesture(_center) : null;
          await _run(tester, 1.5, fps: fps);
          await finger?.up();
          return [for (final p in particles) p.position];
        }

        final at60 = await after(60);
        final at120 = await after(120);
        final at30 = await after(30);
        final untouched = await after(60, act: false);
        var worst120 = 0.0, worst30 = 0.0, effect = 0.0;
        for (var i = 0; i < at60.length; i++) {
          worst120 = max(worst120, (at60[i] - at120[i]).distance);
          worst30 = max(worst30, (at60[i] - at30[i]).distance);
          effect = max(effect, (at60[i] - untouched[i]).distance);
        }
        // The pointer moved particles by many tens of pixels; the frame
        // rate changes where they end up by a pixel or two.
        expect(effect, greaterThan(60));
        expect(worst120, lessThan(1.5));
        expect(worst30, lessThan(3));
      });
    }

    testWidgets('timeScale slows the pointer down with everything else',
        (tester) async {
      Future<Offset> after(double timeScale, double seconds) async {
        final particle = _dot(at: _center + const Offset(90, 0));
        await tester.pumpWidget(_host(Particles(
          key: UniqueKey(),
          particles: [particle],
          timeScale: timeScale,
          interaction: const ParticleInteraction(
            mode: PointerMode.swirl,
            awayRadius: 200,
          ),
        )));
        await tester.pump();
        final finger = await tester.startGesture(_center);
        await _run(tester, seconds);
        await finger.up();
        return particle.position;
      }

      final full = await after(1, 1);
      final half = await after(0.5, 2);
      expect(
          (full - (_center + const Offset(90, 0))).distance, greaterThan(30));
      // Twice as many, half as long steps: the same path, more finely cut.
      expect((full - half).distance, lessThan(1));
    });

    testWidgets('a paused scene does not move under the pointer',
        (tester) async {
      final particle = _dot(at: _center + const Offset(60, 0));
      Widget scene({required bool paused}) => _host(Particles(
            particles: [particle],
            paused: paused,
            interaction: const ParticleInteraction(
              mode: PointerMode.attract,
              awayRadius: 200,
            ),
          ));
      await tester.pumpWidget(scene(paused: true));
      await tester.pump();
      final finger = await tester.startGesture(_center + const Offset(200, 0));
      await _run(tester, 1);
      expect(particle.position, _center + const Offset(60, 0));
      expect(tester.binding.hasScheduledFrame, isFalse);
      // Resumed with the finger still down, it starts pulling.
      await tester.pumpWidget(scene(paused: false));
      await _run(tester, 1);
      expect(particle.position.dx, greaterThan(_center.dx + 70));
      await finger.up();
    });

    testWidgets('physics gets the last word: maxSpeed caps the pointer',
        (tester) async {
      final particle = _dot(at: _center + const Offset(70, 0));
      await tester.pumpWidget(_host(Particles(
        particles: [particle],
        particlePhysics: const ParticlePhysics(gravityScale: 0, maxSpeed: 40),
        interaction: const ParticleInteraction(
          mode: PointerMode.swirl,
          awayRadius: 150,
        ),
      )));
      final finger = await tester.startGesture(_center);
      var fastest = 0.0;
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(microseconds: 16667));
        fastest = max(fastest, particle.currentVelocity.distance);
      }
      expect(fastest, closeTo(40, 1e-6));
      await finger.up();
    });
  });

  group('letting go', () {
    for (final mode in [PointerMode.attract, PointerMode.swirl]) {
      testWidgets(
          '$mode: lifting the finger gives particles their own way back',
          (tester) async {
        final particles = _swarm(60);
        await tester.pumpWidget(_host(Particles(
          particles: particles,
          boundType: BoundType.wrapAround,
          interaction: ParticleInteraction(mode: mode, awayRadius: 150),
        )));
        final finger = await tester.startGesture(_center);
        await _run(tester, 1.2);
        final disturbed = particles
            .where((p) => (p.currentVelocity - p.velocity).distance > 5)
            .length;
        expect(disturbed, greaterThan(8));
        await finger.up();
        // No lurch: they ease back.
        await _run(tester, 0.1);
        expect(
          particles
              .where((p) => (p.currentVelocity - p.velocity).distance > 3)
              .length,
          greaterThan(4),
        );
        await _run(tester, 4);
        for (final p in particles) {
          expect(p.currentVelocity, p.velocity);
        }
      });
    }

    testWidgets('the cursor leaving the canvas lets go as well',
        (tester) async {
      // The canvas spans (200, 150)..(600, 450) of the screen; in its own
      // coordinates the particle starts 60 px to the right of the cursor.
      final particle =
          _dot(velocity: const Offset(0, 12), at: const Offset(260, 150));
      await tester.pumpWidget(_host(Center(
        child: SizedBox(
          width: 400,
          height: 300,
          child: Particles(
            particles: [particle],
            interaction: const ParticleInteraction(
              mode: PointerMode.swirl,
              awayRadius: 150,
              enableHover: true,
            ),
          ),
        ),
      )));
      final mouse = await _hover(tester, _center);
      await _run(tester, 1);
      expect(particle.currentVelocity.distance, greaterThan(60));
      // Outside the canvas, still on the screen.
      await mouse.moveTo(const Offset(20, 20));
      await _run(tester, 4);
      expect(particle.currentVelocity, const Offset(0, 12));
      await mouse.removePointer();
    });

    testWidgets('a mouse dragged off the canvas lets go when its button does',
        (tester) async {
      // In the canvas's own coordinates; it spans (200, 150)..(600, 450).
      final particle = _dot(at: const Offset(390, 150));
      await tester.pumpWidget(_host(Center(
        child: SizedBox(
          width: 400,
          height: 300,
          child: Particles(
            particles: [particle],
            interaction: const ParticleInteraction(
              mode: PointerMode.swirl,
              awayRadius: 150,
              enableHover: true,
            ),
          ),
        ),
      )));
      final mouse = await _hover(tester, _center);
      await mouse.down(_center);
      // Dragged out through the right-hand edge, 40 px past the particle.
      await mouse.moveTo(const Offset(630, 300));
      await _run(tester, 1);
      expect(particle.currentVelocity.distance, greaterThan(40),
          reason: 'the drag goes on outside the canvas');
      await mouse.up();
      await _run(tester, 4);
      expect(particle.currentVelocity, Offset.zero,
          reason: 'no cursor is left hovering out there');
      // Coming back in is a hover like any other.
      await mouse.moveTo(const Offset(580, 300));
      await _run(tester, 1);
      expect(particle.currentVelocity.distance, greaterThan(20));
      await mouse.removePointer();
    });

    testWidgets(
        'in a bouncing scene they return to their velocity as the '
        'edges have turned it', (tester) async {
      final particles = _swarm(60);
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        boundType: BoundType.bounce,
        interaction: const ParticleInteraction(
          mode: PointerMode.swirl,
          awayRadius: 150,
        ),
      )));
      final finger = await tester.startGesture(_center);
      await _run(tester, 1.5);
      await finger.up();
      await _run(tester, 5);
      for (final p in particles) {
        expect(p.currentVelocity.dx.abs(), closeTo(p.velocity.dx.abs(), 1e-9));
        expect(p.currentVelocity.dy.abs(), closeTo(p.velocity.dy.abs(), 1e-9));
      }
      // Still that way a long time later: nothing keeps steering them.
      final snapshot = [for (final p in particles) p.currentVelocity.distance];
      await _run(tester, 3);
      expect([for (final p in particles) p.currentVelocity.distance], snapshot);
    });

    testWidgets('with physics, the scene\'s own forces decide', (tester) async {
      Future<double> speedAfter(ParticlePhysics physics) async {
        // (Steering works against the pointer while it stirs, too.)
        final particle = _dot(
            velocity: const Offset(0, 10), at: _center + const Offset(70, 0));
        await tester.pumpWidget(_host(Particles(
          key: UniqueKey(),
          particles: [particle],
          boundType: BoundType.wrapAround,
          particlePhysics: physics,
          interaction: const ParticleInteraction(
            mode: PointerMode.swirl,
            awayRadius: 150,
          ),
        )));
        final finger = await tester.startGesture(_center);
        await _run(tester, 1.5);
        expect(particle.currentVelocity.distance, greaterThan(40));
        await finger.up();
        await _run(tester, 6);
        return particle.currentVelocity.distance;
      }

      // Nothing in this scene slows a particle down, and the interaction
      // does not take it upon itself to.
      expect(await speedAfter(const ParticlePhysics(gravityScale: 0)),
          greaterThan(40));
      // Steering brings it back to its own velocity.
      expect(
        await speedAfter(const ParticlePhysics(gravityScale: 0, steering: 2)),
        closeTo(10, 0.5),
      );
    });

    testWidgets('switching the interaction off mid-press lets go',
        (tester) async {
      final particle = _dot(at: _center + const Offset(60, 0));
      Widget scene(ParticleInteraction? interaction) => _host(Particles(
            particles: [particle],
            interaction: interaction,
          ));
      await tester.pumpWidget(scene(const ParticleInteraction(
        mode: PointerMode.swirl,
        awayRadius: 150,
      )));
      final finger = await tester.startGesture(_center);
      await _run(tester, 0.5);
      expect(particle.currentVelocity.distance, greaterThan(30));
      // Back to a plain repel while the finger is still down...
      await tester.pumpWidget(scene(const ParticleInteraction()));
      await _run(tester, 4);
      expect(particle.currentVelocity, Offset.zero);
      // ...and removing the interaction altogether is safe too.
      await tester.pumpWidget(scene(const ParticleInteraction(
        mode: PointerMode.attract,
        awayRadius: 150,
      )));
      await finger.moveTo(_center + const Offset(1, 0));
      await tester.pumpWidget(scene(null));
      await _run(tester, 0.2);
      await finger.up();
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });

    testWidgets('a second finger does not take the particles from the first',
        (tester) async {
      final particle = _dot(at: _center + const Offset(60, 0));
      await tester.pumpWidget(_host(Particles(
        particles: [particle],
        interaction: const ParticleInteraction(
          mode: PointerMode.attract,
          awayRadius: 100,
        ),
      )));
      // Out of reach of the first finger, within reach of the second.
      final first = await tester.startGesture(const Offset(100, 100));
      final second = await tester.startGesture(_center, pointer: 9);
      await _run(tester, 1);
      expect(particle.position, _center + const Offset(60, 0));
      await second.up();
      await first.up();
      // Now the canvas is free again.
      final third = await tester.startGesture(_center);
      await _run(tester, 1);
      expect(particle.position.dx, lessThan(_center.dx + 55));
      await third.up();
    });
  });

  group('repel, as written for 3.2.0', () {
    // What 3.2.0 did to one particle, copied from its source: push it
    // straight away from the pointer, out to the radius.
    Offset pushedBy320(Offset position, Offset pointer, double awayRadius) {
      final distance = sqrt(
          (pointer.dx - position.dx) * (pointer.dx - position.dx) +
              (pointer.dy - position.dy) * (pointer.dy - position.dy));
      if (!(distance < awayRadius)) return position;
      final directiondx = (pointer.dx - position.dx) / distance;
      final directiondy = (pointer.dy - position.dy) / distance;
      return Offset(
        position.dx - (awayRadius - distance) * directiondx,
        position.dy - (awayRadius - distance) * directiondy,
      );
    }

    List<Particle> grid() => [
          for (var x = 310.0; x <= 490; x += 30)
            for (var y = 210.0; y <= 390; y += 30)
              _dot(velocity: const Offset(3, -2), at: Offset(x, y)),
        ];

    testWidgets('a tap glides particles out to awayRadius along the curve',
        (tester) async {
      final particles = grid();
      // Not const: 3.2.0 had no const constructor.
      // ignore: prefer_const_constructors
      final interaction = ParticleInteraction(
        awayRadius: 80,
        enableHover: true,
      );
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        paused: true, // only the interaction moves anything
        interaction: interaction,
      )));
      await tester.pump();
      const tap = Offset(403, 296);
      final begins = [for (final p in particles) p.position];
      final ends = [for (final b in begins) pushedBy320(b, tap, 80)];
      expect(
        [for (var i = 0; i < begins.length; i++) ends[i] != begins[i]]
            .where((moved) => moved)
            .length,
        inInclusiveRange(10, 30),
        reason: 'some inside the radius, some outside',
      );

      await tester.tapAt(tap);
      await tester.pump();
      // 600 ms by default.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      for (var i = 0; i < particles.length; i++) {
        expect((particles[i].position - ends[i]).distance, lessThan(1e-9));
        // A push moves a particle; it does not change where it is heading.
        expect(particles[i].currentVelocity, const Offset(3, -2));
      }
    });

    testWidgets(
        'half-way through the glide a particle is where the default '
        'curve puts it', (tester) async {
      final particle = _dot(at: const Offset(430, 300));
      await tester.pumpWidget(_host(Particles(
        particles: [particle],
        paused: true,
        // ignore: prefer_const_constructors
        interaction: ParticleInteraction(awayRadius: 80, enableHover: true),
      )));
      await tester.pump();
      await tester.tapAt(_center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // 600 ms, Curves.easeIn: from 30 px to 80 px from the tap.
      final t = Curves.easeIn.transform(0.5);
      expect(particle.position.dx, closeTo(430 + 50 * t, 1e-6));
      expect(particle.position.dy, 300);
      await tester.pump(const Duration(milliseconds: 400));
      expect(particle.position.dx, closeTo(480, 1e-9));
    });

    testWidgets('the cursor pushes particles out to awayRadius at once',
        (tester) async {
      final particles = grid();
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        paused: true,
        // ignore: prefer_const_constructors
        interaction: ParticleInteraction(awayRadius: 80, enableHover: true),
      )));
      await tester.pump();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(20, 20));
      var expected = [for (final p in particles) p.position];
      for (final at in const [
        Offset(380, 290),
        Offset(395, 300),
        Offset(410, 310),
        Offset(440, 330),
      ]) {
        expected = [for (final e in expected) pushedBy320(e, at, 80)];
        await mouse.moveTo(at);
        // In the handler itself: no frame has to pass.
        for (var i = 0; i < particles.length; i++) {
          expect(
              (particles[i].position - expected[i]).distance, lessThan(1e-9));
        }
      }
      for (final p in particles) {
        expect(p.currentVelocity, const Offset(3, -2));
      }
      await mouse.removePointer();
    });

    testWidgets('holding and dragging does nothing more than the tap did',
        (tester) async {
      final near = _dot(at: const Offset(430, 300));
      final elsewhere = _dot(at: const Offset(630, 300));
      await tester.pumpWidget(_host(Particles(
        particles: [near, elsewhere],
        // ignore: prefer_const_constructors
        interaction: ParticleInteraction(
          awayRadius: 80,
          enableHover: true,
          onTapAnimation: false,
        ),
      )));
      await tester.pump();
      final finger = await tester.startGesture(_center);
      await tester.pump();
      expect(near.position.dx, closeTo(480, 1e-9));
      // Drag right over the other particle and keep the finger there.
      await finger.moveTo(const Offset(620, 300));
      await _run(tester, 1);
      expect(elsewhere.position, const Offset(630, 300));
      expect(elsewhere.currentVelocity, Offset.zero);
      expect(near.position.dx, closeTo(480, 1e-9));
      await finger.up();
    });

    testWidgets('it adds nothing to the tree and never engages the engine',
        (tester) async {
      final particles = grid();
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        // ignore: prefer_const_constructors
        interaction: ParticleInteraction(awayRadius: 80, enableHover: true),
      )));
      // The layer is what it always was: a mouse region over a tap detector.
      final layer = find.byType(ParticleInteraction);
      expect(
        find.descendant(of: layer, matching: find.byType(Listener)),
        findsOneWidget,
        reason: 'only the one inside GestureDetector',
      );
      expect(find.descendant(of: layer, matching: find.byType(MouseRegion)),
          findsOneWidget);
      expect(
        find.descendant(of: layer, matching: find.byType(GestureDetector)),
        findsOneWidget,
      );
      // Hovering pushes, and leaves every velocity alone.
      const cursor = Offset(403, 296);
      final mouse = await _hover(tester, cursor);
      for (final p in particles) {
        expect((p.position - cursor).distance, greaterThanOrEqualTo(80 - 1e-9));
      }
      await _run(tester, 1);
      for (final p in particles) {
        expect(p.currentVelocity, const Offset(3, -2));
      }
      await mouse.removePointer();
    });

    testWidgets('strength and the other new options leave repel alone',
        (tester) async {
      Future<Offset> tapped(ParticleInteraction interaction) async {
        final particle = _dot(at: const Offset(430, 300));
        await tester.pumpWidget(_host(Particles(
          key: UniqueKey(),
          particles: [particle],
          interaction: interaction,
        )));
        await tester.pump();
        await tester.tapAt(_center);
        await _run(tester, 1);
        return particle.position;
      }

      final plain = await tapped(const ParticleInteraction(awayRadius: 80));
      expect(plain.dx, closeTo(480, 1e-9));
      expect(
        await tapped(const ParticleInteraction(awayRadius: 80, strength: 5000)),
        plain,
      );
      expect(
        await tapped(const ParticleInteraction(
          awayRadius: 80,
          mode: PointerMode.repel,
          connectPointer: true,
        )),
        plain,
      );
    });
  });

  group('a finger that outlives the interaction', () {
    Widget scene({ParticleInteraction? interaction, Key? key}) =>
        Directionality(
          textDirection: TextDirection.ltr,
          child: Particles(
            key: key,
            particles: [
              CircularParticle(
                radius: 2,
                color: Colors.white,
                velocity: const Offset(20, 0),
              ),
            ],
            interaction: interaction,
          ),
        );
    const attract = ParticleInteraction(
      mode: PointerMode.attract,
      connectPointer: true,
    );

    testWidgets('lifts without an error after the scene has gone',
        (tester) async {
      await tester.pumpWidget(scene(interaction: attract));
      final finger = await tester.startGesture(const Offset(200, 150));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pumpWidget(const SizedBox());
      await finger.moveBy(const Offset(10, 10));
      await finger.up();
      expect(tester.takeException(), isNull);
    });

    testWidgets('lifts without an error after the interaction was removed',
        (tester) async {
      await tester.pumpWidget(scene(interaction: attract));
      final finger = await tester.startGesture(const Offset(200, 150));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pumpWidget(scene());
      await finger.moveBy(const Offset(10, 10));
      await finger.up();
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
    });

    testWidgets('lifts without an error after the scene was re-keyed',
        (tester) async {
      await tester
          .pumpWidget(scene(interaction: attract, key: const ValueKey(1)));
      final finger = await tester.startGesture(const Offset(200, 150));
      await tester.pump(const Duration(milliseconds: 16));
      await tester
          .pumpWidget(scene(interaction: attract, key: const ValueKey(2)));
      await finger.moveBy(const Offset(10, 10));
      await finger.up();
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
    });
  });
}
