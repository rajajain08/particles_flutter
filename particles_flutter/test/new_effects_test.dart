// ParticleEffect.swarm, .bokeh, .smoke, .warp and .trail, fireworks with
// rockets, and confetti shapes that are compared by what they draw.
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

const _canvas = Size(400, 300);

Widget _host(Widget effect, {Size size = _canvas}) => MaterialApp(
      home: Center(
        child: SizedBox(width: size.width, height: size.height, child: effect),
      ),
    );

Particles _engine(WidgetTester tester) =>
    tester.widget<Particles>(find.byType(Particles));

Future<void> _run(WidgetTester tester, double seconds) async {
  final ticks = (seconds * 60).round();
  for (var i = 0; i < ticks; i++) {
    await tester.pump(const Duration(microseconds: 16667));
  }
}

List<Particle> _live(Particles engine) => engine.burstEmitters
    .expand((e) => e.particles)
    .where((p) => !p.isExpired)
    .toList();

/// 1 when every particle flies the same way, near 0 when they fly every
/// which way.
double _order(List<Particle> birds) {
  var x = 0.0, y = 0.0;
  for (final bird in birds) {
    final v = bird.currentVelocity;
    x += v.dx / v.distance;
    y += v.dy / v.distance;
  }
  return sqrt(x * x + y * y) / birds.length;
}

/// The rockets of a fireworks show: the emitters that launch one trailed
/// particle at a time.
List<Particle> _rockets(Particles engine) => [
      for (final emitter in engine.burstEmitters)
        if (emitter.particleCount == 1 && emitter.enableTrails)
          ...emitter.particles.where((p) => !p.isExpired),
    ];

/// Everything else a show has in the air: sparks and flashes.
List<Particle> _shells(Particles engine) => [
      for (final emitter in engine.burstEmitters)
        if (!(emitter.particleCount == 1 && emitter.enableTrails))
          ...emitter.particles.where((p) => !p.isExpired),
    ];

