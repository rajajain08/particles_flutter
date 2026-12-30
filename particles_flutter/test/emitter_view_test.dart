// A scene with an emitter shows the released front of the list it was given,
// so the list can be edited while the scene runs: entries replaced, added
// and removed.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

const _spout = Offset(200, 150);
const _frame = Duration(milliseconds: 20);

CircularParticle _drop({Offset velocity = Offset.zero, double? lifetime}) =>
    CircularParticle(
      radius: 2,
      color: Colors.white,
      velocity: velocity,
      lifetime: lifetime,
    );

List<Particle> _drops(int count) => [for (var i = 0; i < count; i++) _drop()];

/// One particle every 100 ms from the middle of a 400 x 300 canvas.
const _slow = Emitter(
  startPosition: _spout,
  delay: Duration(milliseconds: 100),
);

Widget _scene(
  List<Particle> particles, {
  Emitter emitter = _slow,
  bool paused = false,
  bool connectDots = false,
  ParticleInteraction? interaction,
  void Function(List<Particle> particles, double dt)? onTick,
  void Function(Particle particle)? onParticleExpired,
  Key? key,
}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: Particles(
          key: key,
          width: 400,
          height: 300,
          particles: particles,
          particleEmitter: emitter,
          paused: paused,
          connectDots: connectDots,
          interaction: interaction,
          onTick: onTick,
          onParticleExpired: onParticleExpired,
        ),
      ),
    );

CustomPaint _canvas(WidgetTester tester) =>
    tester.widget<CustomPaint>(find.descendant(
      of: find.byType(Particles),
      matching: find.byType(CustomPaint),
    ));

/// The list the painter draws.
List<Particle> _shown(WidgetTester tester) =>
    (_canvas(tester).painter! as dynamic).particles as List<Particle>;

/// Records where circles and lines are drawn.
class _Recorder implements Canvas {
  final List<Offset> circles = [];
  int lines = 0;

  @override
  void drawCircle(Offset c, double radius, Paint paint) => circles.add(c);

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) => lines++;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

_Recorder _painted(WidgetTester tester) {
  final paint = _canvas(tester);
  final recorder = _Recorder();
  paint.painter!.paint(recorder, paint.size);
  return recorder;
}

/// Pumps [count] frames of 20 ms: five to a release of [_slow].
Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(_frame);
  }
}

/// Starts [particles] flowing and waits until [released] of them are out.
Future<void> _start(
  WidgetTester tester,
  List<Particle> particles, {
  required int released,
  void Function(List<Particle> particles, double dt)? onTick,
}) async {
  await tester.pumpWidget(_scene(particles, onTick: onTick));
  await tester.pump();
  while (_shown(tester).length < released) {
    await tester.pump(_frame);
  }
  expect(_shown(tester), hasLength(released));
}

/// Written the way a 3.2.0 user had to: overriding `emit` was the only way
/// to decide where and when particles are released.
class _RowEmitter extends Emitter {
  const _RowEmitter() : super(startPosition: Offset.zero);

  static final Particle extra = _drop();

  @override
  Future<void> emit(List<Particle> particles, List<Particle> render) async {
    // Backwards, the first one twice, and one that is not in the list.
    for (var i = particles.length - 1; i >= 0; i--) {
      particles[i].updatePosition = Offset(10.0 + i * 10, 50);
      render.add(particles[i]);
    }
    render
      ..add(particles.first)
      ..add(extra..position = const Offset(300, 200));
  }
}

/// Releases on its own wall-clock timers, as `Emitter.emit` did in 3.2.0.
class _TimerEmitter extends Emitter {
  const _TimerEmitter() : super(startPosition: Offset.zero);

  @override
  Future<void> emit(List<Particle> particles, List<Particle> render) async {
    for (final particle in List.of(particles)) {
      particle.updatePosition = const Offset(20, 20);
      render.add(particle);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }
}

/// Puts a particle of its own on the canvas, then lets the engine release
/// the list as usual.
class _GuestEmitter extends Emitter {
  const _GuestEmitter()
      : super(
          startPosition: _spout,
          delay: const Duration(milliseconds: 100),
        );

  static final Particle guest = _drop();

