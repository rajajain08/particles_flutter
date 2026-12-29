import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

Widget _host(Widget effect, {Size size = const Size(400, 300)}) => MaterialApp(
      home: Center(
        child: SizedBox(width: size.width, height: size.height, child: effect),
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

int _alive(Particles engine) => engine.burstEmitters
    .expand((e) => e.particles)
    .where((p) => !p.isExpired)
    .length;

void main() {
  final everyEffect = <String, Widget>{
    'snow': const ParticleEffect.snow(),
    'snow with wind': const ParticleEffect.snow(wind: 40),
    'rain': const ParticleEffect.rain(wind: -100),
    'starfield': const ParticleEffect.starfield(),
    'fireflies': const ParticleEffect.fireflies(),
    'bubbles': const ParticleEffect.bubbles(),
    'embers': const ParticleEffect.embers(),
    'confetti': const ParticleEffect.confetti(),
    'confetti burst': const ParticleEffect.confetti(style: ConfettiStyle.burst),
    'fireworks': const ParticleEffect.fireworks(),
    'network': const ParticleEffect.network(),
    'emoji': const ParticleEffect.emoji(emojis: ['❤️', '✨']),
    'emoji rising': const ParticleEffect.emoji(emojis: ['🎈'], rising: true),
    'hearts': const ParticleEffect.hearts(),
    'sparkles': const ParticleEffect.sparkles(),
    'petals': const ParticleEffect.petals(wind: 30),
    'shooting stars': const ParticleEffect.shootingStars(),
    'fire': const ParticleEffect.fire(),
    'fireworks with rockets': const ParticleEffect.fireworks(rockets: true),
    'fireworks without rockets': const ParticleEffect.fireworks(rockets: false),
    'swarm': const ParticleEffect.swarm(),
    'bokeh': const ParticleEffect.bokeh(),
    'smoke': const ParticleEffect.smoke(),
    'smoke from a point': const ParticleEffect.smoke(origin: Alignment(0, 0.4)),
    'warp': const ParticleEffect.warp(),
  };

  for (final MapEntry(key: name, value: effect) in everyEffect.entries) {
    testWidgets('$name runs for a few seconds without errors', (tester) async {
      await tester.pumpWidget(_host(effect));
      expect(find.byType(Particles), findsOneWidget);
      expect(tester.getSize(find.byType(Particles)), const Size(400, 300));
      await _run(tester, 4);
      expect(tester.takeException(), isNull);
      final engine = _engine(tester);
      final all = [
        ...engine.particles,
        ...engine.burstEmitters.expand((e) => e.particles),
      ];
      expect(all, isNotEmpty);
      for (final p in all) {
        expect(p.position.dx.isFinite && p.position.dy.isFinite, isTrue,
            reason: '$name produced a non-finite position');
      }
      // Tear down cleanly: no pending timers, no leaked tickers.
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('ambient effects keep their particles on the canvas',
      (tester) async {
    for (final effect in const [
      ParticleEffect.snow(),
      ParticleEffect.rain(),
      ParticleEffect.starfield(),
      ParticleEffect.fireflies(),
      ParticleEffect.bubbles(),
      ParticleEffect.network(),
    ]) {
      await tester
          .pumpWidget(_host(KeyedSubtree(key: UniqueKey(), child: effect)));
      await _run(tester, 6);
      for (final p in _engine(tester).particles) {
        expect(p.position.dx, inInclusiveRange(-1, 401));
        expect(p.position.dy, inInclusiveRange(-1, 301));
      }
    }
  });

  testWidgets('snow keeps falling: steering beats turbulence', (tester) async {
    await tester.pumpWidget(_host(const ParticleEffect.snow(seed: 1)));
    await _run(tester, 8);
    final particles = _engine(tester).particles;
    final falling = particles.where((p) => p.currentVelocity.dy > 0).length;
    expect(falling / particles.length, greaterThan(0.9));
  });

  testWidgets('the default count follows the size of the widget',
      (tester) async {
    await tester.pumpWidget(
        _host(const ParticleEffect.snow(), size: const Size(200, 200)));
    final small = _engine(tester).particles.length;
    await tester.pumpWidget(_host(
      KeyedSubtree(key: UniqueKey(), child: const ParticleEffect.snow()),
      size: const Size(800, 600),
    ));
    final large = _engine(tester).particles.length;
    expect(large, greaterThan(small * 2));
  });

  testWidgets('count, colors and scale are honoured', (tester) async {
    await tester.pumpWidget(_host(const ParticleEffect.bubbles(
      count: 17,
      colors: [Color(0xFFFF0000)],
      scale: 2,
    )));
    final particles = _engine(tester).particles.cast<CircularParticle>();
    expect(particles, hasLength(17));
    for (final p in particles) {
      expect(p.color.r, 1);
      expect(p.color.g, 0);
      expect(p.radius, greaterThanOrEqualTo(10));
    }
  });

  testWidgets('a seed makes an effect reproducible', (tester) async {
    Future<List<Offset>> positions(int seed) async {
      await tester.pumpWidget(_host(
        KeyedSubtree(
          key: UniqueKey(),
          child: ParticleEffect.fireflies(seed: seed),
        ),
      ));
      await _run(tester, 2);
      return [for (final p in _engine(tester).particles) p.position];
    }

    final a = await positions(11);
    final b = await positions(11);
    final c = await positions(12);
    expect(a, equals(b));
    expect(a, isNot(equals(c)));
  });

  testWidgets('speed and paused are applied live, without a restart',
      (tester) async {
    await tester.pumpWidget(_host(const ParticleEffect.snow(seed: 1)));
    final before = _engine(tester).particles;
    await tester
        .pumpWidget(_host(const ParticleEffect.snow(seed: 1, speed: 3)));
    expect(_engine(tester).timeScale, 3);
    expect(identical(_engine(tester).particles, before), isTrue);

    await tester.pumpWidget(
        _host(const ParticleEffect.snow(seed: 1, speed: 3, paused: true)));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(identical(_engine(tester).particles, before), isTrue);
  });

  testWidgets('changing the look rebuilds the scene', (tester) async {
    await tester.pumpWidget(_host(const ParticleEffect.snow(count: 10)));
    expect(_engine(tester).particles, hasLength(10));
    await tester.pumpWidget(_host(const ParticleEffect.snow(count: 30)));
    expect(_engine(tester).particles, hasLength(30));
    await tester.pumpWidget(_host(const ParticleEffect.rain(count: 30)));
    expect(_engine(tester).particles.first, isA<RoundRectangularParticle>());
  });

  testWidgets('resizing keeps the same particles', (tester) async {
    await tester.pumpWidget(_host(const ParticleEffect.starfield()));
    final before = _engine(tester).particles;
    await tester.pumpWidget(
        _host(const ParticleEffect.starfield(), size: const Size(500, 350)));
    expect(identical(_engine(tester).particles, before), isTrue);
    expect(tester.getSize(find.byType(Particles)), const Size(500, 350));
  });

  group('confetti', () {
    testWidgets('fires once on its own by default', (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.confetti(count: 60)));
      await _run(tester, 0.2);
      expect(_alive(_engine(tester)), 60);
      await _run(tester, 8);
      expect(_alive(_engine(tester)), 0, reason: 'every piece has a lifetime');
    });

    testWidgets('with autoPlay off it waits for the controller',
        (tester) async {
      final controller = BurstEmitterController();
      await tester.pumpWidget(_host(ParticleEffect.confetti(
        controller: controller,
        autoPlay: false,
        count: 40,
      )));
      await _run(tester, 1);
      expect(_alive(_engine(tester)), 0);
      controller.trigger();
      await _run(tester, 0.1);
      expect(_alive(_engine(tester)), 40);
      controller.trigger();
      await _run(tester, 0.1);
      expect(_alive(_engine(tester)), 80);
    });

    testWidgets('cannons launch up and inward from the bottom corners',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.confetti(seed: 3)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final emitters = _engine(tester).burstEmitters;
      expect(emitters, hasLength(2));
      for (final p in emitters[0].particles) {
        expect(p.currentVelocity.dx, greaterThan(0), reason: 'left → right');
        expect(p.currentVelocity.dy, lessThan(0));
      }
      for (final p in emitters[1].particles) {
        expect(p.currentVelocity.dx, lessThan(0), reason: 'right → left');
        expect(p.currentVelocity.dy, lessThan(0));
      }
      // The paper tops out on the canvas, not far above it.
      var top = double.infinity;
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        for (final p in emitters.expand((e) => e.particles)) {
          if (p.position.dy < top) top = p.position.dy;
        }
      }
      expect(top, inInclusiveRange(-80, 120));
    });

    testWidgets('burst style pops at the trigger point', (tester) async {
      final controller = BurstEmitterController();
      await tester.pumpWidget(_host(ParticleEffect.confetti(
        controller: controller,
        autoPlay: false,
        style: ConfettiStyle.burst,
        count: 30,
      )));
      await tester.pump();
      controller.trigger(at: const Offset(50, 60));
      await tester.pump(const Duration(milliseconds: 1));
      final particles = _engine(tester).burstEmitters.single.particles;
      expect(particles, hasLength(30));
      for (final p in particles) {
        expect((p.position - const Offset(50, 60)).distance, lessThan(12));
      }
    });
  });

  group('fireworks', () {
    testWidgets('the show launches shells in several colors', (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.fireworks(seed: 2)));
      await _run(tester, 6);
      final engine = _engine(tester);
      final colors = engine.burstEmitters
          .expand((e) => e.particles)
          .where((p) => p.trailEnabled)
          .map((p) => p.color)
          .toSet();
      expect(colors.length, greaterThanOrEqualTo(4));
    });

    testWidgets('autoPlay off + controller launches shells on demand',
        (tester) async {
      final controller = BurstEmitterController();
      await tester.pumpWidget(_host(ParticleEffect.fireworks(
        controller: controller,
        autoPlay: false,
        count: 25,
      )));
      await _run(tester, 2);
      expect(_alive(_engine(tester)), 0);
      controller.trigger(at: const Offset(120, 90));
      await tester.pump(const Duration(milliseconds: 1));
      final engine = _engine(tester);
      // 25 sparks + 1 flash, all starting at the requested point.
      expect(_alive(engine), 26);
      for (final p in engine.burstEmitters.expand((e) => e.particles)) {
        // One millisecond of flight at most.
        expect((p.position - const Offset(120, 90)).distance, lessThan(1));
      }
    });
  });

  group('network', () {
    testWidgets('connects dots and reacts to the pointer by default',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.network()));
      final engine = _engine(tester);
      expect(engine.connectDots, isTrue);
      expect(engine.interaction, isNotNull);
      expect(engine.boundType, BoundType.bounce);
    });

    testWidgets('interactive: false leaves taps for the widgets below',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        home: Stack(children: [
          Center(
            child: ElevatedButton(
                onPressed: () => taps++, child: const Text('below')),
          ),
          const Positioned.fill(
              child: ParticleEffect.network(interactive: false)),
        ]),
      ));
      await tester.tap(find.text('below'));
      expect(taps, 1);
    });
  });

  testWidgets('effects are overlays: taps reach the widgets underneath',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Stack(children: [
        Center(
          child:
              ElevatedButton(onPressed: () => taps++, child: const Text('pay')),
        ),
        const Positioned.fill(child: ParticleEffect.confetti()),
      ]),
    ));
    await _run(tester, 0.5);
    await tester.tap(find.text('pay'));
    expect(taps, 1);
  });

  testWidgets('an effect in a zero-size box builds nothing and does not throw',
      (tester) async {
    await tester
        .pumpWidget(_host(const ParticleEffect.snow(), size: Size.zero));
    expect(find.byType(Particles), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
