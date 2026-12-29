// Wrapping a child, completion callbacks, on-demand hearts and emoji,
// shaped confetti, shooting stars, trails across respawns.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

Widget _host(Widget child, {Size size = const Size(400, 300)}) => MaterialApp(
      home: Center(
        child: SizedBox(width: size.width, height: size.height, child: child),
      ),
    );

Particles _engine(WidgetTester tester) =>
    tester.widget<Particles>(find.byType(Particles));

Future<void> _run(WidgetTester tester, double seconds) async {
  final ticks = (seconds * 30).round();
  for (var i = 0; i < ticks; i++) {
    await tester.pump(const Duration(microseconds: 33333));
  }
}

List<Particle> _live(Particles engine) => engine.burstEmitters
    .expand((e) => e.particles)
    .where((p) => !p.isExpired)
    .toList();

CircularParticle _dot({double lifetime = 1}) => CircularParticle(
      radius: 2,
      color: Colors.white,
      velocity: Offset.zero,
      lifetime: lifetime,
    );

void main() {
  group('BurstEmitter.isIdle', () {
    test('is idle until fired and again once its particles have expired', () {
      final emitter = BurstEmitter(
        controller: BurstEmitterController(),
        particleCount: 5,
        particleFactory: (_, __) => _dot(lifetime: 0.5),
      )..initialize(const Size(100, 100));
      expect(emitter.isIdle, isTrue);

      emitter.trigger();
      expect(emitter.isIdle, isFalse, reason: 'a burst is waiting');
      emitter.updateParticles(0.016, 100, 100, const Size(100, 100));
      expect(emitter.isIdle, isFalse, reason: 'particles are alive');
      emitter.updateParticles(0.3, 100, 100, const Size(100, 100));
      expect(emitter.isIdle, isFalse);
      emitter.updateParticles(0.3, 100, 100, const Size(100, 100));
      expect(emitter.isIdle, isTrue);
      emitter.dispose();
    });

    test('fire() by hand counts as busy straight away', () {
      final emitter = BurstEmitter(
        controller: BurstEmitterController(),
        particleCount: 3,
        particleFactory: (_, __) => _dot(),
      )..fire(const Size(100, 100));
      expect(emitter.isIdle, isFalse);
    });

    test('a scheduled burst keeps the emitter busy; forever never ends', () {
      final once = BurstEmitter(
        particleCount: 2,
        initialDelay: const Duration(seconds: 1),
        particleFactory: (_, __) => _dot(lifetime: 0.2),
      )..initialize(const Size(100, 100));
      expect(once.isIdle, isFalse, reason: 'the first burst is scheduled');
      once.updateParticles(0.99, 100, 100, const Size(100, 100));
      expect(once.isIdle, isFalse, reason: 'still scheduled');
      once.updateParticles(0.02, 100, 100, const Size(100, 100));
      expect(once.isIdle, isFalse, reason: 'fired: particles are alive');
      once.updateParticles(0.3, 100, 100, const Size(100, 100));
      expect(once.isIdle, isTrue);

      final forever = BurstEmitter(
        particleCount: 2,
        repeatCount: 0,
        repeatInterval: const Duration(seconds: 1),
        particleFactory: (_, __) => _dot(lifetime: 0.2),
      )..initialize(const Size(100, 100));
      for (var i = 0; i < 50; i++) {
        forever.updateParticles(0.1, 100, 100, const Size(100, 100));
        expect(forever.isIdle, isFalse);
      }
    });
  });

  group('onBurstsComplete / onComplete', () {
    testWidgets('Particles reports each time its bursts have finished',
        (tester) async {
      final controller = BurstEmitterController();
      var completed = 0;
      final emitter = BurstEmitter(
        controller: controller,
        particleCount: 8,
        particleFactory: (_, __) => _dot(lifetime: 0.5),
      );
      await tester.pumpWidget(_host(Particles(
        particles: const [],
        burstEmitters: [emitter],
        onBurstsComplete: () => completed++,
      )));
      await _run(tester, 1);
      expect(completed, 0, reason: 'nothing has fired yet');

      controller.trigger();
      await _run(tester, 0.3);
      expect(completed, 0);
      await _run(tester, 0.4);
      expect(completed, 1);
      await _run(tester, 1);
      expect(completed, 1, reason: 'reported once, not every frame');

      // Overlapping bursts are one busy period.
      controller.trigger();
      await _run(tester, 0.3);
      controller.trigger();
      await _run(tester, 0.3);
      expect(completed, 1);
      await _run(tester, 0.5);
      expect(completed, 2);
    });

    testWidgets('confetti calls onComplete when the volley is over',
        (tester) async {
      var completed = 0;
      final controller = BurstEmitterController();
      await tester.pumpWidget(_host(ParticleEffect.confetti(
        controller: controller,
        autoPlay: true,
        onComplete: () => completed++,
      )));
      await _run(tester, 4.5);
      expect(completed, 0);
      await _run(tester, 1);
      expect(completed, 1);

      controller.trigger();
      await _run(tester, 5.5);
      expect(completed, 2);
    });

    testWidgets('a running fireworks show never completes', (tester) async {
      var completed = 0;
      await tester.pumpWidget(_host(ParticleEffect.fireworks(
        onComplete: () => completed++,
      )));
      await _run(tester, 12);
      expect(completed, 0);
    });

    testWidgets('onComplete may remove the effect', (tester) async {
      var show = true;
      await tester.pumpWidget(StatefulBuilder(
        builder: (context, setState) => _host(show
            ? ParticleEffect.confetti(
                count: 10,
                onComplete: () => setState(() => show = false),
              )
            : const SizedBox()),
      ));
      await _run(tester, 6);
      expect(find.byType(ParticleEffect), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('child', () {
    testWidgets('the effect takes the size of its child and lets taps through',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        home: Center(
          child: ParticleEffect.snow(
            child: SizedBox(
              width: 220,
              height: 140,
              child: FilledButton(
                onPressed: () => taps++,
                child: const Text('Tap'),
              ),
            ),
          ),
        ),
      ));
      expect(tester.getSize(find.byType(ParticleEffect)), const Size(220, 140));
      expect(tester.getSize(find.byType(Particles)), const Size(220, 140));
      expect(tester.getRect(find.byType(Particles)),
          tester.getRect(find.byType(FilledButton)));
      await tester.tap(find.text('Tap'));
      expect(taps, 1);
      await _run(tester, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the child gets the constraints it would have had anyway',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.starfield(
        child: ColoredBox(color: Colors.black, child: Text('Hi')),
      )));
      // Tight 400×300 from the SizedBox reaches the child unchanged.
      expect(
          tester.getSize(find.byType(ColoredBox).last), const Size(400, 300));
      expect(tester.getSize(find.byType(Particles)), const Size(400, 300));
    });

    testWidgets('the effect paints over the child, or under it with behind',
        (tester) async {
      Future<List<bool>> order(bool behind) async {
        await tester.pumpWidget(_host(ParticleEffect.bubbles(
          behind: behind,
          child: const Placeholder(),
        )));
        final stack = tester.widget<Stack>(find
            .descendant(
              of: find.byType(ParticleEffect),
              matching: find.byType(Stack),
            )
            .first);
        // The effect layer is the positioned one.
        return [for (final child in stack.children) child is Positioned];
      }

      expect(await order(false), [false, true], reason: 'effect on top');
      expect(await order(true), [true, false], reason: 'effect underneath');
    });

    testWidgets('width and height are ignored once there is a child',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.snow(
        width: 50,
        height: 50,
        child: SizedBox.expand(),
      )));
      expect(tester.getSize(find.byType(Particles)), const Size(400, 300));
    });

    testWidgets('changing the child does not restart the effect',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.snow(
        seed: 4,
        child: Text('one'),
      )));
      await _run(tester, 1);
      final before = _engine(tester).particles;
      await tester.pumpWidget(_host(const ParticleEffect.snow(
        seed: 4,
        child: Text('two'),
      )));
      await tester.pump();
      expect(_engine(tester).particles, same(before));
      expect(find.text('two'), findsOneWidget);
    });
  });

  group('hearts', () {
    testWidgets('rise from the bottom edge in a stream', (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.hearts(seed: 2)));
      await _run(tester, 8);
      final engine = _engine(tester);
      expect(engine.particles, isNotEmpty);
      expect(engine.particles.every((p) => p is PathParticle), isTrue);
      // Nothing sinks: every heart is at or above its spawn line and rising
      // on average.
      for (final p in engine.particles) {
        expect(p.position.dy, lessThan(300 + 6));
      }
      final meanVy = engine.particles
              .map((p) => p.currentVelocity.dy)
              .reduce((a, b) => a + b) /
          engine.particles.length;
      expect(meanVy, lessThan(-20));
    });

    testWidgets('pop on demand and float upward', (tester) async {
      final likes = BurstEmitterController();
      var completed = 0;
      await tester.pumpWidget(_host(ParticleEffect.hearts(
        controller: likes,
        autoPlay: false,
        seed: 5,
        onComplete: () => completed++,
      )));
      await _run(tester, 1);
      final engine = _engine(tester);
      expect(engine.particles, isEmpty, reason: 'autoPlay is off');
      expect(_live(engine), isEmpty);

      likes.trigger(at: const Offset(200, 250));
      await _run(tester, 0.1);
      expect(_live(engine), hasLength(6));
      await _run(tester, 1);
      for (final heart in _live(engine)) {
        expect(heart.position.dy, lessThan(250), reason: 'hearts go up');
        expect(heart.currentVelocity.dy, lessThan(0),
            reason: 'and keep rising');
      }
      await _run(tester, 2);
      expect(_live(engine), isEmpty);
      expect(completed, 1);
    });

    testWidgets('popCount sets the size of a pop', (tester) async {
      final likes = BurstEmitterController();
      await tester.pumpWidget(_host(ParticleEffect.hearts(
        controller: likes,
        popCount: 1,
      )));
      likes.trigger();
      await _run(tester, 0.1);
      expect(_live(_engine(tester)), hasLength(1));
      // Default spot: bottom center.
      expect(
        (_live(_engine(tester)).single.position - const Offset(200, 272))
            .distance,
        lessThan(60),
      );
    });

    testWidgets('stream and pops can run together', (tester) async {
      final likes = BurstEmitterController();
      await tester.pumpWidget(_host(
          ParticleEffect.hearts(controller: likes, autoPlay: true, seed: 1)));
      likes.trigger();
      await _run(tester, 0.5);
      final engine = _engine(tester);
      expect(engine.particles, isNotEmpty);
      expect(_live(engine), hasLength(6));
    });
  });

  group('emoji reactions', () {
    testWidgets('autoPlay off shows nothing until triggered', (tester) async {
      final reactions = BurstEmitterController();
      await tester.pumpWidget(_host(ParticleEffect.emoji(
        emojis: const ['👍', '🔥'],
        controller: reactions,
        popCount: 3,
      )));
      await _run(tester, 0.5);
      final engine = _engine(tester);
      expect(engine.particles, isEmpty);
      reactions.trigger();
      await _run(tester, 0.1);
      final live = _live(engine);
      expect(live, hasLength(3));
      expect(live.every((p) => p is TextParticle), isTrue);
      await _run(tester, 3.5);
      expect(_live(engine), isEmpty);
    });

    testWidgets('without a controller it behaves as before', (tester) async {
      await tester.pumpWidget(
          _host(const ParticleEffect.emoji(emojis: ['🍂'], seed: 1)));
      final engine = _engine(tester);
      expect(engine.particles, isNotEmpty);
      expect(engine.burstEmitters, isEmpty);
    });
  });

  group('sparkles, petals, shooting stars', () {
    testWidgets('sparkles swell and shrink as they twinkle', (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.sparkles(seed: 3)));
      final seen = <double>[];
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 33));
        seen.addAll(_engine(tester).particles.map((p) => p.currentScale));
      }
      expect(seen.every((s) => s >= 0 && s <= 1.0001), isTrue);
      expect(seen.where((s) => s > 0.9), isNotEmpty);
      expect(seen.where((s) => s < 0.2), isNotEmpty);
      for (final p in _engine(tester).particles) {
        expect(p.position.dx, inInclusiveRange(-1, 401));
        expect(p.position.dy, inInclusiveRange(-1, 301));
      }
    });

    testWidgets('petals fall, tumble and follow the wind', (tester) async {
      await tester
          .pumpWidget(_host(const ParticleEffect.petals(seed: 3, wind: 60)));
      await _run(tester, 3);
      final petals = _engine(tester).particles;
      expect(petals.every((p) => p is ConfettiParticle), isTrue);
      expect(petals.every((p) => (p as ConfettiParticle).path != null), isTrue);
      final meanVx =
          petals.map((p) => p.currentVelocity.dx).reduce((a, b) => a + b) /
              petals.length;
      final meanVy =
          petals.map((p) => p.currentVelocity.dy).reduce((a, b) => a + b) /
              petals.length;
      expect(meanVx, greaterThan(15), reason: 'wind carries them right');
      expect(meanVy, greaterThan(20), reason: 'they keep falling');
    });

    testWidgets('shooting stars streak down-left with a trail, a few at a time',
        (tester) async {
      await tester
          .pumpWidget(_host(const ParticleEffect.shootingStars(seed: 9)));
      final engine = _engine(tester);
      expect(engine.burstEmitters, hasLength(3));
      var maxAlive = 0, sawStreak = false;
      for (var i = 0; i < 600; i++) {
        await tester.pump(const Duration(milliseconds: 33));
        final live = _live(engine);
        maxAlive = max(maxAlive, live.length);
        for (final star in live) {
          expect(star.currentVelocity.dx, lessThan(0));
          expect(star.currentVelocity.dy, greaterThan(0));
          if (star.trailCount > 5) sawStreak = true;
        }
      }
      expect(maxAlive, inInclusiveRange(1, 3));
      expect(sawStreak, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('count sets the number of shooting-star launchers',
        (tester) async {
      await tester
          .pumpWidget(_host(const ParticleEffect.shootingStars(count: 6)));
      expect(_engine(tester).burstEmitters, hasLength(6));
    });
  });

  group('shaped confetti', () {
    testWidgets('ParticleEffect.confetti(shapes:) cuts every piece to a path',
        (tester) async {
      final star = ParticlePaths.star(radius: 7);
      final heart = ParticlePaths.heart(radius: 6);
      await tester.pumpWidget(_host(ParticleEffect.confetti(
        shapes: [star, heart],
        seed: 8,
        scale: 1.5,
      )));
      await _run(tester, 0.3);
      final pieces = _live(_engine(tester));
      expect(pieces, hasLength(140));
      final used = <Path?>{};
      for (final piece in pieces) {
        expect(piece, isA<ConfettiParticle>());
        used.add((piece as ConfettiParticle).path);
        expect(piece.currentScale, 1.5);
      }
      expect(used, {star, heart});
    });

    testWidgets('changing the shapes replays the effect', (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.confetti(seed: 1)));
      await _run(tester, 0.3);
      final before = _engine(tester).burstEmitters;
      await tester.pumpWidget(_host(ParticleEffect.confetti(
        seed: 1,
        shapes: [ParticlePaths.star()],
      )));
      await _run(tester, 0.3);
      expect(_engine(tester).burstEmitters, isNot(same(before)));
    });

    test('ConfettiParticle.shape draws its path, squashed by the flip', () {
      final path = ParticlePaths.petal(radius: 10);
      final piece = ConfettiParticle.shape(
        path: path,
        color: Colors.pink,
        velocity: Offset.zero,
        flipSpeed: 1,
      )..position = const Offset(50, 50);
      expect(piece.width, 0);
      expect(piece.height, 0);

      final face = TestRecordingCanvas();
      piece.paint(face, Size.zero);
      expect(
        face.invocations.map((i) => i.invocation.memberName).toList(),
        contains(#drawPath),
      );

      // Edge-on (a quarter turn of the flip): nothing to see.
      piece.age = pi / 2;
      final edge = TestRecordingCanvas();
      piece.paint(edge, Size.zero);
      expect(
        edge.invocations.map((i) => i.invocation.memberName),
        isNot(contains(#drawPath)),
      );
    });

    test(
        'ParticlePaths.petal is a centered, pointed oval of the size asked for',
        () {
      final petal = ParticlePaths.petal(radius: 10);
      // Tips at ±10 on the vertical axis.
      expect(petal.contains(const Offset(0, -9.5)), isTrue);
      expect(petal.contains(const Offset(0, 9.5)), isTrue);
      expect(petal.contains(const Offset(0, 10.5)), isFalse);
      // Widest around the middle, and symmetric.
      expect(petal.contains(const Offset(6, 0)), isTrue);
      expect(petal.contains(const Offset(-6, 0)), isTrue);
      expect(petal.contains(const Offset(9, 0)), isFalse);
      expect(petal.contains(const Offset(-9, 0)), isFalse);
    });
  });

  group('trails', () {
    testWidgets('a respawned particle does not drag its old trail along',
        (tester) async {
      final particle = CircularParticle(
        radius: 2,
        color: Colors.white,
        velocity: const Offset(30, 0),
        lifetime: 0.5,
        startPosition: const Offset(10, 10),
        trailEnabled: true,
        trailLength: 10,
      );
      await tester.pumpWidget(_host(Particles(
        particles: [particle],
        random: Random(1),
      )));
      // Watch it across several lifetimes: right after a respawn the trail
      // must be empty, never a line back to where it died.
      var respawns = 0;
      var lastAge = particle.age;
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (particle.age < lastAge) {
          respawns++;
          expect(particle.trailCount, lessThanOrEqualTo(1));
        }
        lastAge = particle.age;
      }
      expect(respawns, greaterThan(1));
    });

    testWidgets('a recycled emitter particle starts a fresh trail',
        (tester) async {
      final particle = CircularParticle(
        radius: 2,
        color: Colors.white,
        velocity: const Offset(0, -400),
        trailEnabled: true,
        trailLength: 12,
      );
      await tester.pumpWidget(_host(Particles(
        particles: [particle],
        particleEmitter: const Emitter(
          startPosition: Offset(200, 290),
          recycles: true,
        ),
      )));
      var lastY = particle.position.dy;
      var recycled = 0;
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (particle.position.dy > lastY + 100) {
          recycled++;
          expect(particle.trailCount, lessThanOrEqualTo(1));
        }
        lastY = particle.position.dy;
      }
      expect(recycled, greaterThan(0));
    });

    testWidgets('fast particles keep an unbroken trail', (tester) async {
      // 1500 px/s is 50 px per frame at 30 fps: more than the old 40 px
      // "teleport" cut-off, which used to punch holes in the trail.
      final particle = CircularParticle(
        radius: 2,
        color: Colors.white,
        velocity: const Offset(1500, 0),
        startPosition: const Offset(0, 150),
        trailEnabled: true,
        trailLength: 6,
      );
      await tester.pumpWidget(_host(
        Particles(particles: [particle]),
        size: const Size(1200, 600),
      ));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(microseconds: 33333));
      }
      final canvas = TestRecordingCanvas();
      final paint = tester.widget<CustomPaint>(find.descendant(
        of: find.byType(Particles),
        matching: find.byType(CustomPaint),
      ));
      paint.painter!.paint(canvas, const Size(1200, 600));
      final lines = canvas.invocations
          .where((i) => i.invocation.memberName == #drawLine)
          .length;
      // One segment between each pair of recorded positions, plus the one
      // that joins the trail to the particle.
      expect(lines, particle.trailCount);
      expect(lines, greaterThan(3));
    });

    testWidgets('a wrap-around jump is still never drawn', (tester) async {
      final particle = CircularParticle(
        radius: 2,
        color: Colors.white,
        velocity: const Offset(300, 0),
        startPosition: const Offset(380, 150),
        trailEnabled: true,
        trailLength: 8,
      );
      await tester.pumpWidget(_host(Particles(
        particles: [particle],
        boundType: BoundType.wrapAround,
      )));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(microseconds: 33333));
      }
      expect(particle.position.dx, lessThan(100), reason: 'it wrapped');
      final canvas = TestRecordingCanvas();
      final paint = tester.widget<CustomPaint>(find.descendant(
        of: find.byType(Particles),
        matching: find.byType(CustomPaint),
      ));
      paint.painter!.paint(canvas, const Size(400, 300));
      for (final call in canvas.invocations
          .where((i) => i.invocation.memberName == #drawLine)) {
        final a = call.invocation.positionalArguments[0] as Offset;
        final b = call.invocation.positionalArguments[1] as Offset;
        expect((a - b).distance, lessThan(100));
      }
    });
  });
}
