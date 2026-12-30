// The ready-made effects where a first look does not go: an option that
// only changes its sign, a text that changes on a hidden tab, a page that
// scrolls under the pointer, a pause in mid-flight, a stream that starts
// out paused, an effect played over the screen with a child, and more
// rockets than anybody planned for.
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

const _canvas = Size(400, 300);
const _frame = Duration(microseconds: 16667);

Widget _host(Widget effect, {Size size = _canvas}) => MaterialApp(
      home: Center(
        child: SizedBox(width: size.width, height: size.height, child: effect),
      ),
    );

/// The engine of the effect on show — or of one that is built but not
/// shown, on a hidden tab.
Particles _engine(WidgetTester tester) =>
    tester.widget<Particles>(find.byType(Particles, skipOffstage: false));

Future<void> _run(WidgetTester tester, double seconds) async {
  final ticks = (seconds * 60).round();
  for (var i = 0; i < ticks; i++) {
    await tester.pump(_frame);
  }
}

/// Lets the off-frame work (drawing the text, reading it back) finish,
/// then builds with the result.
Future<void> _sampled(WidgetTester tester, {int rounds = 6}) async {
  for (var i = 0; i < rounds; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
    await tester.pump();
  }
}

List<Particle> _live(Particles engine) => engine.burstEmitters
    .expand((e) => e.particles)
    .where((p) => !p.isExpired)
    .toList();

/// The rockets of a fireworks show: the emitters that launch one trailed
/// particle at a time.
List<Particle> _rockets(Particles engine) => [
      for (final emitter in engine.burstEmitters)
        if (emitter.particleCount == 1 && emitter.enableTrails)
          ...emitter.particles.where((p) => !p.isExpired),
    ];

/// The flashes at the heart of the shells that are bursting right now.
Iterable<Particle> _newFlashes(Particles engine) => _live(engine)
    .where((p) => p.lifetime == 0.3 && p.trailCount == 0 && p.age < 0.02);

/// The sparks in the air: everything but rockets and flashes.
List<Particle> _sparks(Particles engine) => [
      for (final emitter in engine.burstEmitters)
        if (emitter.particleCount != 1)
          ...emitter.particles.where((p) => !p.isExpired),
    ];

/// The farthest any particle is from the point it belongs on.
double _worstOffTarget(List<Particle> particles) => particles
    .map((p) =>
        p.target == null ? double.infinity : (p.position - p.target!).distance)
    .fold(0.0, (a, b) => max(a, b));

/// Where, from top to bottom, the particles of a text are that something
/// has pushed off their points.
double _holeAt(List<Particle> particles) {
  final pushed = particles
      .where((p) => (p.position - p.target!).distance > 6)
      .map((p) => p.target!.dy)
      .toList();
  expect(pushed, isNotEmpty, reason: 'nothing has been pushed aside');
  return pushed.reduce((a, b) => a + b) / pushed.length;
}

/// An effect at the top of a page that scrolls.
Widget _onAPage(Widget effect) => MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: Column(children: [
            SizedBox(width: 800, height: 400, child: effect),
            const SizedBox(height: 2000),
          ]),
        ),
      ),
    );