  @override
  Future<void> emit(List<Particle> particles, List<Particle> render) {
    render.add(guest..position = const Offset(30, 40));
    return super.emit(particles, render);
  }
}

void main() {
  group('what is on the canvas', () {
    testWidgets('is the released front of the list that was passed in',
        (tester) async {
      final particles = _drops(6);
      List<Particle>? ticked;
      await tester.pumpWidget(_scene(
        particles,
        onTick: (list, _) => ticked = list,
      ));
      final shown = _shown(tester);
      expect(shown, hasLength(1), reason: 'the first one is out at once');
      expect(shown.first, same(particles.first));
      await tester.pump();
      expect(ticked, same(shown));

      await _frames(tester, 12);
      expect(shown, hasLength(3));
      expect(_shown(tester), same(shown), reason: 'one list for the scene');
      for (var i = 0; i < 3; i++) {
        expect(shown[i], same(particles[i]));
        expect(particles[i].position, _spout);
      }
      // The rest have not been touched.
      for (var i = 3; i < 6; i++) {
        expect(particles[i].position, Offset.zero);
      }
      expect(_painted(tester).circles, [_spout, _spout, _spout]);

      await _frames(tester, 20);
      expect(shown, hasLength(6));
      expect(shown, orderedEquals(particles));
      expect(ticked, hasLength(6));
    });

    testWidgets('is all connectDots and the pointer get to see',
        (tester) async {
      final particles = _drops(5);
      await tester.pumpWidget(_scene(
        particles,
        connectDots: true,
        interaction:
            const ParticleInteraction(awayRadius: 60, onTapAnimation: false),
      ));
      await _frames(tester, 12);
      expect(_shown(tester), hasLength(3));
      // Three dots on one spot: three pairs. The two waiting at (0, 0)
      // would make a fourth.
      expect(_painted(tester).lines, 3);

      // A tap next to the waiting particles moves nothing.
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      expect(particles[3].position, Offset.zero);
      expect(particles[4].position, Offset.zero);
      // A tap next to the released ones pushes them.
      await tester.tapAt(_spout + const Offset(10, 0));
      await tester.pump();
      for (var i = 0; i < 3; i++) {
        expect(particles[i].position.dx, closeTo(_spout.dx - 50, 1e-9));
      }
    });
  });

  group('replacing an entry', () {
    testWidgets('shows the new particle on the next frame, where it is',
        (tester) async {
      final particles = _drops(5);
      await _start(tester, particles, released: 5);
      final old = particles[1];
      final fresh = _drop(velocity: const Offset(50, 0))
        ..position = const Offset(40, 60);
      particles[1] = fresh;
      await tester.pump(_frame);
      final shown = _shown(tester);
      expect(shown, hasLength(5));
      expect(shown[1], same(fresh));
      expect(shown, isNot(contains(old)));
      // It is simulated from where the caller put it...
      expect(fresh.position.dx, closeTo(41, 1e-9));
      expect(fresh.position.dy, 60);
      expect(_painted(tester).circles, contains(fresh.position));
      // ...and the old one is left alone.
      old.position = const Offset(7, 7);
      await _frames(tester, 5);
      expect(old.position, const Offset(7, 7));
      expect(fresh.position.dx, closeTo(46, 1e-9));
    });

    testWidgets('while the emitter is still releasing keeps everyone in turn',
        (tester) async {
      final particles = _drops(6);
      await _start(tester, particles, released: 3);
      // One on the canvas, the newest on the canvas, and one still waiting.
      final early = _drop()..position = const Offset(11, 11);
      final newest = _drop()..position = const Offset(22, 22);
      final waiting = _drop()..position = const Offset(33, 33);
      particles[0] = early;
      particles[2] = newest;
      particles[4] = waiting;
      await tester.pump(_frame);
      final shown = _shown(tester);
      expect(shown, hasLength(3), reason: 'nothing was released early');
      expect(shown, orderedEquals([early, particles[1], newest]));
      // The ones on the canvas stay where the caller put them...
      expect(early.position, const Offset(11, 11));
      expect(newest.position, const Offset(22, 22));
      expect(waiting.position, const Offset(33, 33));
      // ...and the one that was waiting comes out of the emitter in turn.
      await _frames(tester, 12);
      expect(shown, hasLength(5));
      expect(shown[4], same(waiting));
      expect(waiting.position, _spout);
      expect(newest.position, const Offset(22, 22));
    });

    testWidgets('all at once keeps the scene going', (tester) async {
      for (final released in [3, 6]) {
        final particles = _drops(6);
        await tester.pumpWidget(_scene(particles, key: UniqueKey()));
        await tester.pump();
        while (_shown(tester).length < released) {
          await tester.pump(_frame);
        }
        final copies = [
          for (final old in particles)
            _drop(velocity: const Offset(0, 10))..position = old.position,
        ];
        for (var i = 0; i < particles.length; i++) {
          particles[i] = copies[i];
        }
        await tester.pump(_frame);
        final shown = _shown(tester);
        expect(shown, hasLength(released));
        expect(shown, orderedEquals(copies.take(released)));
        // They carry on from where the old ones were, with their own
        // velocity; nothing is sent back through the emitter.
        for (var i = 0; i < released; i++) {
          expect(copies[i].position.dx, _spout.dx);
          expect(copies[i].position.dy, closeTo(_spout.dy + 0.2, 1e-9));
        }
        await _frames(tester, 30);
        expect(shown, hasLength(6));
        expect(shown, orderedEquals(copies));
      }
    });

    testWidgets('from onParticleExpired swaps a particle as it dies',
        (tester) async {
      final particles = <Particle>[
        for (var i = 0; i < 3; i++) _drop(lifetime: 0.3),
      ];
      final swapped = <Particle>[];
      await tester.pumpWidget(_scene(
        particles,
        emitter: const Emitter(startPosition: _spout),
        onParticleExpired: (old) {
          final fresh = _drop(lifetime: 0.3)..position = const Offset(50, 50);
          particles[particles.indexOf(old)] = fresh;
          swapped.add(fresh);
        },
      ));
      await tester.pump();
      await _frames(tester, 20);
      expect(swapped, isNotEmpty);
      final shown = _shown(tester);
      expect(shown, hasLength(3));
      expect(shown, orderedEquals(particles));
      expect(swapped.where(shown.contains), hasLength(3),
          reason: 'the newest three are the ones on the canvas');
      expect(tester.takeException(), isNull);
    });
  });

  group('adding entries', () {
    testWidgets('behind a finished emitter: it releases them in turn',
        (tester) async {
      final particles = _drops(2);
      await _start(tester, particles, released: 2);
      await _frames(tester, 50);
      final late = [_drop(), _drop()];
      particles.addAll(late);
      await tester.pump(_frame);
      final shown = _shown(tester);
      expect(shown, hasLength(2), reason: 'not on the canvas unreleased');
      expect(late.first.position, Offset.zero);
      await _frames(tester, 5);
      expect(shown, hasLength(3));
      expect(shown.last, same(late.first));
      expect(late.first.position, _spout);
      await _frames(tester, 5);
      expect(shown, hasLength(4));
      expect(shown, orderedEquals(particles));
      expect(late.last.position, _spout);
    });

    testWidgets('while it is releasing: they join the back of the queue',
        (tester) async {
      final particles = _drops(4);
      await _start(tester, particles, released: 2);
      final late = _drop();
      particles.add(late);
      await _frames(tester, 6);
      final shown = _shown(tester);
      expect(shown, hasLength(3));
      expect(shown, isNot(contains(late)));
      await _frames(tester, 10);
      expect(shown, hasLength(5));
      expect(shown.last, same(late));
    });

    testWidgets('at the front: on the canvas as they are', (tester) async {
      final particles = _drops(5);
      await _start(tester, particles, released: 2);
      final queueJumper = _drop()..position = const Offset(60, 70);
      particles.insert(0, queueJumper);
      await tester.pump(_frame);
      final shown = _shown(tester);
      expect(shown, hasLength(3));
      expect(shown.first, same(queueJumper));
      expect(queueJumper.position, const Offset(60, 70));
      // The ones that were waiting still are.
      expect(particles[3].position, Offset.zero);
      await _frames(tester, 20);
      expect(shown, orderedEquals(particles));
    });
  });

  group('removing entries', () {
    testWidgets('one that is on the canvas: gone, and nobody jumps the queue',
        (tester) async {
      final particles = _drops(6);
      await _start(tester, particles, released: 3);
      final waiting = particles[3];
      final removed = particles.removeAt(0);
      await tester.pump(_frame);
      final shown = _shown(tester);
      expect(shown, hasLength(2));
      expect(shown, isNot(contains(removed)));
      expect(shown, isNot(contains(waiting)));
      expect(waiting.position, Offset.zero, reason: 'still waiting');
      expect(_painted(tester).circles, hasLength(2));
      // Its turn comes when it would have come anyway.
      await _frames(tester, 5);
      expect(shown, hasLength(3));
      expect(shown.last, same(waiting));
      expect(waiting.position, _spout);
      await _frames(tester, 20);
      expect(shown, orderedEquals(particles));
      expect(shown, hasLength(5));
    });

    testWidgets('the newest one on the canvas', (tester) async {
      final particles = _drops(6);
      await _start(tester, particles, released: 3);
      final waiting = particles[3];
      particles.removeAt(2);
      await tester.pump(_frame);
      final shown = _shown(tester);
      expect(shown, orderedEquals([particles[0], particles[1]]));
      expect(waiting.position, Offset.zero);
    });

    testWidgets('the newest one, with another added in the same breath',
        (tester) async {
      final particles = _drops(6);
      await _start(tester, particles, released: 3);
      final waiting = particles[3];
      final fresh = _drop();
      particles
        ..removeAt(2)
        ..add(fresh);
      await tester.pump(_frame);
      final shown = _shown(tester);
      // The list is as long as it was, but the canvas is one short: the
      // particle that slid into the freed slot is still waiting.
      expect(shown, orderedEquals([particles[0], particles[1]]));
      expect(waiting.position, Offset.zero);
      await _frames(tester, 30);
      expect(shown, orderedEquals(particles));
      expect(shown.last, same(fresh));
      expect(fresh.position, _spout);
    });

    testWidgets('one that is still waiting: it never appears', (tester) async {
      final particles = _drops(5);
      await _start(tester, particles, released: 2);
      final skipped = particles.removeAt(3);
      await _frames(tester, 30);
      final shown = _shown(tester);
      expect(shown, hasLength(4));
      expect(shown, orderedEquals(particles));
      expect(skipped.position, Offset.zero);
    });

    testWidgets('a range across the boundary', (tester) async {
      final particles = _drops(8);
      await _start(tester, particles, released: 4);
      final kept = [particles[0], particles[1]];
      final stillWaiting = [particles[6], particles[7]];
      // The last two released and the first two waiting.
      particles.removeRange(2, 6);
      await tester.pump(_frame);
      final shown = _shown(tester);
      expect(shown, orderedEquals(kept));
      expect(stillWaiting.every((p) => p.position == Offset.zero), isTrue);
      await _frames(tester, 12);
      expect(shown, orderedEquals([...kept, ...stillWaiting]));
      expect(stillWaiting.every((p) => p.position == _spout), isTrue);
    });

    testWidgets('every other one', (tester) async {
      final particles = _drops(10);
      await _start(tester, particles, released: 5);
      final all = List.of(particles);
      var index = 0;
      particles.removeWhere((_) => (index++).isOdd);
      await tester.pump(_frame);
      final shown = _shown(tester);
      // Of the five released, 0, 2 and 4 are left.
      expect(shown, orderedEquals([all[0], all[2], all[4]]));
      expect(all[6].position, Offset.zero);
      await _frames(tester, 12);
      expect(shown, orderedEquals([all[0], all[2], all[4], all[6], all[8]]));
    });

    testWidgets('from the end, and all of them', (tester) async {
      final particles = _drops(6);
      await _start(tester, particles, released: 4);
      // The two that were waiting, and one from the canvas.
      particles.length = 3;
      await tester.pump(_frame);
      final shown = _shown(tester);
      expect(shown, hasLength(3));
      expect(_painted(tester).circles, hasLength(3));
      particles.removeLast();
      await tester.pump(_frame);
      expect(shown, hasLength(2));

      particles.clear();
      await tester.pump(_frame);
      expect(shown, isEmpty);
      expect(_painted(tester).circles, isEmpty);

      // An emptied scene starts again with whatever is added.
      final again = _drops(2);
      particles.addAll(again);
      await _frames(tester, 6);
      expect(shown, hasLength(1));
      expect(again.first.position, _spout);
      await _frames(tester, 7);
      expect(shown, orderedEquals(again));
      expect(tester.takeException(), isNull);
    });

    testWidgets('and adding in the same breath', (tester) async {
      final particles = _drops(4);
      await _start(tester, particles, released: 4);
      // A pool that drops its oldest particle for every new one.
      final fresh = _drop();
      particles
        ..removeAt(0)
        ..add(fresh);
      await tester.pump(_frame);
      final shown = _shown(tester);
      expect(shown, hasLength(3));
      expect(shown, isNot(contains(fresh)));
      await _frames(tester, 6);
      expect(shown, hasLength(4));
      expect(shown.last, same(fresh));
      expect(fresh.position, _spout);
    });

    testWidgets('between a tick and the paint never shows a waiting particle',
        (tester) async {
      final particles = _drops(6);
      await _start(tester, particles, released: 3);
      // No frame in between: the painter is asked straight away.
      particles.removeAt(1);
      expect(_painted(tester).circles, [_spout, _spout]);
      expect(_shown(tester), hasLength(2));
      particles.length = 1;
      expect(_painted(tester).circles, [_spout]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('in a paused scene', (tester) async {
      final particles = _drops(6);
      await _start(tester, particles, released: 3);
      await tester.pumpWidget(_scene(particles, paused: true));
      await tester.pump(_frame);
      particles.removeAt(0);
      final replacement = _drop()..position = const Offset(90, 90);
      particles[0] = replacement;
      // Anything that repaints it shows the list as it is now.
      expect(_painted(tester).circles, [const Offset(90, 90), _spout]);
      await _frames(tester, 20);
      expect(_shown(tester), hasLength(2), reason: 'paused: nothing released');
      // Running again, the emitter carries on with the ones that waited.
      await tester.pumpWidget(_scene(particles));
      await _frames(tester, 20);
      expect(_shown(tester), orderedEquals(particles));
    });
  });

  group('recycling', () {
    testWidgets('sends every entry of the list back, replaced ones included',
        (tester) async {
      final particles = <Particle>[
        for (var i = 0; i < 3; i++) _drop(velocity: const Offset(0, -900)),
      ];
      await tester.pumpWidget(_scene(
        particles,
        emitter: const Emitter(
          startPosition: _spout,
          delay: Duration(milliseconds: 100),
          recycles: true,
        ),
      ));
      await _frames(tester, 20);
      final replacement = _drop(velocity: const Offset(0, -900))
        ..position = const Offset(100, 100);
      particles[1] = replacement;
      final seen = <Offset>{};
      var comebacks = 0;
      for (var i = 0; i < 40; i++) {
        final before = replacement.position.dy;
        await tester.pump(_frame);
        seen.add(replacement.position);
        if (replacement.position.dy > before) comebacks++;
      }
      // It flew off the top from where it was put, and came back out of
      // the emitter like the others.
      expect(comebacks, greaterThan(2));
      expect(seen, contains(_spout));
      final shown = _shown(tester);
      expect(shown, orderedEquals(particles));
      for (final p in shown) {
        expect(p.position.dy, inInclusiveRange(-30, 150));
        expect(p.position.dx, anyOf(200, 100));
      }
    });

    testWidgets('an emitter beyond the edge sends its particles in',
        (tester) async {
      // Released 10 to 20 px above the canvas, falling.
      final particles = <Particle>[
        for (var i = 0; i < 4; i++) _drop(velocity: const Offset(0, 150)),
      ];
      await tester.pumpWidget(_scene(
        particles,
        emitter: Emitter.area(
          area: (size) => Rect.fromLTWH(0, -20, size.width, 10),
          recycles: true,
        ),
      ));
      await tester.pump();
      var lowest = double.negativeInfinity;
      var returns = 0;
      for (var i = 0; i < 300; i++) {
        final before = particles.first.position.dy;
        await tester.pump(_frame);
        if (particles.first.position.dy < before) returns++;
        for (final p in particles) {
          if (p.position.dy > lowest) lowest = p.position.dy;
        }
      }
      // They cross the whole canvas, leave at the bottom and start again
      // above the top.
      expect(lowest, greaterThan(300));
      expect(lowest, lessThan(312));
      expect(returns, inInclusiveRange(2, 3));
    });

    testWidgets(
        'a particle leaving on the side it was released from is '
        'still recycled', (tester) async {
      final particle = _drop(velocity: const Offset(0, -150));
      await tester.pumpWidget(_scene(
        [particle],
        emitter: Emitter.area(
          area: (size) => Rect.fromLTWH(0, -20, size.width, 10),
          recycles: true,
        ),
      ));
      await _frames(tester, 30);
      // Heading away from the canvas: sent back every frame, as before.
      expect(particle.position.dy, inInclusiveRange(-23.1, -10));
    });
  });

  group('the list handed to onTick', () {
    testWidgets('writes through to the caller\'s list', (tester) async {
      final particles = _drops(6);
      late List<Particle> live;
      await _start(tester, particles,
          released: 3, onTick: (list, _) => live = list);
      expect(live, isNot(same(particles)));
      expect(live, hasLength(3));

      // Replace.
      final swapped = _drop()..position = const Offset(5, 5);
      live[1] = swapped;
      expect(particles[1], same(swapped));
      expect(live[1], same(swapped));

      // Remove.
      final first = live.first;
      expect(live.remove(first), isTrue);
      expect(particles, isNot(contains(first)));
      expect(particles, hasLength(5));
      expect(live, hasLength(2));
      final second = live.last;
      expect(live.removeLast(), same(second));
      expect(particles, isNot(contains(second)));
      expect(live, hasLength(1));
      expect(particles, hasLength(4));

      // Add: on the canvas at once, ahead of the three still waiting.
      final added = _drop()..position = const Offset(9, 9);
      live.add(added);
      expect(live, orderedEquals([swapped, added]));
      expect(particles.indexOf(added), 1);
      expect(particles, hasLength(5));
      final inserted = _drop()..position = const Offset(8, 8);
      live.insert(0, inserted);
      expect(live, orderedEquals([inserted, swapped, added]));
      expect(particles.take(3), orderedEquals([inserted, swapped, added]));

      await tester.pump(_frame);
      expect(_shown(tester), orderedEquals([inserted, swapped, added]));
      expect(added.position, const Offset(9, 9), reason: 'not re-released');
      // The emitter carries on behind them.
      await _frames(tester, 20);
      expect(_shown(tester), orderedEquals(particles));
      expect(_shown(tester), hasLength(6));

      // The usual list operations work.
      expect(live.indexOf(added), 2);
      expect(live.contains(inserted), isTrue);
      expect(live.map((p) => p.position.dx).length, 6);
      live.removeWhere((p) => p == inserted || p == added);
      expect(live, hasLength(4));
      expect(particles, hasLength(4));
      live.clear();
      expect(particles, isEmpty);
      await tester.pump(_frame);
      expect(_shown(tester), isEmpty);
      // It cannot be grown blindly, though.
      expect(() => live.length = 3, throwsUnsupportedError);
      expect(tester.takeException(), isNull);
    });

    testWidgets('can be edited from inside onTick, frame after frame',
        (tester) async {
      final particles = _drops(8);
      var frame = 0;
      await tester.pumpWidget(_scene(
        particles,
        onTick: (list, _) {
          frame++;
          // Drop the oldest now and then; put a new one on the canvas.
          if (frame % 7 == 0 && list.isNotEmpty) list.removeAt(0);
          if (frame % 11 == 0) {
            list.add(_drop()..position = const Offset(1, 1));
          }
        },
      ));
      for (var i = 0; i < 200; i++) {
        await tester.pump(_frame);
        final shown = _shown(tester);
        expect(shown.length, lessThanOrEqualTo(particles.length));
        for (var k = 0; k < shown.length; k++) {
          expect(shown[k], same(particles[k]));
        }
        expect(_painted(tester).circles, hasLength(shown.length));
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('an Emitter subclass with its own emit()', () {
    testWidgets('fills the canvas itself, exactly as it always did',
        (tester) async {
      final particles = _drops(4);
      List<Particle>? ticked;
      await tester.pumpWidget(_scene(
        particles,
        emitter: const _RowEmitter(),
        onTick: (list, _) => ticked = list,
      ));
      await tester.pump(_frame);
      final shown = _shown(tester);
      // What emit() added, in the order it added it.
      expect(shown, [
        particles[3],
        particles[2],
        particles[1],
        particles[0],
        particles[0],
        _RowEmitter.extra,
      ]);
      expect(ticked, same(shown));
      expect(particles.map((p) => p.position.dx), [10, 20, 30, 40]);
      expect(_painted(tester).circles, hasLength(6));

      // The canvas is emit()'s own list here: the list that was passed in
      // is only where it took the particles from.
      final ignored = _drop()..position = const Offset(77, 77);
      particles[0] = ignored;
      particles.removeLast();
      await tester.pump(_frame);
      expect(shown, hasLength(6));
      expect(shown, isNot(contains(ignored)));
    });

    testWidgets('may release on its own timers', (tester) async {
      final particles = _drops(4);
      await tester.pumpWidget(_scene(
        particles,
        emitter: const _TimerEmitter(),
      ));
      final shown = _shown(tester);
      expect(shown, hasLength(1));
      await tester.pump(const Duration(milliseconds: 250));
      expect(shown, hasLength(3));
      await tester.pump(const Duration(milliseconds: 250));
      expect(shown, orderedEquals(particles));
      expect(
          particles.every((p) => p.position == const Offset(20, 20)), isTrue);
    });

    testWidgets('may add its own and leave the releasing to the engine',
        (tester) async {
      final particles = _drops(3);
      await tester.pumpWidget(_scene(
        particles,
        emitter: const _GuestEmitter(),
      ));
      await tester.pump(_frame);
      final shown = _shown(tester);
      expect(shown, orderedEquals([particles[0], _GuestEmitter.guest]));
      expect(_painted(tester).circles, [_spout, const Offset(30, 40)]);
      await _frames(tester, 12);
      expect(
        shown,
        orderedEquals([...particles, _GuestEmitter.guest]),
        reason: 'the released front of the list, then the guest',
      );
      // The list is still live.
      final swapped = _drop()..position = const Offset(60, 60);
      particles[1] = swapped;
      particles.removeAt(0);
      await tester.pump(_frame);
      expect(
          shown, orderedEquals([swapped, particles[1], _GuestEmitter.guest]));
    });

    test('emit() called by hand still releases everything', () async {
      final particles = _drops(4);
      final render = <Particle>[];
      await const Emitter(startPosition: Offset(7, 9), clusterSize: 2)
          .emit(particles, render);
      expect(render, orderedEquals(particles));
      expect(render.every((p) => p.position == const Offset(7, 9)), isTrue);
    });
  });

  group('edits that move particles about', () {
    Future<List<Particle>> released(WidgetTester tester, int count) async {
      final particles = _drops(count);
      await tester.pumpWidget(_scene(particles, key: UniqueKey()));
      await tester.pump();
      while (_shown(tester).length < count) {
        await tester.pump(_frame);
      }
      return particles;
    }

    testWidgets('a reordered list keeps every particle on the canvas',
        (tester) async {
      for (final edit in <void Function(List<Particle>)>[
        // Swap-remove: the last one into the hole.
        (list) {
          list[2] = list.last;
          list.removeLast();
        },
        (list) {
          final first = list[1];
          list[1] = list[9];
          list[9] = first;
        },
        (list) => list.sort((a, b) => b.hashCode.compareTo(a.hashCode)),
        (list) => list.insert(0, list.removeLast()),
        (list) => list.shuffle(Random(3)),
      ]) {
        final particles = await released(tester, 10);
        final places = {for (final p in particles) p: p.position};
        edit(particles);
        await tester.pump(_frame);
        final shown = _shown(tester);
        expect(shown, hasLength(particles.length));
        expect(shown, orderedEquals(particles));
        // Nothing went back through the emitter.
        for (final p in particles) {
          expect((p.position - places[p]!).distance, lessThan(5));
        }
      }
    });

    testWidgets('one taken off the end and another put on waits its turn',
        (tester) async {
      final particles = await released(tester, 10);
      final fresh = _drop();
      particles
        ..removeLast()
        ..add(fresh);
      await tester.pump(_frame);
      // Out of the emitter, like anything else that is added: never at the
      // corner of the canvas where an unplaced particle would be.
      await _frames(tester, 12);
      expect(_shown(tester), contains(fresh));
      expect(fresh.position.dx, _spout.dx);
      expect(fresh.position.dy, greaterThanOrEqualTo(_spout.dy));
    });

    testWidgets('a list emptied and filled again starts at the emitter',
        (tester) async {
      final particles = await released(tester, 5);
      final fresh = [for (var i = 0; i < 5; i++) _drop()];
      particles
        ..clear()
        ..addAll(fresh);
      await _frames(tester, 30);
      expect(_shown(tester), orderedEquals(fresh));
      for (final p in fresh) {
        expect(p.position.dx, _spout.dx, reason: 'not at the corner');
        expect(p.position.dy, greaterThanOrEqualTo(_spout.dy));
      }
    });
  });
}
