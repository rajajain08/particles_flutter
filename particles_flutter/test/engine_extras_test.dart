// 3.6 engine additions: spring targets, facing the direction of travel,
// timed trails, the per-frame hook, sub-emitters, pausing while hidden and
// particles added to a running list.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';
import 'package:particles_flutter/src/painters/sprite_batch.dart';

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

CircularParticle _dot({
  Offset velocity = Offset.zero,
  Offset? at,
  Offset? target,
  double? lifetime,
  bool trail = false,
}) =>
    CircularParticle(
      radius: 2,
      color: Colors.white,
      velocity: velocity,
      startPosition: at,
      target: target,
      lifetime: lifetime,
      trailEnabled: trail,
      trailLength: 12,
    );

void main() {
  group('spring to target', () {
    testWidgets('particles settle on their targets without overshooting',
        (tester) async {
      final particles = [
        for (var i = 0; i < 10; i++)
          _dot(at: const Offset(20, 20), target: Offset(100.0 + i * 20, 200)),
      ];
      var maxY = 0.0;
      await tester.pumpWidget(_host(Particles(
        particlePhysics: const ParticlePhysics(gravityScale: 0, spring: 60),
        particles: particles,
        onTick: (list, _) {
          for (final p in list) {
            maxY = max(maxY, p.position.dy);
          }
        },
      )));
      await _run(tester, 3);
      for (var i = 0; i < particles.length; i++) {
        expect((particles[i].position - Offset(100.0 + i * 20, 200)).distance,
            lessThan(0.5));
        expect(particles[i].currentVelocity.distance, lessThan(1));
      }
      expect(maxY, lessThan(200.5), reason: 'critical damping: no overshoot');
    });

    testWidgets('a knocked particle comes back; lower damping swings past',
        (tester) async {
      final firm =
          _dot(at: const Offset(200, 150), target: const Offset(200, 150));
      final springy =
          _dot(at: const Offset(200, 150), target: const Offset(200, 150));
      var leftmost = double.infinity;
      await tester.pumpWidget(_host(Column(children: [
        Expanded(
          child: Particles(
            particlePhysics: const ParticlePhysics(gravityScale: 0, spring: 80),
            particles: [firm],
          ),
        ),
        Expanded(
          child: Particles(
            particlePhysics: const ParticlePhysics(
                gravityScale: 0, spring: 80, springDamping: 0.2),
            particles: [springy],
            onTick: (list, _) =>
                leftmost = min(leftmost, list.single.position.dx),
          ),
        ),
      ])));
      await tester.pump(const Duration(milliseconds: 16));
      firm.position = const Offset(300, 150);
      springy.position = const Offset(300, 150);
      await _run(tester, 4);
      expect((firm.position - const Offset(200, 150)).distance, lessThan(0.5));
      expect((springy.position - const Offset(200, 150)).distance, lessThan(3));
      // It started 100 px to the right of its target and swung well past
      // it to the left before settling.
      expect(leftmost, lessThan(180));
    });

    testWidgets('particles without a target are left alone', (tester) async {
      final free =
          _dot(velocity: const Offset(50, 0), at: const Offset(10, 100));
      await tester.pumpWidget(_host(Particles(
        particlePhysics: const ParticlePhysics(gravityScale: 0, spring: 200),
        particles: [free],
      )));
      await _run(tester, 1);
      expect(free.position.dx, closeTo(60, 2));
      expect(free.position.dy, closeTo(100, 0.01));
    });

    test('a very stiff spring on a long frame still settles', () {
      const physics =
          ParticlePhysics(gravityScale: 0, spring: 5000, springDamping: 1);
      var position = const Offset(0, 0), velocity = Offset.zero;
      const target = Offset(100, 0);
      for (var i = 0; i < 200; i++) {
        velocity = physics.applySpring(velocity, position, target, 0.1);
        position += velocity * 0.1;
        expect(position.dx.isFinite, isTrue);
        expect(position.dx, inInclusiveRange(-1, 101));
      }
      expect(position.dx, closeTo(100, 0.5));
    });

    test('a stiff, undamped spring on a long frame does not explode', () {
      const physics =
          ParticlePhysics(gravityScale: 0, spring: 5000, springDamping: 0);
      var position = const Offset(0, 0), velocity = Offset.zero;
      const target = Offset(100, 0);
      for (var i = 0; i < 400; i++) {
        position += velocity * 0.1;
        velocity = physics.applySpring(velocity, position, target, 0.1);
        expect(position.dx.isFinite, isTrue);
        expect(position.dx, inInclusiveRange(-1, 201));
      }
    });

    /// How far from its target a particle released 100 px away swings,
    /// second by second, at [fps].
    List<double> swing(double damping, int fps, {int seconds = 4}) {
      final physics =
          ParticlePhysics(gravityScale: 0, spring: 40, springDamping: damping);
      final dt = 1 / fps;
      var position = const Offset(100, 0), velocity = Offset.zero;
      final peaks = <double>[];
      for (var second = 0; second < seconds; second++) {
        var peak = 0.0;
        for (var frame = 0; frame < fps; frame++) {
          // As the engine does it: move, then apply the forces.
          position += velocity * dt;
          velocity = physics.applySpring(velocity, position, Offset.zero, dt);
          peak = max(peak, position.dx.abs());
        }
        peaks.add(peak);
      }
      return peaks;
    }

    test('an undamped spring keeps swinging, at any frame rate', () {
      for (final fps in [30, 60, 120]) {
        for (final peak in swing(0, fps)) {
          expect(peak, closeTo(100, 12), reason: '$fps fps');
        }
      }
    });

    test('a lightly damped spring dies away as fast at 30 fps as at 120', () {
      final slow = swing(0.15, 30), fast = swing(0.15, 120);
      // exp(-2 * sqrt(40) * 0.15 * t / 2): 39 after a second, 15 after two.
      expect(fast[1], closeTo(39, 6));
      expect(fast[2], closeTo(15, 4));
      for (var second = 1; second < 4; second++) {
        expect(slow[second], closeTo(fast[second], 6), reason: 's $second');
      }
    });

    test('the default spring arrives without overshooting', () {
      for (final fps in [30, 60, 120]) {
        final physics = const ParticlePhysics(gravityScale: 0, spring: 40);
        final dt = 1 / fps;
        var position = const Offset(100, 0), velocity = Offset.zero;
        for (var frame = 0; frame < fps * 3; frame++) {
          position += velocity * dt;
          velocity = physics.applySpring(velocity, position, Offset.zero, dt);
          expect(position.dx, greaterThan(-0.01));
        }
        expect(position.dx, lessThan(0.1));
      }
    });

    test('the spring respects the speed cap and does nothing when it is off',
        () {
      const capped =
          ParticlePhysics(gravityScale: 0, spring: 400, maxSpeed: 50);
      final v = capped.applySpring(
          Offset.zero, Offset.zero, const Offset(1000, 0), 0.1);
      expect(v.distance, closeTo(50, 1e-9));
      const off = ParticlePhysics(gravityScale: 0);
      expect(
        off.applySpring(
            const Offset(3, 4), Offset.zero, const Offset(1000, 0), 0.1),
        const Offset(3, 4),
      );
    });

    testWidgets('physics written for 3.5 that overrides integrate still works',
        (tester) async {
      final physics = _Vortex();
      final p =
          _dot(at: const Offset(100, 100), target: const Offset(300, 100));
      await tester.pumpWidget(_host(Particles(
        particlePhysics: physics,
        particles: [p],
      )));
      await _run(tester, 3);
      expect(physics.calls, greaterThan(100));
      // Its own force is applied, and the spring after it.
      expect(p.position.dx, closeTo(300, 1));
    });

    testWidgets('new targets morph the particles to a new place',
        (tester) async {
      final particles = [
        for (var i = 0; i < 5; i++)
          _dot(at: const Offset(50, 50), target: const Offset(50, 50)),
      ];
      await tester.pumpWidget(_host(Particles(
        particlePhysics: const ParticlePhysics(gravityScale: 0, spring: 60),
        particles: particles,
      )));
      await _run(tester, 0.5);
      for (final p in particles) {
        p.target = const Offset(300, 200);
      }
      await _run(tester, 3);
      for (final p in particles) {
        expect((p.position - const Offset(300, 200)).distance, lessThan(0.5));
      }
    });
  });

  group('alignToVelocity', () {
    testWidgets('the top of the particle points where it is going',
        (tester) async {
      TriangularParticle arrow(Offset velocity) => TriangularParticle(
            width: 6,
            height: 10,
            color: Colors.white,
            velocity: velocity,
            alignToVelocity: true,
            rotationSpeed: 9, // ignored while it moves
            startPosition: const Offset(200, 150),
          );
      final up = arrow(const Offset(0, -40));
      final right = arrow(const Offset(40, 0));
      final down = arrow(const Offset(0, 40));
      final left = arrow(const Offset(-40, 0));
      await tester.pumpWidget(_host(Particles(
        particles: [up, right, down, left],
      )));
      await _run(tester, 0.2);
      double turn(Particle p) => (p.rotation % (2 * pi) + 2 * pi) % (2 * pi);
      expect(turn(up), closeTo(0, 1e-6));
      expect(turn(right), closeTo(pi / 2, 1e-6));
      expect(turn(down), closeTo(pi, 1e-6));
      expect(turn(left), closeTo(3 * pi / 2, 1e-6));
    });

    testWidgets('it follows a curving path, and works for burst particles',
        (tester) async {
      final curving = RectangularParticle(
        width: 2,
        height: 12,
        color: Colors.white,
        velocity: const Offset(60, 0),
        alignToVelocity: true,
        startPosition: const Offset(50, 50),
      );
      final controller = BurstEmitterController();
      final emitter = BurstEmitter(
        controller: controller,
        particleCount: 12,
        pattern: const RadialBurst(minSpeed: 100, maxSpeed: 100),
        particleFactory: (_, __) => TriangularParticle(
          width: 4,
          height: 8,
          color: Colors.white,
          velocity: Offset.zero,
          alignToVelocity: true,
          lifetime: 5,
        ),
      );
      await tester.pumpWidget(_host(Particles(
        particlePhysics: const ParticlePhysics(gravityScale: 200),
        particles: [curving],
        burstEmitters: [emitter],
      )));
      controller.trigger();
      await _run(tester, 0.5);
      final v = curving.currentVelocity;
      expect(v.dy, greaterThan(50), reason: 'gravity bent its path');
      expect(curving.rotation, closeTo(atan2(v.dy, v.dx) + pi / 2, 0.05));
      for (final p in emitter.particles) {
        final pv = p.currentVelocity;
        expect(p.rotation, closeTo(atan2(pv.dy, pv.dx) + pi / 2, 1e-6));
      }
    });
  });

  group('trails', () {
    testWidgets('a trail is as long at 120 fps as at 60 fps', (tester) async {
      Future<double> trailLength(int fps) async {
        final comet = _dot(
            velocity: const Offset(120, 0),
            at: const Offset(10, 100),
            trail: true);
        await tester.pumpWidget(_host(Particles(
          key: ValueKey(fps),
          particles: [comet],
        )));
        await _run(tester, 1, fps: fps);
        expect(comet.trailCount, 12);
        return (comet.position - comet.trailPositionAt(0)).distance;
      }

      final at60 = await trailLength(60);
      final at120 = await trailLength(120);
      final at30 = await trailLength(30);
      expect(at120, closeTo(at60, at60 * 0.2));
      expect(at60, inInclusiveRange(20, 30)); // 12 points, 1/64 s apart
      expect(at30, greaterThan(at60), reason: 'one point per frame at most');
    });
  });

  group('onTick', () {
    testWidgets('runs once a frame with the live particles and the time step',
        (tester) async {
      final seen = <double>[];
      final particles = [for (var i = 0; i < 4; i++) _dot()];
      List<Particle>? given;
      await tester.pumpWidget(_host(Particles(
        timeScale: 2,
        particles: particles,
        onTick: (list, dt) {
          given = list;
          seen.add(dt);
          for (final p in list) {
            p.position = const Offset(7, 7);
          }
        },
      )));
      await _run(tester, 0.5);
      expect(seen.length, inInclusiveRange(28, 31));
      expect(seen.last, closeTo(2 / 60, 1e-3), reason: 'scaled time');
      expect(given, same(particles));
      expect(particles.every((p) => p.position == const Offset(7, 7)), isTrue);
    });
  });

  group('BurstEmitter.onParticleExpired', () {
    testWidgets('a rocket sets off a shell where it burns out', (tester) async {
      final shell = BurstEmitterController();
      final ended = <Offset>[];
      final rocket = BurstEmitter(
        particleCount: 1,
        position: (size) => Offset(size.width / 2, size.height),
        pattern: const DirectionalBurst(
            angle: -pi / 2, spreadVariance: 0, minSpeed: 200, maxSpeed: 200),
        particleFactory: (_, __) => _dot(lifetime: 0.5),
        onParticleExpired: (p) {
          ended.add(p.position);
          shell.trigger(at: p.position);
        },
      );
      final burst = BurstEmitter(
        controller: shell,
        particleCount: 20,
        particleFactory: (_, __) => _dot(lifetime: 1),
      );
      await tester.pumpWidget(_host(Particles(
        particles: const [],
        burstEmitters: [rocket, burst],
      )));
      await _run(tester, 0.4);
      expect(ended, isEmpty);
      await _run(tester, 0.2);
      expect(ended, hasLength(1), reason: 'once per particle');
      expect(ended.single.dy, closeTo(300 - 100, 8));
      final sparks = burst.particles.where((p) => !p.isExpired).toList();
      expect(sparks, hasLength(20));
      for (final spark in sparks) {
        expect((spark.position - ended.single).distance, lessThan(40));
      }
      await _run(tester, 1.5);
      expect(ended, hasLength(1));
    });
  });

  group('hidden', () {
    testWidgets('nothing is simulated while the widget is not painted',
        (tester) async {
      final mover =
          _dot(velocity: const Offset(100, 0), at: const Offset(0, 50));
      var ticks = 0;
      Widget scene({required bool hidden, bool always = false}) =>
          _host(Offstage(
            offstage: hidden,
            child: Particles(
              particles: [mover],
              simulateWhenHidden: always,
              onTick: (_, __) => ticks++,
            ),
          ));
      await tester.pumpWidget(scene(hidden: false));
      await _run(tester, 0.5);
      final shown = mover.position.dx;
      expect(shown, closeTo(50, 4));

      await tester.pumpWidget(scene(hidden: true));
      await _run(tester, 0.1); // the last few frames before it notices
      final parked = mover.position.dx;
      final ticksParked = ticks;
      await _run(tester, 2);
      expect(mover.position.dx, parked, reason: 'out of sight: no simulation');
      expect(ticks, ticksParked);

      // Back in view: it carries on from where it was, without a jump.
      await tester.pumpWidget(scene(hidden: false));
      await _run(tester, 0.5);
      expect(mover.position.dx, closeTo(parked + 50, 6));

      // Unless asked to keep going.
      await tester.pumpWidget(scene(hidden: true, always: true));
      final before = mover.position.dx;
      await _run(tester, 1);
      expect(mover.position.dx, closeTo(before + 100, 6));
    });

    testWidgets('out of sight it schedules no frames at all', (tester) async {
      for (final hide in <Widget Function(Widget)>[
        (child) => Offstage(child: child),
        (child) => Opacity(opacity: 0, child: child),
        (child) => IndexedStack(index: 0, children: [const SizedBox(), child]),
      ]) {
        final mover = _dot(velocity: const Offset(100, 0));
        // A global key: the scene keeps its state as it is moved out of
        // hiding.
        final key = GlobalKey();
        Widget scene({required bool hidden}) {
          final particles = Particles(key: key, particles: [mover]);
          return _host(hidden ? hide(particles) : particles);
        }

        await tester.pumpWidget(scene(hidden: true));
        await _run(tester, 0.2);
        var scheduled = 0;
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          if (tester.binding.hasScheduledFrame) scheduled++;
        }
        expect(scheduled, 0, reason: 'the app is idle');
        final parked = mover.position;

        // Seen: it wakes by itself and carries on.
        await tester.pumpWidget(scene(hidden: false));
        await _run(tester, 0.5);
        expect(tester.binding.hasScheduledFrame, isTrue);
        expect(mover.position.dx, greaterThan(parked.dx + 30));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('scrolled just out of a list it sleeps, and wakes on return',
        (tester) async {
      final mover =
          _dot(velocity: const Offset(40, 0), at: const Offset(10, 50));
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(MaterialApp(
        home: ListView(
          controller: scroll,
          children: [
            SizedBox(height: 200, child: Particles(particles: [mover])),
            for (var i = 0; i < 20; i++) const SizedBox(height: 200),
          ],
        ),
      ));
      await _run(tester, 0.2);
      // Off the screen, but near enough for the list to keep it alive.
      scroll.jumpTo(300);
      await _run(tester, 0.2);
      final parked = mover.position;
      await _run(tester, 1);
      expect(mover.position, parked);
      expect(tester.binding.hasScheduledFrame, isFalse);
      scroll.jumpTo(0);
      await _run(tester, 0.5);
      expect(mover.position.dx, closeTo(parked.dx + 20, 4));
    });

    testWidgets('it stays asleep through a rebuild, and a pause, out of sight',
        (tester) async {
      final mover = _dot(velocity: const Offset(100, 0));
      Widget scene({bool paused = false, bool hidden = true}) => _host(Offstage(
            offstage: hidden,
            child: Particles(particles: [mover], paused: paused),
          ));
      await tester.pumpWidget(scene());
      await _run(tester, 0.2);
      await tester.pumpWidget(scene(paused: true));
      await _run(tester, 0.1);
      await tester.pumpWidget(scene());
      await _run(tester, 0.2);
      expect(tester.binding.hasScheduledFrame, isFalse);
      final parked = mover.position;
      // Paused when it comes into view: seen, but still.
      await tester.pumpWidget(scene(paused: true, hidden: false));
      await _run(tester, 0.3);
      expect(mover.position, parked);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pumpWidget(scene(hidden: false));
      await _run(tester, 0.3);
      expect(mover.position.dx, greaterThan(parked.dx + 15));
    });

    testWidgets('bursts asked for out of sight do not all go off on return',
        (tester) async {
      final controller = BurstEmitterController();
      final emitter = BurstEmitter(
        controller: controller,
        particleCount: 20,
        maxPoolSize: 2000,
        particleFactory: (i, n) => _dot(lifetime: 5),
      );
      Widget scene({required bool hidden}) => _host(Offstage(
            offstage: hidden,
            child: Particles(particles: const [], burstEmitters: [emitter]),
          ));
      await tester.pumpWidget(scene(hidden: true));
      await _run(tester, 0.2);
      for (var i = 0; i < 50; i++) {
        controller.trigger();
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(emitter.particles, isEmpty);
      await tester.pumpWidget(scene(hidden: false));
      await _run(tester, 0.2);
      // One burst stands for the fifty.
      expect(emitter.particles, hasLength(20));

      // In sight, every one counts.
      controller
        ..trigger()
        ..trigger();
      await _run(tester, 0.1);
      expect(emitter.particles, hasLength(60));
    });

    testWidgets('a burst asked for in the frame it comes into view is fired',
        (tester) async {
      final controller = BurstEmitterController();
      final emitter = BurstEmitter(
        controller: controller,
        particleCount: 12,
        particleFactory: (i, n) => _dot(lifetime: 5),
      );
      Widget scene({required bool hidden}) => _host(Offstage(
            offstage: hidden,
            child: Particles(particles: const [], burstEmitters: [emitter]),
          ));
      await tester.pumpWidget(scene(hidden: true));
      await _run(tester, 0.3);
      controller.trigger();
      await tester.pumpWidget(scene(hidden: false));
      await _run(tester, 0.2);
      expect(emitter.particles, hasLength(12));
    });
  });

  group('shared images', () {
    testWidgets('memory pressure reaches them after the last scene has gone',
        (tester) async {
      await tester.pumpWidget(_host(Particles(
        particles: [for (var i = 0; i < 40; i++) _dot()],
      )));
      await _run(tester, 0.1);
      final sheet = SpriteSheet.instance.image;
      expect(sheet.debugDisposed, isFalse);
      await tester.pumpWidget(const SizedBox());
      tester.binding.handleMemoryPressure();
      expect(sheet.debugDisposed, isTrue);

      // The next scene builds its own again.
      await tester.pumpWidget(_host(Particles(
        particles: [for (var i = 0; i < 40; i++) _dot()],
      )));
      await _run(tester, 0.1);
      expect(tester.takeException(), isNull);
      expect(SpriteSheet.instance.image.debugDisposed, isFalse);
    });
  });

  group('growing the list', () {
    testWidgets('particles added to a running list are scattered, not piled up',
        (tester) async {
      final particles = [for (var i = 0; i < 3; i++) _dot()];
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        random: Random(3),
      )));
      await _run(tester, 0.1);
      particles.addAll([
        for (var i = 0; i < 20; i++) _dot(),
        _dot(at: const Offset(11, 12)), // an explicit place is kept
      ]);
      await _run(tester, 0.1);
      final added = particles.sublist(3, 23);
      expect(added.where((p) => p.position == Offset.zero), isEmpty);
      expect({for (final p in added) p.position}.length, 20);
      for (final p in added) {
        expect(p.position.dx, inInclusiveRange(0, 400));
        expect(p.position.dy, inInclusiveRange(0, 300));
      }
      expect(particles.last.position, const Offset(11, 12));
    });

    testWidgets('a list emptied and filled again in one go is scattered too',
        (tester) async {
      final particles = [for (var i = 0; i < 10; i++) _dot()];
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        random: Random(5),
      )));
      await _run(tester, 0.1);
      // As many as before: nothing about the length says they are new.
      particles
        ..clear()
        ..addAll([for (var i = 0; i < 10; i++) _dot()]);
      await _run(tester, 0.1);
      expect({for (final p in particles) p.position}.length, 10);
      expect(
        particles.where((p) => p.position.distance < 5),
        isEmpty,
        reason: 'piled up in the corner',
      );

      // More than before: the first ones are new as well.
      particles
        ..clear()
        ..addAll([for (var i = 0; i < 16; i++) _dot()]);
      await _run(tester, 0.1);
      expect(particles.where((p) => p.position.distance < 5), isEmpty);
    });

    testWidgets('a particle put in the place of another is given a place',
        (tester) async {
      final particles = [
        for (var i = 0; i < 6; i++) _dot(at: Offset(50.0 + i * 40, 100)),
      ];
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        random: Random(6),
      )));
      await _run(tester, 0.1);
      final kept = particles[1].position;
      particles[0] = _dot(); // no place of its own: scattered
      particles[2] = _dot(at: const Offset(7, 9)); // its own place: kept
      // One that was in the scene and has wandered to the corner is not
      // new, and is left where it is.
      particles[3].position = Offset.zero;
      await _run(tester, 0.1);
      expect(particles[0].position, isNot(Offset.zero));
      expect(particles[1].position, kept);
      expect(particles[2].position, const Offset(7, 9));
      expect(particles[3].position, Offset.zero);
    });

    testWidgets(
        'one added from onTick or onParticleExpired is never drawn unplaced',
        (tester) async {
      final seenAtCorner = <Particle>[];
      final added = <Particle>[];
      late List<Particle> particles;
      particles = [
        for (var i = 0; i < 4; i++) _Witness(seenAtCorner, lifetime: 0.2),
      ];
      var frame = 0;
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        random: Random(8),
        onParticleExpired: (_) {
          if (added.length < 12) {
            final fresh = _Witness(seenAtCorner);
            added.add(fresh);
            particles.add(fresh);
          }
        },
        onTick: (list, _) {
          if (++frame % 5 == 0 && added.length < 24) {
            final fresh = _Witness(seenAtCorner);
            added.add(fresh);
            list.add(fresh);
          }
        },
      )));
      await _run(tester, 1.5);
      expect(added.length, greaterThan(12));
      expect(seenAtCorner, isEmpty);
      for (final p in added) {
        expect(p.position.distance, greaterThan(5));
      }
    });

    testWidgets(
        'a particle that moves to another running scene keeps its place',
        (tester) async {
      final first = [_dot(at: const Offset(120, 80))];
      final second = [_dot(at: const Offset(30, 30))];
      await tester.pumpWidget(_host(Column(children: [
        Expanded(child: Particles(particles: first)),
        Expanded(child: Particles(particles: second)),
      ])));
      await _run(tester, 0.1);
      final traveller = first.removeAt(0)..position = const Offset(0, 0);
      second.add(traveller);
      await _run(tester, 0.1);
      expect(traveller.position, Offset.zero);
    });
  });
}

/// A subclass as one written against 3.5.0 would look: `integrate` with
/// the parameters it had then.
class _Vortex extends ParticlePhysics {
  _Vortex() : super(gravityScale: 0, spring: 60);

  int calls = 0;

  @override
  Offset integrate(
    Offset velocity,
    Offset position,
    double deltaTime, {
    double time = 0,
    Offset cruiseVelocity = Offset.zero,
  }) {
    calls++;
    return super.integrate(velocity, position, deltaTime,
        time: time, cruiseVelocity: cruiseVelocity);
  }
}

/// A particle that notes when it is painted in the top-left corner, where
/// one that was never given a place would be.
class _Witness extends Particle {
  _Witness(this.seenAtCorner, {super.lifetime})
      : super(color: const Color(0xFFFFFFFF), velocity: Offset.zero);

  final List<Particle> seenAtCorner;

  @override
  void drawParticle(Canvas canvas, Size size) {
    if (position.distance < 5) seenAtCorner.add(this);
  }
}