void main() {
  group('ParticleEffect.swarm', () {
    testWidgets('darts that face the way they fly, within the speed limits',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.swarm(seed: 1)));
      final engine = _engine(tester);
      expect(engine.boundType, BoundType.wrapAround);
      final birds = engine.particles;
      expect(birds.length, greaterThan(40));
      expect(
          birds.every((b) => b is PathParticle && b.alignToVelocity), isTrue);
      for (var second = 0; second < 6; second++) {
        await _run(tester, 1);
        for (final bird in birds) {
          final v = bird.currentVelocity;
          expect(v.distance, inInclusiveRange(69.9, 135.1));
          // They wrap around the edges and never leave.
          expect(bird.position.dx, inInclusiveRange(0, 400));
          expect(bird.position.dy, inInclusiveRange(0, 300));
        }
        // The tip of the dart points along its velocity (as of the move
        // the engine has just made; the flock steers after it).
        await tester.pump(const Duration(microseconds: 16667));
        var facing = 0;
        for (final bird in birds) {
          final v = bird.currentVelocity;
          final heading = atan2(v.dy, v.dx) + pi / 2;
          final off = (bird.rotation - heading + pi) % (2 * pi) - pi;
          if (off.abs() < 0.2) facing++;
        }
        expect(facing / birds.length, greaterThan(0.95));
      }
    });

    testWidgets('they flock: flying every which way, they come to agree',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.swarm(seed: 2)));
      final birds = _engine(tester).particles;
      await tester.pump(const Duration(microseconds: 16667));
      final before = _order(birds);
      expect(before, lessThan(0.25));

      // Neighbours agree: a bird flies much the same way as the birds
      // next to it, long before the whole sky does.
      double agreement() {
        var total = 0.0, pairs = 0;
        for (final a in birds) {
          for (final b in birds) {
            if (identical(a, b)) continue;
            if ((a.position - b.position).distance > 40) continue;
            final va = a.currentVelocity, vb = b.currentVelocity;
            total +=
                (va.dx * vb.dx + va.dy * vb.dy) / (va.distance * vb.distance);
            pairs++;
          }
        }
        return pairs == 0 ? 0 : total / pairs;
      }

      final start = agreement();
      var best = before;
      for (var second = 0; second < 12; second++) {
        await _run(tester, 1);
        best = max(best, _order(birds));
      }
      expect(agreement(), greaterThan(0.7));
      expect(agreement(), greaterThan(start + 0.4));
      expect(best, greaterThan(before + 0.3));
    });

    testWidgets('the flock parts around the pointer, and only watches it',
        (tester) async {
      var taps = 0;
      Widget sky({required bool interactive}) => MaterialApp(
            home: Stack(children: [
              Center(
                child: ElevatedButton(
                    onPressed: () => taps++, child: const Text('under')),
              ),
              Positioned.fill(
                child: ParticleEffect.swarm(
                    seed: 3, count: 160, interactive: interactive),
              ),
            ]),
          );

      // How many birds are near the middle, on average, with the mouse
      // resting there.
      Future<double> visitors({required bool interactive}) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(sky(interactive: interactive));
        final middle = tester.getCenter(find.byType(ParticleEffect));
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: middle + const Offset(300, 0));
        await mouse.moveTo(middle);
        await _run(tester, 1.5);
        final birds = _engine(tester).particles;
        var total = 0;
        for (var frame = 0; frame < 300; frame++) {
          await tester.pump(const Duration(microseconds: 16667));
          total +=
              birds.where((b) => (b.position - middle).distance < 60).length;
        }
        await mouse.removePointer();
        return total / 300;
      }

      final wary = await visitors(interactive: true);
      final bold = await visitors(interactive: false);
      expect(bold, greaterThan(1.5), reason: 'they fly through the middle');
      expect(wary, lessThan(bold / 5), reason: 'they fly around the mouse');

      await tester.pumpWidget(sky(interactive: true));
      await tester.tap(find.text('under'));
      expect(taps, 1);
    });

    testWidgets('a new count keeps the birds that are flying where they are',
        (tester) async {
      await tester
          .pumpWidget(_host(const ParticleEffect.swarm(seed: 4, count: 40)));
      await _run(tester, 2);
      final list = _engine(tester).particles;
      final engineState = tester.state(find.byType(Particles));
      final places = [for (final bird in list) bird.position];
      await tester
          .pumpWidget(_host(const ParticleEffect.swarm(seed: 4, count: 90)));
      expect(tester.state(find.byType(Particles)), same(engineState));
      expect(_engine(tester).particles, same(list));
      expect(list, hasLength(90));
      for (var i = 0; i < 40; i++) {
        expect(list[i].position, places[i]);
      }
      await _run(tester, 2);
      for (final bird in list) {
        expect(bird.currentVelocity.distance, inInclusiveRange(69.9, 135.1));
      }
    });
  });

  group('ParticleEffect.bokeh', () {
    testWidgets('large soft lights, added together, drifting slowly',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.bokeh(seed: 1)));
      final engine = _engine(tester);
      expect(engine.blendMode, BlendMode.plus);
      final lights = engine.particles.cast<CircularParticle>();
      expect(lights.length, inInclusiveRange(12, 80));
      expect(lights.every((l) => l.isSoft), isTrue);
      // Big enough to be lights out of focus, not dots.
      expect(lights.map((l) => l.radius).reduce(max), greaterThan(30));
      expect(lights.map((l) => l.radius).reduce(min), greaterThan(6));
      await _run(tester, 3);
      for (final light in lights) {
        expect(light.currentVelocity.distance, lessThan(20));
      }
    });

    testWidgets('their brightness changes, gently', (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.bokeh(seed: 2)));
      final lights = _engine(tester).particles.cast<CircularParticle>();
      await _run(tester, 1);
      // Whether any of the light at [at] can be seen in the widget.
      bool inSight(CircularParticle light, Offset at) =>
          (Offset.zero & _canvas).inflate(light.radius).contains(at);
      final lowest = List.filled(lights.length, 2.0);
      final highest = List.filled(lights.length, 0.0);
      final last = [for (final light in lights) light.currentOpacity];
      final places = [for (final light in lights) light.position];
      var biggestStep = 0.0, moved = 0;
      for (var frame = 0; frame < 900; frame++) {
        await tester.pump(const Duration(microseconds: 16667));
        for (var i = 0; i < lights.length; i++) {
          final now = lights[i].currentOpacity;
          expect(now, inInclusiveRange(0, 1));
          if ((lights[i].position - places[i]).distance > 30) {
            // It has been given a new place: it is unseen there, and it
            // had gone out (or drifted out of the widget) where it was.
            moved++;
            expect(now, 0);
            if (inSight(lights[i], places[i])) {
              expect(last[i], lessThan(0.02));
            }
          } else {
            biggestStep = max(biggestStep, (now - last[i]).abs());
          }
          last[i] = now;
          places[i] = lights[i].position;
          lowest[i] = min(lowest[i], now);
          highest[i] = max(highest[i], now);
        }
      }
      // Never a flicker or a pop from one frame to the next…
      expect(biggestStep, lessThan(0.02));
      expect(moved, greaterThan(5), reason: 'lights turn up in new places');
      // …but over fifteen seconds every light has brightened and dimmed.
      for (var i = 0; i < lights.length; i++) {
        expect(highest[i] - lowest[i], greaterThan(0.08));
      }
    });

    testWidgets('lights left outside when the widget shrinks come back in',
        (tester) async {
      tester.view.physicalSize = const Size(1000, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host(
        const ParticleEffect.bokeh(seed: 3),
        size: const Size(900, 700),
      ));
      await _run(tester, 2);
      expect(_engine(tester).clipBehavior, Clip.hardEdge);
      await tester.pumpWidget(_host(
        const ParticleEffect.bokeh(seed: 3),
        size: const Size(160, 120),
      ));
      await _run(tester, 1);
      final lights = _engine(tester).particles.cast<CircularParticle>();
      expect(lights, isNotEmpty);
      for (final light in lights) {
        final reach =
            (light.radius + 2.5 * light.glowSigma) * light.currentScale + 8;
        expect(light.position.dx, inInclusiveRange(-reach, 160 + reach));
        expect(light.position.dy, inInclusiveRange(-reach, 120 + reach));
      }
    });
  });

  group('ParticleEffect.smoke', () {
    testWidgets('puffs rise from the bottom edge, spread and fade',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.smoke(seed: 1)));
      final engine = _engine(tester);
      expect(engine.blendMode, BlendMode.srcOver,
          reason: 'not painted as light');
      expect(engine.clipBehavior, Clip.hardEdge);
      await _run(tester, 6);
      final puffs = engine.particles.cast<CircularParticle>();
      expect(puffs.length, greaterThan(60));
      expect(puffs.every((p) => p.isSoft), isTrue);

      // Follow each puff through one life: from the bottom, up.
      final born = <Particle, Offset>{};
      final peak = <Particle, double>{};
      var checked = 0;
      final ages = {for (final p in puffs) p: p.age};
      final widths = {for (final p in puffs) p: p.currentScale};
      for (var frame = 0; frame < 360; frame++) {
        await tester.pump(const Duration(microseconds: 16667));
        for (final puff in puffs) {
          if (puff.age < ages[puff]!) {
            // It has just started again at the source.
            born[puff] = puff.position;
            peak[puff] = 0;
            expect(puff.position.dy, greaterThan(280));
            expect(puff.position.dx, inInclusiveRange(-6, 406));
          } else if (born.containsKey(puff)) {
            peak[puff] = max(peak[puff]!, puff.currentOpacity);
            if (puff.lifetimeProgress > 0.9) {
              // Near the end of its life it is high up, wide and faint.
              expect(puff.position.dy, lessThan(born[puff]!.dy - 100));
              expect(puff.currentScale, greaterThan(2));
              expect(puff.currentOpacity, lessThan(peak[puff]! * 0.1));
              expect(peak[puff], greaterThan(0.3));
              checked++;
              born.remove(puff);
            }
          }
          if (puff.age > ages[puff]! && ages[puff]! > 0.1) {
            // It never shrinks while it lives.
            expect(puff.currentScale, greaterThanOrEqualTo(widths[puff]!));
          }
          ages[puff] = puff.age;
          widths[puff] = puff.currentScale;
        }
      }
      expect(checked, greaterThan(20));

      // At any moment the smoke is thick at the bottom and thin at the top.
      double density(bool Function(Particle) where) => puffs
          .where(where)
          .fold(0.0, (sum, p) => sum + p.currentOpacity * p.color.a);
      final low = density((p) => p.position.dy > 200);
      final high = density((p) => p.position.dy < 100);
      expect(low, greaterThan(high * 3));
      expect(high, greaterThan(0));
    });

    testWidgets('it leans with the wind, and comes from the origin',
        (tester) async {
      Future<(double, Rect)> drift(Widget smoke) async {
        await tester.pumpWidget(_host(KeyedSubtree(
          key: UniqueKey(),
          child: smoke,
        )));
        await _run(tester, 6);
        final puffs = _engine(tester).particles;
        final sources = <Offset>[];
        final ages = {for (final p in puffs) p: p.age};
        for (var frame = 0; frame < 240; frame++) {
          await tester.pump(const Duration(microseconds: 16667));
          for (final puff in puffs) {
            if (puff.age < ages[puff]!) sources.add(puff.position);
            ages[puff] = puff.age;
          }
        }
        final sideways =
            puffs.map((p) => p.currentVelocity.dx).reduce((a, b) => a + b) /
                puffs.length;
        var where = Rect.fromPoints(sources.first, sources.first);
        for (final source in sources) {
          where = where.expandToInclude(Rect.fromPoints(source, source));
        }
        return (sideways, where);
      }

      final (right, bed) = await drift(const ParticleEffect.smoke(seed: 2));
      expect(right, inInclusiveRange(4, 25),
          reason: 'a light drift, by default');
      expect(bed.width, greaterThan(350), reason: 'the whole bottom edge');
      expect(bed.top, greaterThan(290));

      final (left, _) =
          await drift(const ParticleEffect.smoke(seed: 2, wind: -40));
      expect(left, lessThan(-25));

      // From one spot: a plume.
      final (_, spot) = await drift(
          const ParticleEffect.smoke(seed: 2, origin: Alignment(-0.5, 0.2)));
      expect(spot.center.dx, closeTo(100, 8));
      expect(spot.center.dy, closeTo(180, 6));
      expect(spot.width, inInclusiveRange(30, 60));

      // …as wide as asked.
      final (_, wide) = await drift(const ParticleEffect.smoke(
          seed: 2, origin: Alignment(0, 0.2), spread: 0.5));
      expect(wide.width, closeTo(200, 15));
    });

    testWidgets('the same grey on dark and on light: colors can change it',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.smoke(seed: 3)));
      for (final puff in _engine(tester).particles) {
        // Neutral grey, neither black nor white, and see-through.
        final c = puff.color;
        expect((c.r - c.b).abs(), lessThan(0.08));
        expect(c.r, inInclusiveRange(0.4, 0.75));
        expect(c.a, inInclusiveRange(0.3, 0.7));
      }
      await tester.pumpWidget(_host(const ParticleEffect.smoke(
        seed: 3,
        colors: [Color(0xFF204060)],
      )));
      for (final puff in _engine(tester).particles) {
        expect(puff.color.b, closeTo(0x60 / 255, 0.01));
      }
    });
  });

  group('ParticleEffect.warp', () {
    testWidgets('stars streak away from the centre, faster the farther out',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.warp(seed: 1)));
      final engine = _engine(tester);
      expect(engine.clipBehavior, Clip.hardEdge);
      final stars = engine.particles;
      expect(stars.length, greaterThan(80));
      expect(stars.every((s) => s.trailEnabled), isTrue);
      await _run(tester, 4);

      const centre = Offset(200, 150);
      final inner = <double>[], outer = <double>[];
      for (var frame = 0; frame < 120; frame++) {
        final before = [for (final s in stars) s.position];
        await tester.pump(const Duration(microseconds: 16667));
        for (var i = 0; i < stars.length; i++) {
          final was = (before[i] - centre).distance;
          final now = (stars[i].position - centre).distance;
          // A star that has left starts again nearer the middle.
          if (stars[i].age < 0.02) continue;
          expect(now, greaterThan(was), reason: 'always outward');
          // Straight out: its velocity points away from the centre.
          final out = stars[i].position - centre;
          final v = stars[i].currentVelocity;
          expect((out.dx * v.dy - out.dy * v.dx).abs(),
              lessThan(1e-6 * out.distance * v.distance + 1e-6));
          (was < 70 ? inner : outer).add((now - was) * 60);
        }
      }
      double mean(List<double> values) =>
          values.reduce((a, b) => a + b) / values.length;
      expect(inner.length, greaterThan(100));
      expect(outer.length, greaterThan(100));
      expect(mean(outer), greaterThan(mean(inner) * 2.5));

      // They draw their trails, and stars keep coming.
      expect(stars.where((s) => s.trailCount > 6).length,
          greaterThan(stars.length ~/ 2));
      final onCanvas = stars
          .where((s) => (Offset.zero & _canvas).contains(s.position))
          .length;
      expect(onCanvas, greaterThan(stars.length ~/ 2));
    });

    testWidgets('a change of speed is eased in: it feels like accelerating',
        (tester) async {
      Widget ship(double speed) =>
          _host(ParticleEffect.warp(seed: 2, speed: speed));
      const centre = Offset(200, 150);
      // How fast the stars stream out, per pixel of distance from the
      // centre: the pace of the ship.
      double pace(List<Particle> stars) {
        var total = 0.0, count = 0;
        for (final star in stars) {
          final distance = (star.position - centre).distance;
          if (distance < 20) continue;
          total += star.currentVelocity.distance / distance;
          count++;
        }
        return total / count;
      }

      await tester.pumpWidget(ship(1));
      final list = _engine(tester).particles;
      // The engine keeps its own time; the stars take the speed.
      expect(_engine(tester).timeScale, 1);
      await _run(tester, 5);
      final cruising = pace(list);
      expect(cruising, greaterThan(0.5));

      await tester.pumpWidget(ship(4));
      expect(_engine(tester).particles, same(list), reason: 'nothing restarts');
      expect(_engine(tester).timeScale, 1);
      final paces = <double>[];
      for (var tenth = 0; tenth < 40; tenth++) {
        await _run(tester, 0.1);
        paces.add(pace(list));
      }
      // Not there at once…
      expect(paces.first, lessThan(cruising * 1.8));
      // …it builds up, steadily…
      for (var i = 1; i < 20; i++) {
        expect(paces[i], greaterThan(paces[i - 1] * 0.98));
      }
      expect(paces[9], inInclusiveRange(cruising * 2.5, cruising * 3.8));
      // …and gets to four times the pace.
      expect(paces.last, closeTo(cruising * 4, cruising * 0.25));

      // At speed the streaks are longer: more ground covered per trail.
      double streak(List<Particle> stars) {
        final lengths = [
          for (final star in stars)
            if (star.trailCount > 8 && (star.position - centre).distance > 80)
              (star.position - star.trailPositionAt(0)).distance /
                  (star.position - centre).distance,
        ]..sort();
        return lengths[lengths.length ~/ 2];
      }

      final fast = streak(list);
      await tester.pumpWidget(ship(1));
      await _run(tester, 5);
      expect(pace(list), closeTo(cruising, cruising * 0.1));
      expect(fast, greaterThan(streak(list) * 2));

      // Standing still is fine too.
      await tester.pumpWidget(ship(0));
      await _run(tester, 5);
      final places = [for (final star in list) star.position];
      await _run(tester, 0.5);
      for (var i = 0; i < list.length; i++) {
        expect((list[i].position - places[i]).distance, lessThan(0.5));
      }
    });

    testWidgets('however fast, the sky stays full and the stars come back',
        (tester) async {
      for (final speed in [0.2, 1.0, 5.0, 12.0, 40.0]) {
        await tester.pumpWidget(_host(KeyedSubtree(
          key: UniqueKey(),
          child: ParticleEffect.warp(seed: 4, speed: speed),
        )));
        final stars = _engine(tester).particles;
        await _run(tester, 6);
        var inSight = 0;
        for (var frame = 0; frame < 60; frame++) {
          await tester.pump(const Duration(microseconds: 16667));
          for (final star in stars) {
            // Nobody has flown off for good…
            expect((star.position - const Offset(200, 150)).distance,
                lessThan(12000),
                reason: 'at speed $speed');
            // …and a star is in sight when it, or its streak, is.
            final tail =
                star.trailCount > 0 ? star.trailPositionAt(0) : star.position;
            if ((Offset.zero & _canvas).contains(star.position) ||
                (Offset.zero & _canvas).contains(tail)) {
              inSight++;
            }
          }
        }
        expect(inSight / 60, greaterThan(stars.length * 0.5),
            reason: 'at speed $speed');
      }
    });

    testWidgets('origin moves the point the stars come from', (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.warp(
        seed: 3,
        origin: Alignment(-0.5, 0.5),
      )));
      final stars = _engine(tester).particles;
      await _run(tester, 3);
      const centre = Offset(100, 225);
      for (final star in stars) {
        final out = star.position - centre;
        final v = star.currentVelocity;
        if (out.distance < 1) continue;
        expect(out.dx * v.dx + out.dy * v.dy, greaterThan(0));
      }
    });
  });

  group('fireworks with rockets', () {
    testWidgets('the show launches rockets, which burst where they burn out',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.fireworks(seed: 1)));
      final engine = _engine(tester);
      var launches = 0, bursts = 0;
      var known = <Particle>{};
      final lastSeen = <Particle, Offset>{};
      final heights = <Particle, double>{};
      for (var frame = 0; frame < 360; frame++) {
        await tester.pump(const Duration(microseconds: 16667));
        final rockets = _rockets(engine).toSet();
        for (final rocket in rockets) {
          if (!known.contains(rocket)) {
            launches++;
            heights.remove(rocket);
          } else if (heights.containsKey(rocket)) {
            // It climbs all the way, drawing a trail behind it.
            expect(rocket.position.dy, lessThan(heights[rocket]! + 1e-6));
          }
          if (rocket.currentOpacity > 0) {
            heights[rocket] = rocket.position.dy;
            lastSeen[rocket] = rocket.position;
          }
        }
        // A rocket that was flying and is not any more has burnt out: its
        // shell has to be there now, where the rocket was.
        for (final burnt in known.difference(rockets)) {
          bursts++;
          final at = lastSeen[burnt]!;
          expect(at.dy, lessThan(170), reason: 'in the upper part of the sky');
          final flash = _shells(engine)
              .where((p) => p.age < 0.02 && p.lifetime == 0.3)
              .toList();
          expect(flash, isNotEmpty);
          expect(
            flash.map((f) => (f.position - at).distance).reduce(min),
            lessThan(3),
          );
          final sparks = _shells(engine)
              .where((p) => p.age < 0.02 && p.lifetime != 0.3)
              .toList();
          expect(sparks, hasLength(70));
          for (final spark in sparks) {
            expect((spark.position - at).distance, lessThan(12));
          }
        }
        known = rockets;
      }
      expect(launches, greaterThanOrEqualTo(5));
      expect(bursts, greaterThanOrEqualTo(4));
    });

    testWidgets('a rocket starts at the bottom edge with a trail',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.fireworks(seed: 2)));
      final engine = _engine(tester);
      Particle? rocket;
      for (var frame = 0; frame < 30 && rocket == null; frame++) {
        await tester.pump(const Duration(microseconds: 16667));
        final seen = _rockets(engine).where((r) => r.currentOpacity > 0);
        if (seen.isNotEmpty) rocket = seen.first;
      }
      expect(rocket, isNotNull);
      // The first time it is seen it is at the bottom, never where it
      // will burst.
      expect(rocket!.position.dy, greaterThan(270));
      expect(rocket.trailEnabled, isTrue);
      await _run(tester, 0.3);
      expect(rocket.trailCount, greaterThan(5));
      expect(rocket.position.dy, lessThan(240));
    });

    testWidgets('trigger(at:) with rockets bursts exactly at the point',
        (tester) async {
      final shells = BurstEmitterController();
      var completed = 0;
      await tester.pumpWidget(_host(ParticleEffect.fireworks(
        controller: shells,
        rockets: true,
        count: 25,
        seed: 3,
        onComplete: () => completed++,
      )));
      final engine = _engine(tester);
      await _run(tester, 1);
      expect(_live(engine), isEmpty, reason: 'it waits for the controller');

      const target = Offset(120, 90);
      shells.trigger(at: target);
      await tester.pump(const Duration(microseconds: 16667));
      await tester.pump(const Duration(microseconds: 16667));
      // No burst yet: a rocket, on its way up from the bottom edge.
      expect(_shells(engine), isEmpty);
      final rocket = _rockets(engine).single;
      expect(rocket.position.dy, greaterThan(280));
      expect(rocket.currentOpacity, greaterThan(0));

      var flown = 2;
      var height = rocket.position.dy;
      while (_shells(engine).isEmpty && flown < 120) {
        await tester.pump(const Duration(microseconds: 16667));
        flown++;
        if (!rocket.isExpired) {
          expect(rocket.position.dy, lessThanOrEqualTo(height));
          height = rocket.position.dy;
        }
      }
      // A little under a second later…
      expect(flown / 60, inInclusiveRange(0.6, 1.1));
      // …the rocket has arrived (to a pixel) and burnt out…
      expect(_rockets(engine), isEmpty);
      expect((rocket.position - target).distance, lessThan(1));
      // …and its shell is exactly there: the flash, which does not move,
      // on the point, and all the sparks a frame's flight from it.
      final burst = _shells(engine);
      expect(burst, hasLength(26));
      final flash = burst.singleWhere((p) => p.lifetime == 0.3);
      expect(flash.position, target);
      for (final spark in burst) {
        expect((spark.position - target).distance, lessThan(6));
      }

      // Several at once, each to its own point.
      const targets = [Offset(60, 60), Offset(200, 120), Offset(340, 40)];
      for (final at in targets) {
        shells.trigger(at: at);
      }
      await tester.pump(const Duration(microseconds: 16667));
      await tester.pump(const Duration(microseconds: 16667));
      expect(_rockets(engine), hasLength(3));
      final flashes = <Offset>{};
      for (var frame = 0; frame < 90; frame++) {
        await tester.pump(const Duration(microseconds: 16667));
        for (final p in _shells(engine)) {
          if (p.lifetime == 0.3 && p.age < 0.02) flashes.add(p.position);
        }
      }
      expect(flashes, targets.toSet());

      // Without a point the shell goes up to somewhere in the sky.
      await _run(tester, 3);
      expect(_live(engine), isEmpty);
      final before = completed;
      shells.trigger();
      await _run(tester, 0.5);
      expect(_rockets(engine), hasLength(1));
      expect(completed, before, reason: 'not over while the rocket flies');
      await _run(tester, 4);
      expect(_live(engine), isEmpty);
      expect(completed, before + 1, reason: 'over once the sparks have gone');
    });

    testWidgets(
        'by default a triggered shell bursts at once; the show has '
        'rockets; rockets: false has none', (tester) async {
      final shells = BurstEmitterController();
      await tester.pumpWidget(_host(ParticleEffect.fireworks(
        controller: shells,
        autoPlay: true,
        count: 20,
        seed: 4,
      )));
      final engine = _engine(tester);
      await tester.pump(const Duration(microseconds: 16667));
      shells.trigger(at: const Offset(50, 50));
      await tester.pump(const Duration(microseconds: 16667));
      final atOnce = _shells(engine).where((p) => p.age < 0.02).toList();
      expect(atOnce, hasLength(21), reason: 'the tap is answered at once');
      for (final spark in atOnce) {
        expect((spark.position - const Offset(50, 50)).distance, lessThan(6));
      }
      await _run(tester, 0.3);
      expect(_rockets(engine), isNotEmpty, reason: 'the show sends rockets');

      await tester.pumpWidget(_host(KeyedSubtree(
        key: UniqueKey(),
        child: const ParticleEffect.fireworks(seed: 4, rockets: false),
      )));
      for (var frame = 0; frame < 240; frame++) {
        await tester.pump(const Duration(microseconds: 16667));
        expect(_rockets(_engine(tester)), isEmpty);
      }
      expect(_shells(_engine(tester)), isNotEmpty);
    });

    testWidgets('a rocket in flight still bursts after an option changes',
        (tester) async {
      Widget show(List<Color> colors) => _host(ParticleEffect.fireworks(
            seed: 5,
            count: 15,
            colors: colors,
          ));
      await tester.pumpWidget(show(const [Colors.red, Colors.green]));
      await _run(tester, 0.4);
      final flying = _rockets(_engine(tester));
      expect(flying, hasLength(1));
      final rocket = flying.single;
      final height = rocket.position.dy;

      await tester.pumpWidget(show(const [Colors.blue, Colors.yellow]));
      await _run(tester, 0.2);
      expect(rocket.isExpired, isFalse);
      expect(rocket.position.dy, lessThan(height), reason: 'still climbing');
      var burst = false;
      for (var frame = 0; frame < 60 && !burst; frame++) {
        await tester.pump(const Duration(microseconds: 16667));
        burst = rocket.isExpired;
      }
      expect(burst, isTrue);
      final sparks = _shells(_engine(tester)).where((p) => p.age < 0.05);
      expect(sparks.length, greaterThanOrEqualTo(15));
      for (final spark in sparks) {
        expect((spark.position - rocket.position).distance, lessThan(12));
      }
    });

    testWidgets('rockets survive no sparks, a tiny box and a hot reload',
        (tester) async {
      final shells = BurstEmitterController();
      await tester.pumpWidget(_host(ParticleEffect.fireworks(
          controller: shells, rockets: true, count: 0)));
      shells.trigger(at: const Offset(10, 10));
      await _run(tester, 2);
      expect(_live(_engine(tester)), isEmpty);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(_host(
        ParticleEffect.fireworks(
            controller: shells, autoPlay: true, rockets: true),
        size: const Size(12, 9),
      ));
      shells.trigger();
      await _run(tester, 3);
      expect(tester.takeException(), isNull);
      for (final p in _live(_engine(tester))) {
        expect(p.position.dx.isFinite && p.position.dy.isFinite, isTrue);
      }

      await tester.pumpWidget(_host(const ParticleEffect.fireworks(seed: 6)));
      await _run(tester, 0.5);
      tester.binding.buildOwner!.reassemble(tester.binding.rootElement!);
      await _run(tester, 3);
      expect(_shells(_engine(tester)), isNotEmpty);
      expect(tester.takeException(), isNull);
    });
  });

  group('ParticleEffect.trail', () {
    testWidgets('nothing is shown, and no frame is asked for, at rest',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.trail(seed: 1)));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(Particles), findsOneWidget);
      expect(_live(_engine(tester)), isEmpty);
      expect(_engine(tester).particles, isEmpty);
      expect(tester.binding.hasScheduledFrame, isFalse);

      // A mouse that arrives and then rests leaves next to nothing, and
      // soon nothing at all.
      final middle = tester.getCenter(find.byType(ParticleEffect));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: middle);
      await mouse.moveTo(middle + const Offset(1, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(_live(_engine(tester)).length, lessThan(6));
      await _run(tester, 2);
      expect(_live(_engine(tester)), isEmpty);
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.binding.hasScheduledFrame, isFalse);
      await mouse.removePointer();
    });

    testWidgets('a click or a nudge that draws nothing does not keep it awake',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.trail(seed: 8)));
      final box = tester.getRect(find.byType(ParticleEffect));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: box.center);
      await mouse.moveTo(box.center + const Offset(40, 0));
      await _run(tester, 2.5);
      expect(_live(_engine(tester)), isEmpty);
      expect(_engine(tester).paused, isTrue);

      Future<void> expectAtRest(String after) async {
        await _run(tester, 2.5);
        expect(_live(_engine(tester)), isEmpty, reason: after);
        expect(_engine(tester).paused, isTrue, reason: after);
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.binding.hasScheduledFrame, isFalse, reason: after);
      }

      // A click where the mouse is resting.
      await mouse.down(box.center + const Offset(40, 0));
      await mouse.up();
      await expectAtRest('a click');
      // A move too small to earn a single dot.
      await mouse.moveTo(box.center + const Offset(40.4, 0));
      await expectAtRest('a nudge');
      // Out of the effect and away.
      await mouse.moveTo(box.center + const Offset(0, 900));
      await expectAtRest('leaving');
      await mouse.removePointer();
    });

    testWidgets('dragged out and back in elsewhere, it draws no line between',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.trail(seed: 9)));
      final box = tester.getRect(find.byType(ParticleEffect));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: box.centerLeft + const Offset(30, 0));
      // Pressed near the left edge, dragged out over it, let go outside.
      await mouse.down(box.centerLeft + const Offset(30, 0));
      await mouse.moveTo(box.centerLeft + const Offset(-20, 0));
      await mouse.up();
      await _run(tester, 2.5);
      expect(_live(_engine(tester)), isEmpty);
      // Round the outside and in again at the right edge.
      await mouse.moveTo(box.centerRight + const Offset(20, 0));
      for (var step = 0; step <= 10; step++) {
        await mouse.moveTo(box.centerRight + Offset(-5.0 - step * 6, 0));
        await tester.pump(const Duration(microseconds: 16667));
      }
      final sparkles = _live(_engine(tester));
      expect(sparkles, isNotEmpty);
      for (final sparkle in sparkles) {
        expect(sparkle.position.dx, greaterThan(box.width - 110),
            reason: 'only where the pointer went');
      }
      await mouse.removePointer();
    });

    testWidgets('sparkles follow the pointer and fade behind it',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.trail(seed: 2)));
      final origin = tester.getTopLeft(find.byType(ParticleEffect));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: origin + const Offset(40, 150));
      // Across the widget in a second, on a straight line.
      for (var frame = 0; frame <= 60; frame++) {
        await mouse.moveTo(origin + Offset(40 + frame * 5.0, 150));
        await tester.pump(const Duration(microseconds: 16667));
      }
      final engine = _engine(tester);
      final sparkles = _live(engine);
      expect(sparkles.length, greaterThan(40));
      for (final sparkle in sparkles) {
        // On the path the pointer took, give or take their drift.
        expect(sparkle.position.dy, inInclusiveRange(100, 215));
        expect(sparkle.position.dx, inInclusiveRange(0, 380));
      }
      // The ones nearest the pointer are the freshest: it fades behind.
      double brightness(bool Function(Particle) where) {
        final some = sparkles.where(where).toList();
        return some.fold(0.0, (sum, p) => sum + p.currentOpacity) /
            max(1, some.length);
      }

      final head = sparkles.where((p) => p.position.dx > 290).length;
      final tail = sparkles.where((p) => p.position.dx < 150).length;
      expect(head, greaterThan(tail * 2));
      expect(brightness((p) => p.position.dx > 290),
          greaterThan(brightness((p) => p.position.dx < 200)));
      // Both kinds are there: glints (shapes) and the glow (dots).
      expect(sparkles.whereType<PathParticle>(), isNotEmpty);
      expect(sparkles.whereType<CircularParticle>(), isNotEmpty);

      // The pointer stops: the trail dies away and the effect rests.
      await _run(tester, 0.5);
      expect(_live(engine).length, lessThan(sparkles.length));
      await _run(tester, 1.5);
      expect(_live(engine), isEmpty);
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.binding.hasScheduledFrame, isFalse);

      // And starts again where the pointer next moves, without a line
      // from where it rested.
      await mouse.moveTo(origin + const Offset(345, 150));
      await mouse.moveTo(origin + const Offset(350, 60));
      await tester.pump(const Duration(microseconds: 16667));
      await tester.pump(const Duration(microseconds: 16667));
      expect(_live(engine), isNotEmpty);
      await mouse.removePointer();
    });

    testWidgets('a finger draws too, and a faster stroke is not sparser',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.trail(seed: 3)));
      final origin = tester.getTopLeft(find.byType(ParticleEffect));
      final engine = _engine(tester);

      Future<int> stroke(double pixelsPerFrame) async {
        await _run(tester, 2.5);
        expect(_live(engine), isEmpty);
        final finger =
            await tester.startGesture(origin + const Offset(50, 100));
        final frames = (240 / pixelsPerFrame).round();
        // Everything it leaves along 240 px, counted as it is made.
        var made = 0;
        for (var frame = 1; frame <= frames + 2; frame++) {
          if (frame <= frames) {
            await finger
                .moveTo(origin + Offset(50 + frame * pixelsPerFrame, 100));
          }
          await tester.pump(const Duration(microseconds: 16667));
          made += _live(engine).where((p) => p.age < 0.02).length;
        }
        await finger.up();
        return made;
      }

      final slow = await stroke(4);
      await _run(tester, 2.5);
      final fast = await stroke(24);
      expect(slow, greaterThan(50));
      // The same length of line earns the same number of sparkles.
      expect(fast, inInclusiveRange(slow * 0.6, slow * 1.2));

      // A tap leaves a mark as well.
      await _run(tester, 2.5);
      await tester.tapAt(origin + const Offset(200, 200));
      await tester.pump(const Duration(microseconds: 16667));
      await tester.pump(const Duration(microseconds: 16667));
      final mark = _live(engine);
      expect(mark, isNotEmpty);
      for (final sparkle in mark) {
        expect(
            (sparkle.position - const Offset(200, 200)).distance, lessThan(20));
      }
    });

    testWidgets('it takes nothing from the widgets under it', (tester) async {
      var taps = 0;
      final scroller = ScrollController();
      addTearDown(scroller.dispose);
      await tester.pumpWidget(MaterialApp(
        home: Stack(children: [
          ListView(
            controller: scroller,
            children: [
              ElevatedButton(
                  onPressed: () => taps++, child: const Text('under')),
              for (var i = 0; i < 40; i++)
                SizedBox(height: 60, child: Text('row $i')),
            ],
          ),
          const Positioned.fill(child: ParticleEffect.trail(seed: 4)),
        ]),
      ));
      // A tap goes through to the button…
      await tester.tap(find.text('under'));
      expect(taps, 1);
      // …a drag scrolls the list, and leaves a trail while it does…
      await tester.drag(find.text('row 3'), const Offset(0, -200));
      await tester.pump();
      await tester.pump(const Duration(microseconds: 16667));
      expect(scroller.offset, greaterThan(100));
      expect(_live(_engine(tester)), isNotEmpty);
      // …and the mouse wheel scrolls it as well.
      final before = scroller.offset;
      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(mouse.hover(const Offset(400, 300)));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 120)));
      await tester.pump();
      expect(scroller.offset, greaterThan(before));
      await tester.sendEventToBinding(mouse.removePointer());
    });

    testWidgets('wrapped around a child: the child gets every tap',
        (tester) async {
      var taps = 0, entered = 0;
      await tester.pumpWidget(MaterialApp(
        home: ParticleEffect.trail(
          seed: 5,
          child: Scaffold(
            body: Center(
              child: MouseRegion(
                onEnter: (_) => entered++,
                child: FilledButton(
                    onPressed: () => taps++, child: const Text('Sign in')),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Sign in'));
      expect(taps, 1);
      // The mouse is seen by the child's own mouse regions, and by the
      // effect — over the child as well.
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(100, 100));
      for (var step = 0; step <= 10; step++) {
        await mouse.moveTo(Offset(100 + step * 30.0, 100 + step * 20.0));
        await tester.pump(const Duration(microseconds: 16667));
      }
      expect(entered, 1);
      expect(_live(_engine(tester)).length, greaterThan(20));
      final overTheButton = _live(_engine(tester))
          .where((p) => (p.position - const Offset(400, 300)).distance < 60);
      expect(overTheButton, isNotEmpty);
      await mouse.removePointer();
    });

    testWidgets('played over the whole screen it still lets every tap through',
        (tester) async {
      var taps = 0;
      late BuildContext context;
      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (c) {
          context = c;
          return Center(
            child: ElevatedButton(
                onPressed: () => taps++, child: const Text('under')),
          );
        }),
      ));
      final handle = showParticleEffect(
        context,
        const ParticleEffect.trail(seed: 6),
        duration: const Duration(seconds: 30),
      );
      await tester.pump();
      await tester.tap(find.text('under'));
      expect(taps, 1);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(100, 100));
      for (var step = 0; step <= 10; step++) {
        await mouse.moveTo(Offset(100 + step * 30.0, 100));
        await tester.pump(const Duration(microseconds: 16667));
      }
      expect(_live(_engine(tester)).length, greaterThan(20));
      await mouse.removePointer();
      handle.dismiss(fade: false);
      await tester.pump();
      expect(find.byType(ParticleEffect), findsNothing);
    });

    testWidgets('count caps the glints; paused, it takes no notice',
        (tester) async {
      Future<void> scribble() async {
        final origin = tester.getTopLeft(find.byType(ParticleEffect));
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: origin + const Offset(20, 20));
        for (var frame = 0; frame < 90; frame++) {
          await mouse.moveTo(origin +
              Offset(
                  200 + 150 * sin(frame * 0.4), 150 + 100 * cos(frame * 0.3)));
          await tester.pump(const Duration(microseconds: 16667));
        }
        await mouse.removePointer();
      }

      await tester
          .pumpWidget(_host(const ParticleEffect.trail(seed: 7, count: 12)));
      await scribble();
      final glints = _live(_engine(tester)).whereType<PathParticle>();
      expect(glints.length, inInclusiveRange(6, 12));
      await _run(tester, 2);
      expect(_live(_engine(tester)), isEmpty);

      await tester.pumpWidget(
          _host(const ParticleEffect.trail(seed: 7, count: 12, paused: true)));
      await _run(tester, 3);
      await scribble();
      expect(_live(_engine(tester)), isEmpty);
      // Nothing was saved up for later.
      await tester
          .pumpWidget(_host(const ParticleEffect.trail(seed: 7, count: 12)));
      await _run(tester, 0.2);
      expect(_live(_engine(tester)), isEmpty);
    });
  });

  group('confetti shapes are compared by what they draw', () {
    Path arrow({required bool left}) {
      final d = left ? -1.0 : 1.0;
      return Path()
        ..moveTo(-8 * d, -3)
        ..lineTo(2 * d, -3)
        ..lineTo(2 * d, -7)
        ..lineTo(8 * d, 0)
        ..lineTo(2 * d, 7)
        ..lineTo(2 * d, 3)
        ..lineTo(-8 * d, 3)
        ..close();
    }

    testWidgets('the same shapes built again change nothing', (tester) async {
      final controller = BurstEmitterController();
      // Built inline, as in a build method: new paths, a new list.
      Widget confetti() => _host(ParticleEffect.confetti(
            controller: controller,
            count: 30,
            shapes: [
              ParticlePaths.star(radius: 7),
              ParticlePaths.heart(radius: 7),
            ],
          ));
      await tester.pumpWidget(confetti());
      final emitters = _engine(tester).burstEmitters;
      controller.trigger();
      await _run(tester, 0.3);
      for (var rebuild = 0; rebuild < 5; rebuild++) {
        await tester.pumpWidget(confetti());
        await tester.pump(const Duration(microseconds: 16667));
        expect(_engine(tester).burstEmitters, same(emitters),
            reason: 'the scene was left alone');
      }
      expect(_live(_engine(tester)), hasLength(30));
    });

    testWidgets('other shapes at the same list length are picked up',
        (tester) async {
      final controller = BurstEmitterController();
      Widget confetti(List<Path> shapes) => _host(ParticleEffect.confetti(
            controller: controller,
            count: 30,
            seed: 1,
            shapes: shapes,
          ));
      final star = ParticlePaths.star(radius: 7);
      await tester.pumpWidget(confetti([star]));
      final emitters = _engine(tester).burstEmitters;
      controller.trigger();
      await _run(tester, 0.3);
      final inTheAir = _live(_engine(tester)).cast<ConfettiParticle>();
      expect(inTheAir, hasLength(30));
      expect(inTheAir.every((p) => identical(p.path, star)), isTrue);

      // A different shape, one for one.
      final heart = ParticlePaths.heart(radius: 7);
      await tester.pumpWidget(confetti([heart]));
      await tester.pump(const Duration(microseconds: 16667));
      expect(_engine(tester).burstEmitters, isNot(same(emitters)));
      // What is flying keeps flying, as the stars it is…
      expect(_live(_engine(tester)), hasLength(30));
      // …and the next volley is cut into hearts.
      controller.trigger();
      await _run(tester, 0.1);
      final all = _live(_engine(tester)).cast<ConfettiParticle>();
      expect(all, hasLength(60));
      expect(all.where((p) => identical(p.path, heart)), hasLength(30));
      expect(all.where((p) => identical(p.path, star)), hasLength(30));
    });

    testWidgets('shapes that differ only in detail are told apart',
        (tester) async {
      final controller = BurstEmitterController();
      Widget confetti(List<Path> shapes) => _host(ParticleEffect.confetti(
            controller: controller,
            shapes: shapes,
          ));
      Future<bool> changes(List<Path> from, List<Path> to) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(confetti(from));
        final emitters = _engine(tester).burstEmitters;
        await tester.pumpWidget(confetti(to));
        return !identical(_engine(tester).burstEmitters, emitters);
      }

      // The same size…
      expect(
        await changes(
            [ParticlePaths.star(radius: 7)], [ParticlePaths.star(radius: 7.5)]),
        isTrue,
      );
      // …the same box and outline length, mirrored…
      expect(await changes([arrow(left: true)], [arrow(left: false)]), isTrue);
      // …the same box, another number of points…
      expect(
        await changes([ParticlePaths.polygon(radius: 8, sides: 8)],
            [ParticlePaths.polygon(radius: 8, sides: 16)]),
        isTrue,
      );
      // …the order in the list…
      final a = ParticlePaths.star(radius: 7), b = ParticlePaths.heart();
      expect(await changes([a, b], [b, a]), isTrue);
      // …and shapes or no shapes.
      expect(await changes([a], const []), isTrue);

      // Equal outlines, however they were made, are the same shapes.
      expect(await changes([arrow(left: true)], [arrow(left: true)]), isFalse);
      expect(
        await changes([Path()..addRect(const Rect.fromLTWH(-4, -3, 8, 6))],
            [Path()..addRect(const Rect.fromLTWH(-4, -3, 8, 6))]),
        isFalse,
      );
      expect(await changes(const [], const []), isFalse);
    });
  });

  test('Emitter.burst takes onParticleExpired, like BurstEmitter', () {
    final expired = <Particle>[];
    final emitter = Emitter.burst(
      controller: BurstEmitterController(),
      particleCount: 3,
      particleFactory: (_, __) => CircularParticle(
        radius: 1,
        color: Colors.white,
        velocity: Offset.zero,
        lifetime: 0.2,
      ),
      onParticleExpired: expired.add,
    )..initialize(const Size(100, 100));
    emitter.trigger();
    emitter.updateParticles(0.1, 100, 100, const Size(100, 100));
    expect(expired, isEmpty);
    emitter.updateParticles(0.2, 100, 100, const Size(100, 100));
    expect(expired, hasLength(3));
    emitter.dispose();
  });

  group('every new effect', () {
    final effects = <String, Widget Function({int? count})>{
      'swarm': ({count}) => ParticleEffect.swarm(count: count),
      'bokeh': ({count}) => ParticleEffect.bokeh(count: count),
      'smoke': ({count}) => ParticleEffect.smoke(count: count),
      'smoke plume': ({count}) => ParticleEffect.smoke(
          count: count, origin: const Alignment(0.9, -0.9)),
      'warp': ({count}) => ParticleEffect.warp(count: count),
      'trail': ({count}) => ParticleEffect.trail(count: count),
      'fireworks with rockets': ({count}) =>
          ParticleEffect.fireworks(count: count, rockets: true),
    };

    for (final MapEntry(key: name, value: build) in effects.entries) {
      testWidgets(
          '$name survives no particles, a tiny box, a resize and a '
          'hot reload', (tester) async {
        Future<void> stir() async {
          // The pointer wanders over it, for the effects that care.
          final box = tester.getRect(find.byType(ParticleEffect));
          if (box.isEmpty) return _run(tester, 1);
          final mouse =
              await tester.createGesture(kind: PointerDeviceKind.mouse);
          await mouse.addPointer(location: box.topLeft);
          for (var frame = 0; frame < 60; frame++) {
            await mouse
                .moveTo(Offset.lerp(box.topLeft, box.bottomRight, frame / 60)!);
            await tester.pump(const Duration(microseconds: 16667));
          }
          await mouse.removePointer();
        }

        void check(String when) {
          expect(tester.takeException(), isNull, reason: '$name, $when');
          if (find.byType(Particles).evaluate().isEmpty) return;
          final engine = _engine(tester);
          for (final p in [...engine.particles, ..._live(engine)]) {
            expect(p.position.dx.isFinite && p.position.dy.isFinite, isTrue,
                reason: '$name, $when: a particle is nowhere');
            expect(p.currentOpacity.isFinite, isTrue);
          }
        }

        await tester.pumpWidget(_host(build(count: 0)));
        await stir();
        check('count: 0');
        expect(_engine(tester).particles, isEmpty);
        expect(_live(_engine(tester)), isEmpty);

        for (final size in const [Size(10, 6), Size(2, 300), Size.zero]) {
          await tester.pumpWidget(_host(build(), size: size));
          await stir();
          check('in a box of $size');
        }

        // From tiny to large and back, the same widget all the way.
        tester.view.physicalSize = const Size(1000, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        for (final size in const [
          Size(40, 30),
          Size(400, 300),
          Size(900, 700),
          Size(120, 500),
        ]) {
          await tester.pumpWidget(_host(build(), size: size));
          await stir();
          check('resized to $size');
          expect(tester.getSize(find.byType(Particles)), size);
          for (final p in _engine(tester).particles) {
            // Nothing is left far outside the new box.
            expect(p.position.dx, inInclusiveRange(-300, size.width + 300));
            expect(p.position.dy, inInclusiveRange(-300, size.height + 300));
          }
        }

        final before = tester.state(find.byType(Particles));
        tester.binding.buildOwner!.reassemble(tester.binding.rootElement!);
        await tester.pump();
        expect(tester.state(find.byType(Particles)), isNot(same(before)));
        await stir();
        check('after a hot reload');

        // Live options: nothing throws, and it keeps running.
        await tester.pumpWidget(_host(
          const ParticleEffect.swarm(count: 5),
          size: const Size(120, 500),
        ));
        await _run(tester, 0.2);
        check('swapped for another effect');
        await tester.pumpWidget(const SizedBox());
        check('removed');
      });
    }
  });
}