void main() {
  group('an option that has changed is taken as changed', () {
    testWidgets('wind that turns round blows the other way', (tester) async {
      final blown = <String, Widget Function(double wind)>{
        'snow': (wind) => ParticleEffect.snow(wind: wind, seed: 1),
        'rain': (wind) => ParticleEffect.rain(wind: wind, seed: 1),
        'petals': (wind) => ParticleEffect.petals(wind: wind, seed: 1),
      };
      double drift(List<Particle> particles) =>
          particles.map((p) => p.velocity.dx).reduce((a, b) => a + b) /
          particles.length;

      for (final MapEntry(key: name, value: effect) in blown.entries) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_host(effect(62.5)));
        await _run(tester, 0.3);
        final list = _engine(tester).particles;
        expect(drift(list), greaterThan(20), reason: name);

        await tester.pumpWidget(_host(effect(-62.5)));
        await _run(tester, 0.3);
        expect(_engine(tester).particles, same(list), reason: name);
        expect(drift(list), lessThan(-20),
            reason: 'the $name still blows to the right');
      }
    });

    testWidgets('a smoke plume moved to the other side rises from there',
        (tester) async {
      Widget smoke(Alignment origin) =>
          _host(ParticleEffect.smoke(origin: origin, spread: 0.1, wind: 0));
      double source() =>
          _engine(tester).particleEmitter!.area!(_canvas).center.dx;

      await tester.pumpWidget(smoke(const Alignment(-0.6, 1)));
      await _run(tester, 1);
      expect(source(), closeTo(80, 1));
      await tester.pumpWidget(smoke(const Alignment(0.6, 1)));
      await _run(tester, 1);
      expect(source(), closeTo(320, 1));
      // The puffs really do start there now.
      final puffs = _engine(tester).particles;
      final ages = {for (final p in puffs) p: p.age};
      var born = 0;
      for (var frame = 0; frame < 120; frame++) {
        await tester.pump(_frame);
        for (final puff in puffs) {
          if (puff.age < ages[puff]! || (ages[puff] == 0 && puff.age > 0)) {
            expect(puff.position.dx, inInclusiveRange(290, 350));
            born++;
          }
          ages[puff] = puff.age;
        }
      }
      expect(born, greaterThan(10));
    });

    testWidgets('confetti shapes swapped for their mirror image are cut anew',
        (tester) async {
      // Not a single whole number in it, and the same box, the same length
      // of outline and the same number of corners either way round.
      Path arrow(double d) => Path()
        ..moveTo(-8.8 * d, -3.3)
        ..lineTo(2.2 * d, -3.3)
        ..lineTo(2.2 * d, -7.7)
        ..lineTo(8.8 * d, 0)
        ..lineTo(2.2 * d, 7.7)
        ..lineTo(2.2 * d, 3.3)
        ..lineTo(-8.8 * d, 3.3)
        ..close();
      final controller = BurstEmitterController();
      Widget confetti(Path shape) => _host(ParticleEffect.confetti(
          controller: controller, count: 12, shapes: [shape]));

      final right = arrow(1), left = arrow(-1);
      await tester.pumpWidget(confetti(right));
      final before = _engine(tester).burstEmitters;
      // The same arrow drawn again is no change…
      await tester.pumpWidget(confetti(arrow(1)));
      expect(_engine(tester).burstEmitters, same(before));
      // …the one pointing the other way is.
      await tester.pumpWidget(confetti(left));
      expect(_engine(tester).burstEmitters, isNot(same(before)));
      controller.trigger();
      await _run(tester, 0.1);
      final pieces = _live(_engine(tester)).cast<ConfettiParticle>();
      expect(pieces, hasLength(12));
      expect(pieces.every((p) => identical(p.path, left)), isTrue);
    });

    testWidgets(
        'a list changed in place is a change; equal values in a new list '
        'are not', (tester) async {
      final colors = [const Color(0xFFFF0000)];
      Widget snow(List<Color> colors) =>
          _host(ParticleEffect.snow(colors: colors, count: 20, seed: 1));
      await tester.pumpWidget(snow(colors));
      final flakes = List.of(_engine(tester).particles);
      expect(flakes.every((p) => p.color.r == 1 && p.color.b == 0), isTrue);

      await tester.pumpWidget(snow([const Color(0xFFFF0000)]));
      expect(_engine(tester).particles, orderedEquals(flakes),
          reason: 'the scene was left alone');

      colors[0] = const Color(0xFF0000FF);
      await tester.pumpWidget(snow(colors));
      final now = _engine(tester).particles;
      expect(now, hasLength(20));
      expect(now.every((p) => p.color.b == 1 && p.color.r == 0), isTrue);
    });
  });

  group('a text or shape out of sight, paused or scrolled', () {
    testWidgets('changed on a hidden tab, it does not pile up particles',
        (tester) async {
      // A price that ticks over, on the second tab of two.
      Widget tabs(int change, {int tab = 0}) => MaterialApp(
            home: IndexedStack(index: tab, children: [
              const Text('the tab on show'),
              SizedBox(
                width: 400,
                height: 200,
                child: ParticleEffect.text(
                    text: '\$${98 + change % 4}', fontSize: 40, seed: 1),
              ),
            ]),
          );
      await tester.pumpWidget(tabs(0));
      await _sampled(tester);
      final atFirst = _engine(tester).particles.length;
      expect(atFirst, greaterThan(100));

      final afterEachRound = <int>[];
      for (var change = 1; change <= 40; change++) {
        await tester.pumpWidget(tabs(change));
        await _sampled(tester, rounds: 2);
        await _run(tester, 0.2);
        if (change % 4 == 0) {
          afterEachRound.add(_engine(tester).particles.length);
        }
      }
      // Ten times round the same four prices: as many particles after the
      // last round as after the first, and never many more than one price
      // takes.
      expect(afterEachRound.toSet(), hasLength(1));
      expect(afterEachRound.last, lessThan(atFirst * 2));

      // Back on show, it is the price of the moment, made of as many
      // particles as it was at the start.
      await tester.pumpWidget(tabs(40, tab: 1));
      await _run(tester, 4);
      final particles = _engine(tester).particles;
      expect(particles, hasLength(atFirst));
      expect(_worstOffTarget(particles), lessThan(1.5));
      for (final p in particles) {
        expect(p.currentOpacity, greaterThan(0.6));
      }
    });

    testWidgets(
        'on show, spare particles still fade out, however fast the text '
        'changes', (tester) async {
      Widget word(String text) =>
          _host(ParticleEffect.text(text: text, fontSize: 60, seed: 7));
      await tester.pumpWidget(word('HELLO'));
      await _sampled(tester);
      await _run(tester, 4);
      final list = _engine(tester).particles;
      final all = list.length;

      await tester.pumpWidget(word('HEL'));
      await _sampled(tester);
      await _run(tester, 0.1);
      // Shorter again before the first spare ones have gone: they are
      // still there, fading, with the new ones.
      await tester.pumpWidget(word('H'));
      await _sampled(tester);
      expect(list, hasLength(all));
      await _run(tester, 0.15);
      expect(list, hasLength(all));
      final fading = list.where((p) => p.currentOpacity < 0.6).length;
      expect(fading, greaterThan(all ~/ 3));
      await _run(tester, 3);
      expect(list.length, lessThan(all ~/ 3));
      expect(_worstOffTarget(list), lessThan(1.5));
    });

    testWidgets('paused in mid-flight, it is shown assembled and at rest',
        (tester) async {
      final forms = <String, Widget Function({required bool paused})>{
        'a text': ({required paused}) =>
            ParticleEffect.text(text: 'HELLO', seed: 3, paused: paused),
        'a shape': ({required paused}) =>
            ParticleEffect.shape(icon: Icons.star, seed: 3, paused: paused),
      };
      for (final MapEntry(key: name, value: build) in forms.entries) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_host(build(paused: false)));
        await _sampled(tester);
        await _run(tester, 0.3);
        final particles = _engine(tester).particles;
        expect(particles, isNotEmpty);
        // Still flying in: some are far from their points, some have not
        // even been told where to go.
        expect(_worstOffTarget(particles), greaterThan(20), reason: name);

        // Reduced motion is switched on.
        await tester.pumpWidget(_host(build(paused: true)));
        await tester.pump();
        expect(_engine(tester).particles, same(particles));
        expect(_worstOffTarget(particles), 0, reason: '$name is left adrift');
        for (final p in particles) {
          expect(p.currentVelocity, Offset.zero);
          expect(p.currentOpacity, 1);
        }
        expect(tester.binding.hasScheduledFrame, isFalse);

        // And off again: it goes on from there, without flying in anew.
        await tester.pumpWidget(_host(build(paused: false)));
        await _run(tester, 0.3);
        expect(_engine(tester).particles, same(particles));
        expect(_worstOffTarget(particles), lessThan(1.5), reason: name);
      }
    });

    testWidgets('a page scrolled under a resting mouse moves the hole with it',
        (tester) async {
      await tester.pumpWidget(_onAPage(const ParticleEffect.text(
          text: 'MMMMMMMM\nMMMMMMMM\nMMMMMMMM', seed: 1)));
      await _sampled(tester);
      await _run(tester, 4);
      final particles = _engine(tester).particles;
      // The letters fill the widget from y = 72 to y = 328.
      expect(_worstOffTarget(particles), lessThan(1.5));

      final mouse = TestPointer(3, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
          mouse.addPointer(location: const Offset(400, 140)));
      await tester.sendEventToBinding(mouse.hover(const Offset(401, 140)));
      await _run(tester, 1);
      expect(_holeAt(particles), closeTo(140, 12));

      // The wheel scrolls the page by 100. The mouse has not moved, and no
      // event says where it is: it is now over y = 240 of the effect.
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 100)));
      await _run(tester, 2);
      expect(tester.getTopLeft(find.byType(ParticleEffect)).dy, -100);
      expect(_holeAt(particles), closeTo(240, 12),
          reason: 'the hole stayed where the mouse used to be');

      // Scrolled away from under the mouse altogether, it closes.
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 400)));
      await _run(tester, 2.5);
      expect(_worstOffTarget(particles), lessThan(1.5));
      await tester.sendEventToBinding(mouse.removePointer());
    });

    testWidgets('a text needs no Directionality above it', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(const Center(
        child: SizedBox(
            width: 300, height: 200, child: ParticleEffect.text(text: 'HI')),
      ));
      await _sampled(tester);
      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel('HI'), findsOneWidget);
      expect(_engine(tester).particles, isNotEmpty);
      semantics.dispose();
    });
  });

  group('the pointer over a page that moves', () {
    testWidgets('the flock avoids the mouse where it is after a scroll',
        (tester) async {
      await tester.pumpWidget(
          _onAPage(const ParticleEffect.swarm(seed: 3, count: 160)));
      final birds = _engine(tester).particles;
      // How many birds are near each of two places, on average.
      Future<(double, double)> visitors(Offset one, Offset other) async {
        var first = 0, second = 0;
        for (var frame = 0; frame < 300; frame++) {
          await tester.pump(_frame);
          first += birds.where((b) => (b.position - one).distance < 60).length;
          second +=
              birds.where((b) => (b.position - other).distance < 60).length;
        }
        return (first / 300, second / 300);
      }

      const upper = Offset(400, 100), lower = Offset(400, 300);
      final mouse = TestPointer(4, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(mouse.addPointer(location: upper));
      await tester.sendEventToBinding(mouse.hover(upper + const Offset(1, 0)));
      await _run(tester, 1.5);
      final (shunned, free) = await visitors(upper, lower);
      expect(free, greaterThan(1.5));
      expect(shunned, lessThan(free / 5));

      // The page scrolls by 200 under the mouse: it is over the lower
      // place now, and the upper one is free again.
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 200)));
      await _run(tester, 1.5);
      final (freeNow, shunnedNow) = await visitors(upper, lower);
      expect(freeNow, greaterThan(1.5));
      expect(shunnedNow, lessThan(freeNow / 5),
          reason: 'they still fly around where the mouse used to be');
      await tester.sendEventToBinding(mouse.removePointer());
    });

    testWidgets('the trail goes on from where the mouse is after a scroll',
        (tester) async {
      await tester.pumpWidget(_onAPage(const ParticleEffect.trail(seed: 2)));
      final mouse = TestPointer(5, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
          mouse.addPointer(location: const Offset(400, 100)));
      await tester.sendEventToBinding(mouse.hover(const Offset(401, 100)));
      await _run(tester, 2.5);
      expect(_live(_engine(tester)), isEmpty);

      // Scrolled by 200 with the wheel, then moved a little to the right:
      // the mouse has gone from (401, 300) to (441, 300) of the effect.
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 200)));
      await tester.pump(_frame);
      await tester.sendEventToBinding(mouse.hover(const Offset(441, 100)));
      await tester.pump(_frame);
      await tester.pump(_frame);
      final sparkles = _live(_engine(tester));
      expect(sparkles, isNotEmpty);
      for (final sparkle in sparkles) {
        expect(sparkle.position.dy, greaterThan(280),
            reason: 'a line was drawn from where the mouse used to be');
        expect(sparkle.position.dx, inInclusiveRange(380, 460));
      }
      await tester.sendEventToBinding(mouse.removePointer());
      await _run(tester, 2.5);
    });

    testWidgets('a list that shrink-wraps inside a trail can be dragged',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300, maxHeight: 200),
              child: ParticleEffect.trail(
                seed: 1,
                // Every time it scrolls, this list asks for the layout of
                // the effect around it to be done again.
                child: ListView(shrinkWrap: true, children: [
                  for (var i = 0; i < 30; i++)
                    SizedBox(height: 40, child: Text('row $i')),
                ]),
              ),
            ),
          ),
        ),
      ));
      await tester.drag(find.byType(ListView), const Offset(0, -120));
      expect(tester.takeException(), isNull);
      await tester.pump(_frame);
      await tester.pump(_frame);
      // The list has scrolled, and the finger has left a trail.
      expect(find.text('row 0'), findsNothing);
      expect(_live(_engine(tester)), isNotEmpty);
      await _run(tester, 3);
      expect(tester.takeException(), isNull);
    });
  });

  group('ParticleEffect.trail', () {
    testWidgets('a trail whose box closes while it draws comes to rest',
        (tester) async {
      Widget trail(double height) => _host(const ParticleEffect.trail(seed: 4),
          size: Size(_canvas.width, height));
      await tester.pumpWidget(trail(300));
      final box = tester.getRect(find.byType(ParticleEffect));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: box.center);
      for (var frame = 0; frame < 10; frame++) {
        await mouse.moveTo(box.center + Offset(frame * 8.0, 0));
        await tester.pump(_frame);
      }
      expect(_live(_engine(tester)), isNotEmpty);

      // Folded away in the middle of a stroke, and opened again.
      await tester.pumpWidget(trail(0));
      await _run(tester, 0.2);
      expect(find.byType(Particles), findsNothing);
      await tester.pumpWidget(trail(300));
      await _run(tester, 3);
      expect(_live(_engine(tester)), isEmpty);
      expect(_engine(tester).paused, isTrue);
      expect(tester.binding.hasScheduledFrame, isFalse,
          reason: 'nothing to draw, and yet it never rests');

      // The next stroke wakes it as usual.
      for (var frame = 0; frame < 5; frame++) {
        await mouse.moveTo(box.center + Offset(-frame * 8.0, 20));
        await tester.pump(_frame);
      }
      expect(_live(_engine(tester)), isNotEmpty);
      await _run(tester, 2.5);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await mouse.removePointer();
    });
  });

  group('fireworks with rockets, many at once', () {
    testWidgets('controller.clear() removes what the rockets carried up, too',
        (tester) async {
      final controller = BurstEmitterController();
      var completed = 0;
      await tester.pumpWidget(_host(ParticleEffect.fireworks(
        controller: controller,
        rockets: true,
        count: 20,
        seed: 1,
        onComplete: () => completed++,
      )));
      final engine = _engine(tester);
      await _run(tester, 0.1);
      controller.trigger(at: const Offset(200, 100));
      await _run(tester, 1.3);
      controller.trigger(at: const Offset(100, 80));
      await _run(tester, 0.3);
      // One shell has burst, the next rocket is on its way up.
      expect(_sparks(engine), hasLength(20));
      expect(_rockets(engine), hasLength(1));
      expect(completed, 0);

      controller.clear();
      await tester.pump(_frame);
      expect(_live(engine), isEmpty);
      expect(completed, 1, reason: 'an emptied canvas is a finished one');
      // Nothing comes back: the rocket that was removed does not burst.
      for (var frame = 0; frame < 120; frame++) {
        await tester.pump(_frame);
        expect(_live(engine), isEmpty);
      }
      expect(completed, 1);

      // The controller keeps working.
      controller.trigger(at: const Offset(300, 120));
      await _run(tester, 1.3);
      expect(_sparks(engine), hasLength(20));
      await _run(tester, 3);
      expect(_live(engine), isEmpty);
      expect(completed, 2);
    });

    testWidgets('forty rockets fired at once all fly, and every shell bursts',
        (tester) async {
      final controller = BurstEmitterController();
      await tester.pumpWidget(_host(ParticleEffect.fireworks(
          controller: controller, rockets: true, count: 25, seed: 2)));
      final engine = _engine(tester);
      await _run(tester, 0.1);
      final targets = {
        for (var i = 0; i < 40; i++) Offset(12.0 + i * 9.5, 40.0 + i % 5 * 22),
      };
      for (final target in targets) {
        controller.trigger(at: target);
      }
      await tester.pump(_frame);
      await tester.pump(_frame);
      expect(_rockets(engine), hasLength(40));

      final flashes = <Offset>{};
      var mostSparks = 0;
      for (var frame = 0; frame < 75; frame++) {
        await tester.pump(_frame);
        flashes.addAll(_newFlashes(engine).map((p) => p.position));
        mostSparks = max(mostSparks, _sparks(engine).length);
      }
      expect(_rockets(engine), isEmpty);
      expect(flashes, targets, reason: 'a shell for every rocket, in place');
      // All forty are in the air together: none gave its sparks to another.
      expect(mostSparks, 40 * 25);
      await _run(tester, 3);
      expect(_live(engine), isEmpty);
    });

    testWidgets(
        'with every rocket in the air, the oldest bursts at once to make '
        'room: no shell is lost', (tester) async {
      final controller = BurstEmitterController();
      await tester.pumpWidget(_host(ParticleEffect.fireworks(
          controller: controller, rockets: true, count: 2, seed: 3)));
      final engine = _engine(tester);
      await _run(tester, 0.1);
      Offset target(int i) => Offset(8.0 + i % 37 * 10.5, 20.0 + i ~/ 37 * 35);

      // A hundred at once all fly…
      var fired = 0;
      for (; fired < 100; fired++) {
        controller.trigger(at: target(fired));
      }
      await tester.pump(_frame);
      await tester.pump(_frame);
      expect(_rockets(engine), hasLength(100));
      final flashes = <Offset>{};

      // …and fifty more a moment later are too many to be in the air
      // together with them.
      for (; fired < 150; fired++) {
        controller.trigger(at: target(fired));
      }
      for (var frame = 0; frame < 4; frame++) {
        await tester.pump(_frame);
        flashes.addAll(_newFlashes(engine).map((p) => p.position));
      }
      final madeRoom = 150 - _rockets(engine).length;
      expect(madeRoom, greaterThan(0),
          reason: 'this wants more rockets than there is room for');
      expect(_rockets(engine).length, greaterThan(100));
      expect(flashes, hasLength(madeRoom),
          reason: 'the rockets that made room took their shells with them');

      for (var frame = 0; frame < 75; frame++) {
        await tester.pump(_frame);
        flashes.addAll(_newFlashes(engine).map((p) => p.position));
      }
      expect(flashes, {for (var i = 0; i < fired; i++) target(i)});
      await _run(tester, 3);
      expect(_live(engine), isEmpty);
    });
  });

  group('a stream that starts out paused', () {
    final streams = <String, Widget Function({required bool paused})>{
      'smoke': ({required paused}) =>
          ParticleEffect.smoke(seed: 1, paused: paused),
      'a plume of smoke': ({required paused}) => ParticleEffect.smoke(
          seed: 1, origin: const Alignment(0, 0.6), paused: paused),
      'fire': ({required paused}) =>
          ParticleEffect.fire(seed: 1, paused: paused),
      'embers': ({required paused}) =>
          ParticleEffect.embers(seed: 1, count: 80, paused: paused),
      'hearts': ({required paused}) =>
          ParticleEffect.hearts(seed: 1, count: 80, paused: paused),
    };

    for (final MapEntry(key: name, value: build) in streams.entries) {
      testWidgets('$name is shown as it would look by now, standing still',
          (tester) async {
        await tester.pumpWidget(_host(build(paused: true)));
        await tester.pump();
        expect(tester.binding.hasScheduledFrame, isFalse);
        final particles = _engine(tester).particles;
        expect(particles.length, greaterThanOrEqualTo(8));

        // Most of it can be seen…
        final seen = particles.where((p) => p.currentOpacity > 0.05).toList();
        expect(seen.length, greaterThan(particles.length ~/ 3),
            reason: 'a paused $name is an empty widget');
        // …and it is on the canvas, on its way up from where it starts:
        // some of it has only just set out, some is well on its way.
        final source = seen.map((p) => p.position.dy).reduce(max);
        final top = seen.map((p) => p.position.dy).reduce(min);
        expect(source - top, greaterThan(90));
        for (final p in particles) {
          expect(p.position.dx, inInclusiveRange(-30, _canvas.width + 30));
          expect(p.position.dy, inInclusiveRange(-30, _canvas.height + 30));
          expect(p.age, inInclusiveRange(0, p.lifetime!));
        }
        // They are of every age, as in a stream that has been running.
        final young = particles.where((p) => p.lifetimeProgress < 0.25);
        final old = particles.where((p) => p.lifetimeProgress > 0.5);
        expect(young.length, greaterThan(particles.length ~/ 10));
        expect(old.length, greaterThan(particles.length ~/ 10));

        // It stays like that for as long as it is paused.
        final places = [for (final p in particles) p.position];
        await _run(tester, 0.5);
        expect([for (final p in particles) p.position], places);
        expect(tester.binding.hasScheduledFrame, isFalse);
      });

      testWidgets('$name runs on from there once it is no longer paused',
          (tester) async {
        await tester.pumpWidget(_host(build(paused: true)));
        await tester.pump();
        final engineState = tester.state(find.byType(Particles));
        final particles = _engine(tester).particles;
        final places = [for (final p in particles) p.position];
        final ages = [for (final p in particles) p.age];

        await tester.pumpWidget(_host(build(paused: false)));
        await tester.pump(_frame);
        await tester.pump(_frame);
        expect(tester.state(find.byType(Particles)), same(engineState));
        expect(_engine(tester).particles, same(particles));
        var moved = 0;
        for (var i = 0; i < particles.length; i++) {
          final p = particles[i];
          // (One that has burnt out in these two frames starts again.)
          if (p.age < ages[i]) continue;
          expect((p.position - places[i]).distance, lessThan(25),
              reason: 'nothing jumps when the $name starts to move');
          if (p.position != places[i]) moved++;
        }
        expect(moved, greaterThan(particles.length ~/ 2));

        // A stream like any other from here on.
        await _run(tester, 4);
        expect(tester.takeException(), isNull);
        final seen = particles.where((p) => p.currentOpacity > 0.05);
        expect(seen.length, greaterThan(particles.length ~/ 3));
        for (final p in particles) {
          expect(p.position.dy, inInclusiveRange(-60, _canvas.height + 30));
        }
      });
    }

    testWidgets('with a seed it is the same picture every time',
        (tester) async {
      Future<List<Offset>> picture(int seed) async {
        await tester.pumpWidget(_host(KeyedSubtree(
          key: UniqueKey(),
          child: ParticleEffect.fire(seed: seed, paused: true),
        )));
        await tester.pump();
        return [for (final p in _engine(tester).particles) p.position];
      }

      final a = await picture(5);
      final b = await picture(5);
      final c = await picture(6);
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    testWidgets('one that is running is not disturbed by a pause',
        (tester) async {
      Widget smoke({required bool paused}) =>
          _host(ParticleEffect.smoke(seed: 2, paused: paused));
      await tester.pumpWidget(smoke(paused: false));
      await _run(tester, 2);
      final particles = _engine(tester).particles;
      final places = [for (final p in particles) p.position];
      await tester.pumpWidget(smoke(paused: true));
      await _run(tester, 0.5);
      expect(_engine(tester).particles, same(particles));
      expect([for (final p in particles) p.position], places);
    });
  });

  group('played over the whole screen with a child', () {
    const cover =
        ColoredBox(color: Color(0x22000000), child: SizedBox.expand());

    /// Plays [effect] over a screen with a button on it and taps the
    /// button; then runs [whileItPlays].
    Future<void> playOver(
      WidgetTester tester,
      ParticleEffect effect, {
      Future<void> Function()? whileItPlays,
    }) async {
      var taps = 0;
      late BuildContext context;
      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (c) {
          context = c;
          return Center(
            child:
                TextButton(onPressed: () => taps++, child: const Text('Buy')),
          );
        }),
      ));
      final handle = showParticleEffect(
        context,
        effect,
        duration: const Duration(seconds: 30),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byWidget(cover), findsOneWidget);
      await tester.tap(find.text('Buy'), warnIfMissed: false);
      expect(taps, 1, reason: 'the child of the effect is in the way');
      await whileItPlays?.call();
      handle.dismiss(fade: false);
      await tester.pump();
      expect(find.byType(ParticleEffect), findsNothing);
    }

    testWidgets('a flock that follows the pointer blocks no touch',
        (tester) async {
      await playOver(tester, const ParticleEffect.swarm(seed: 1, child: cover));
    });

    testWidgets('a trail blocks no touch, and still sees the pointer go by',
        (tester) async {
      await playOver(
        tester,
        const ParticleEffect.trail(seed: 1, child: cover),
        whileItPlays: () async {
          final mouse =
              await tester.createGesture(kind: PointerDeviceKind.mouse);
          await mouse.addPointer(location: const Offset(100, 100));
          for (var step = 0; step <= 10; step++) {
            await mouse.moveTo(Offset(100 + step * 30.0, 100));
            await tester.pump(_frame);
          }
          expect(_live(_engine(tester)).length, greaterThan(20));
          await mouse.removePointer();
        },
      );
    });

    testWidgets('in a layout of your own, the child takes its taps as before',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        home: ParticleEffect.swarm(
          seed: 1,
          child: Center(
            child:
                TextButton(onPressed: () => taps++, child: const Text('Buy')),
          ),
        ),
      ));
      await tester.tap(find.text('Buy'));
      expect(taps, 1);
    });
  });

  group('speed and scale', () {
    Matcher refuses(String parameter) => throwsA(isA<AssertionError>().having(
        (e) => e.message, 'message', startsWith('$parameter must be finite')));

    test('are checked by ParticleEffect, under their own names', () {
      for (final bad in [-1.0, double.nan, double.infinity]) {
        expect(() => ParticleEffect.snow(speed: bad), refuses('speed'));
        expect(() => ParticleEffect.warp(speed: bad), refuses('speed'));
        expect(() => ParticleEffect.text(text: 'HI', speed: bad),
            refuses('speed'));
        expect(() => ParticleEffect.snow(scale: bad), refuses('scale'));
        expect(() => ParticleEffect.swarm(scale: bad), refuses('scale'));
        expect(() => ParticleEffect.confetti(scale: bad), refuses('scale'));
      }
    });

    testWidgets('standing still and nothing to see are both allowed',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.snow(speed: 0)));
      await _run(tester, 0.2);
      await tester.pumpWidget(_host(const ParticleEffect.swarm(scale: 0)));
      await _run(tester, 0.2);
      await tester.pumpWidget(_host(const ParticleEffect.warp(speed: 0)));
      await _run(tester, 0.2);
      expect(tester.takeException(), isNull);
    });
  });
}
