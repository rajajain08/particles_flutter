// One test per defect found in the third review (the overlay functions, the
// new effects, wrapping a child, live option changes).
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

CircularParticle _dot({double? lifetime, Offset velocity = Offset.zero}) =>
    CircularParticle(
      radius: 2,
      color: Colors.white,
      velocity: velocity,
      lifetime: lifetime,
    );

/// A pay button written the obvious way: shapes built inline, and the tap
/// handler both rebuilds and fires.
class _ShapedPayButton extends StatefulWidget {
  const _ShapedPayButton();

  @override
  State<_ShapedPayButton> createState() => _ShapedPayButtonState();
}

class _ShapedPayButtonState extends State<_ShapedPayButton> {
  final _confetti = BurstEmitterController();
  int paid = 0;

  @override
  Widget build(BuildContext context) {
    return ParticleEffect.confetti(
      controller: _confetti,
      shapes: [ParticlePaths.star(radius: 7)],
      count: 30,
      child: Center(
        child: FilledButton(
          onPressed: () {
            setState(() => paid++);
            _confetti.trigger();
          },
          child: Text('Pay $paid'),
        ),
      ),
    );
  }
}

class _CelebrateOnOpen extends StatefulWidget {
  const _CelebrateOnOpen();

  @override
  State<_CelebrateOnOpen> createState() => _CelebrateOnOpenState();
}

class _CelebrateOnOpenState extends State<_CelebrateOnOpen> {
  @override
  void initState() {
    super.initState();
    showConfetti(context, count: 10);
  }

  @override
  Widget build(BuildContext context) => const Text('Order placed');
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int value = 0;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => setState(() => value++),
        child: Text('count $value'),
      );
}

void main() {
  group('autoPlay', () {
    testWidgets('a controller means "I will say when"', (tester) async {
      final controller = BurstEmitterController();
      for (final effect in [
        ParticleEffect.confetti(controller: controller, count: 10),
        ParticleEffect.fireworks(controller: controller, count: 10),
        ParticleEffect.hearts(controller: controller),
        ParticleEffect.emoji(emojis: const ['x'], controller: controller),
      ]) {
        expect(effect.autoPlay, isFalse);
        await tester
            .pumpWidget(_host(KeyedSubtree(key: UniqueKey(), child: effect)));
        await _run(tester, 1);
        expect(_engine(tester).particles, isEmpty);
        expect(_live(_engine(tester)), isEmpty, reason: 'nothing by itself');
      }
      expect(const ParticleEffect.confetti().autoPlay, isTrue);
      expect(const ParticleEffect.fireworks().autoPlay, isTrue);
      expect(const ParticleEffect.hearts().autoPlay, isTrue);
      expect(const ParticleEffect.emoji(emojis: ['x']).autoPlay, isTrue);
      expect(
        ParticleEffect.confetti(controller: controller, autoPlay: true)
            .autoPlay,
        isTrue,
      );
    });
  });

  group('live option changes', () {
    testWidgets('shapes built inline do not restart the confetti',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(home: _ShapedPayButton()));
      await tester.tap(find.text('Pay 0'));
      await _run(tester, 0.3);
      expect(find.text('Pay 1'), findsOneWidget);
      expect(_live(_engine(tester)), hasLength(30));
      // More rebuilds while it flies.
      final first = _engine(tester).burstEmitters;
      await tester.tap(find.text('Pay 1'));
      await _run(tester, 0.3);
      expect(_engine(tester).burstEmitters, same(first),
          reason: 'the scene was not rebuilt');
      expect(_live(_engine(tester)), hasLength(60));
    });

    testWidgets('changing colors recolors snow where it is', (tester) async {
      Widget snow(Color color) => _host(ParticleEffect.snow(
            seed: 3,
            colors: [color],
          ));
      await tester.pumpWidget(snow(Colors.white));
      await _run(tester, 1);
      final list = _engine(tester).particles;
      final positions = [for (final p in list) p.position];
      final state = tester.state(find.byType(Particles));

      await tester.pumpWidget(snow(const Color(0xFFFF0000)));
      await tester.pump();
      expect(tester.state(find.byType(Particles)), same(state),
          reason: 'the engine kept running');
      expect(_engine(tester).particles, same(list));
      expect([for (final p in list) p.position], positions,
          reason: 'no flake jumped');
      for (final p in list) {
        expect(p.color.r, closeTo(1, 0.001));
        expect(p.color.g, closeTo(0, 0.001));
      }
      await _run(tester, 0.5);
      expect(tester.takeException(), isNull);
    });

    testWidgets('changing count adds or removes flakes without a restart',
        (tester) async {
      Widget snow(int count) =>
          _host(ParticleEffect.snow(seed: 3, count: count));
      await tester.pumpWidget(snow(50));
      await _run(tester, 0.5);
      final list = _engine(tester).particles;
      final kept = [for (final p in list.take(20)) p.position];

      await tester.pumpWidget(snow(120));
      await tester.pump();
      expect(_engine(tester).particles, same(list));
      expect(list, hasLength(120));
      for (final p in list) {
        expect(p.position.dx, inInclusiveRange(0, 400));
        expect(p.position.dy, inInclusiveRange(0, 300));
      }
      expect([for (final p in list.take(20)) p.position], kept);

      await tester.pumpWidget(snow(20));
      await tester.pump();
      expect(list, hasLength(20));
      await _run(tester, 0.5);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a running fireworks show keeps its beat when colors change',
        (tester) async {
      Widget show(List<Color> colors) =>
          _host(ParticleEffect.fireworks(seed: 4, colors: colors, count: 12));
      await tester.pumpWidget(show(const [Colors.red, Colors.green]));
      await _run(tester, 1.2);
      final before = _live(_engine(tester)).length;
      expect(before, greaterThan(0));
      await tester.pumpWidget(show(const [Colors.blue, Colors.yellow]));
      await tester.pump(const Duration(milliseconds: 16));
      expect(_live(_engine(tester)).length, greaterThanOrEqualTo(before - 1),
          reason: 'shells in the air were not thrown away');
      await _run(tester, 3);
      expect(_live(_engine(tester)), isNotEmpty, reason: 'the show goes on');
    });

    testWidgets('a new seed, or a hot reload, starts the effect over',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.snow(seed: 1)));
      await _run(tester, 0.3);
      final first = tester.state(find.byType(Particles));
      await tester.pumpWidget(_host(const ParticleEffect.snow(seed: 2)));
      await tester.pump();
      final second = tester.state(find.byType(Particles));
      expect(second, isNot(same(first)));
      tester.binding.buildOwner!.reassemble(tester.binding.rootElement!);
      await tester.pump();
      expect(tester.state(find.byType(Particles)), isNot(same(second)));
    });
  });

  group('size', () {
    testWidgets('an effect first laid out tiny grows its scene with the canvas',
        (tester) async {
      Widget snow(double height) => MaterialApp(
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 800,
                height: height,
                child: const ParticleEffect.snow(seed: 2),
              ),
            ),
          );
      await tester.pumpWidget(snow(4));
      await tester.pump();
      final tiny = _engine(tester).particles.length;
      await tester.pumpWidget(snow(600));
      await tester.pump();
      expect(_engine(tester).particles.length, greaterThan(tiny * 2));
      for (final p in _engine(tester).particles.skip(tiny)) {
        expect(p.position.dy, inInclusiveRange(0, 600));
      }
    });

    testWidgets('a canvas that opens gradually is noticed too', (tester) async {
      Widget snow(double height) => MaterialApp(
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 800,
                height: height,
                child: const ParticleEffect.snow(seed: 2),
              ),
            ),
          );
      await tester.pumpWidget(snow(4));
      await tester.pump();
      final tiny = _engine(tester).particles.length;
      // An expanding panel: a few pixels more on every frame.
      for (var height = 10.0; height <= 600; height += 10) {
        await tester.pumpWidget(snow(height));
        await tester.pump(const Duration(milliseconds: 16));
      }
      final grown = _engine(tester).particles.length;
      // What an effect that starts at full size gets.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(snow(600));
      await tester.pump();
      final ideal = _engine(tester).particles.length;
      expect(tiny, lessThan(ideal ~/ 3));
      // The scene follows the canvas in steps (when it doubles), so it is
      // never more than a factor of two behind.
      expect(grown, greaterThan(ideal ~/ 2));
      expect(grown, lessThanOrEqualTo(ideal));
    });

    testWidgets('a confetti shower covers the canvas it has now',
        (tester) async {
      final controller = BurstEmitterController();
      Widget rain(Size size) => MaterialApp(
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox.fromSize(
                size: size,
                child: ParticleEffect.confetti(
                  controller: controller,
                  style: ConfettiStyle.rain,
                  count: 200,
                  seed: 5,
                ),
              ),
            ),
          );
      await tester.pumpWidget(rain(const Size(300, 500)));
      await tester.pump();
      await tester.pumpWidget(rain(const Size(780, 400)));
      await tester.pump();
      controller.trigger();
      await tester.pump(const Duration(milliseconds: 16));
      final xs = [for (final p in _live(_engine(tester))) p.position.dx];
      expect(xs, hasLength(200));
      expect(xs.reduce((a, b) => a < b ? a : b), lessThan(60));
      expect(xs.reduce((a, b) => a > b ? a : b), greaterThan(720));
    });

    testWidgets('a shower lasts about as long on a wide canvas as a narrow one',
        (tester) async {
      Future<double> lastArrival(Size size) async {
        await tester.pumpWidget(MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox.fromSize(
              size: size,
              child: ParticleEffect.confetti(
                key: UniqueKey(),
                style: ConfettiStyle.rain,
                seed: 6,
              ),
            ),
          ),
        ));
        var last = 0.0;
        for (var i = 0; i < 360; i++) {
          await tester.pump(const Duration(microseconds: 33333));
          final waiting =
              _live(_engine(tester)).where((p) => p.position.dy < 0);
          if (waiting.isNotEmpty) last = (i + 1) / 30;
        }
        return last;
      }

      final narrow = await lastArrival(const Size(300, 580));
      final wide = await lastArrival(const Size(790, 580));
      expect(narrow, inInclusiveRange(1.5, 5));
      expect(wide, closeTo(narrow, 0.8));
    });
  });

  group('counts', () {
    testWidgets('zero is nothing, everywhere, without errors', (tester) async {
      final controller = BurstEmitterController();
      for (final effect in <Widget>[
        const ParticleEffect.snow(count: 0),
        const ParticleEffect.hearts(count: 0),
        const ParticleEffect.embers(count: 0),
        const ParticleEffect.shootingStars(count: 0),
        const ParticleEffect.fireworks(count: 0),
        const ParticleEffect.confetti(count: 0),
        const ParticleEffect.confetti(count: 0, style: ConfettiStyle.burst),
        const ParticleEffect.confetti(count: 0, style: ConfettiStyle.rain),
        ParticleEffect.hearts(controller: controller, popCount: 0),
      ]) {
        await tester
            .pumpWidget(_host(KeyedSubtree(key: UniqueKey(), child: effect)));
        controller.trigger();
        await _run(tester, 0.5);
        expect(tester.takeException(), isNull, reason: '$effect');
        final engine =
            find.byType(Particles).evaluate().isEmpty ? null : _engine(tester);
        if (engine != null) {
          expect(engine.particles, isEmpty);
          expect(_live(engine), isEmpty);
        }
      }
    });

    testWidgets('an odd count is not rounded down', (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.confetti(count: 141)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(_live(_engine(tester)), hasLength(141));
    });

    test('a negative count is rejected', () {
      expect(() => ParticleEffect.snow(count: -1), throwsAssertionError);
    });

    testWidgets('fireworks keep every shell that is still in the air',
        (tester) async {
      final shells = BurstEmitterController();
      await tester.pumpWidget(
          _host(ParticleEffect.fireworks(controller: shells, count: 70)));
      await tester.pump();
      // Four quick taps: no spark may be taken from a shell that is still
      // bright to feed the next one.
      for (var i = 0; i < 4; i++) {
        shells.trigger(at: Offset(100.0 + i * 60, 100));
        await _run(tester, 0.25);
      }
      final sparks = _live(_engine(tester))
          .where((p) => p.lifetime != null && p.lifetime! > 1)
          .length;
      expect(sparks, 4 * 70);
    });
  });

  group('wrapping a child', () {
    testWidgets('a network over a child leaves every tap to the child',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        home: ParticleEffect.network(
          child: Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => taps++,
                child: const Text('Sign in'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Sign in'));
      expect(taps, 1);
      expect(_engine(tester).interaction, isNull);
      // Behind the child it reacts to the pointer wherever it shows.
      await tester.pumpWidget(const MaterialApp(
        home: ParticleEffect.network(behind: true, child: SizedBox.expand()),
      ));
      expect(_engine(tester).interaction, isNotNull);
    });

    testWidgets('flipping behind keeps the child and the engine alive',
        (tester) async {
      Widget wrapped({required bool behind, bool withChild = true}) =>
          _host(ParticleEffect.snow(
            seed: 1,
            behind: behind,
            child: withChild ? const _Counter() : null,
          ));
      await tester.pumpWidget(wrapped(behind: false));
      await tester.tap(find.text('count 0'));
      await tester.pump();
      final engine = tester.state(find.byType(Particles));

      await tester.pumpWidget(wrapped(behind: true));
      await tester.pump();
      expect(find.text('count 1'), findsOneWidget,
          reason: 'the child kept its State');
      expect(tester.state(find.byType(Particles)), same(engine));

      // The child going away (and coming back) does not restart the snow.
      await tester.pumpWidget(wrapped(behind: true, withChild: false));
      await tester.pump();
      expect(tester.state(find.byType(Particles)), same(engine));
      await tester.pumpWidget(wrapped(behind: false));
      await tester.pump();
      expect(tester.state(find.byType(Particles)), same(engine));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a wrapped child can sit in a baseline-aligned, intrinsic row',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Center(
          child: IntrinsicHeight(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('Total'),
                ParticleEffect.sparkles(child: Text('99')),
              ],
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
      expect(find.text('99'), findsOneWidget);
    });
  });

  group('overlay', () {
    testWidgets('showConfetti works from initState', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: _CelebrateOnOpen()));
      expect(tester.takeException(), isNull);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(ParticleEffect), findsOneWidget);
      expect(_live(_engine(tester)), hasLength(10));
      await _run(tester, 6);
      expect(find.byType(ParticleEffect), findsNothing);
    });

    testWidgets('an on-demand effect stays for its duration, not one pop',
        (tester) async {
      final likes = BurstEmitterController();
      ParticleOverlayHandle? handle;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => handle = showParticleEffect(
              context,
              ParticleEffect.hearts(controller: likes),
              duration: const Duration(seconds: 20),
            ),
            child: const Text('Go live'),
          ),
        ),
      ));
      await tester.tap(find.text('Go live'));
      await tester.pump();
      likes.trigger();
      await _run(tester, 4);
      expect(_live(_engine(tester)), isEmpty, reason: 'the pop is over');
      expect(handle!.isActive, isTrue);
      expect(find.byType(ParticleEffect), findsOneWidget);
      // ...and it is still there for the next like.
      likes.trigger();
      await _run(tester, 0.2);
      expect(_live(_engine(tester)), hasLength(6));
      handle!.dismiss(fade: false);
      await tester.pump();
    });

    testWidgets('tearing the Overlay down disposes the entry and settles done',
        (tester) async {
      ParticleOverlayHandle? handle;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => handle = showConfetti(context),
            child: const Text('Go'),
          ),
        ),
      ));
      await tester.tap(find.text('Go'));
      await _run(tester, 0.3);
      await tester.pumpWidget(const SizedBox());
      expect(handle!.isActive, isFalse);
      await expectLater(handle!.done, completes);
      expect(tester.takeException(), isNull);
    });

    testWidgets('slow motion is not cut off by the safety net', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showConfetti(context, speed: 0.1, count: 10),
            child: const Text('Go'),
          ),
        ),
      ));
      await tester.tap(find.text('Go'));
      await tester.pump();
      // At a tenth of the speed the paper is in the air for up to 50 s.
      await _run(tester, 36);
      expect(find.byType(ParticleEffect), findsOneWidget);
      expect(_live(_engine(tester)), isNotEmpty);
      await _run(tester, 16);
      expect(find.byType(ParticleEffect), findsNothing);
    });

    testWidgets('a point with a style that cannot use it is an error',
        (tester) async {
      late BuildContext saved;
      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (context) {
          saved = context;
          return const SizedBox();
        }),
      ));
      expect(
        () => showConfetti(saved,
            at: const Offset(10, 10), style: ConfettiStyle.rain),
        throwsAssertionError,
      );
    });
  });

  group('engine', () {
    testWidgets('a burst that lives less than a frame still completes',
        (tester) async {
      var completed = 0;
      final controller = BurstEmitterController();
      await tester.pumpWidget(_host(Particles(
        particles: const [],
        burstEmitters: [
          BurstEmitter(
            controller: controller,
            particleCount: 3,
            particleFactory: (_, __) => _dot(lifetime: 0.01),
          ),
        ],
        onBurstsComplete: () => completed++,
      )));
      await _run(tester, 0.2);
      controller.trigger();
      await _run(tester, 0.2);
      expect(completed, 1);
    });

    testWidgets('clear() repaints a paused scene', (tester) async {
      final controller = BurstEmitterController();
      final emitter = BurstEmitter(
        controller: controller,
        particleCount: 5,
        particleFactory: (_, __) => _dot(lifetime: 10),
      );
      Widget scene({required bool paused}) => _host(Particles(
            paused: paused,
            particles: const [],
            burstEmitters: [emitter],
          ));
      await tester.pumpWidget(scene(paused: false));
      controller.trigger();
      await _run(tester, 0.2);
      await tester.pumpWidget(scene(paused: true));
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
      controller.clear();
      expect(emitter.particles, isEmpty);
      expect(tester.binding.hasScheduledFrame, isTrue);
    });

    testWidgets('re-keying with the same trailed particles draws no streaks',
        (tester) async {
      final particles = [
        for (var i = 0; i < 20; i++)
          CircularParticle(
            radius: 2,
            color: Colors.white,
            velocity: const Offset(40, 0),
            trailEnabled: true,
            trailLength: 8,
          ),
      ];
      Widget scene(int key) => _host(Particles(
            key: ValueKey(key),
            particles: particles,
            boundType: BoundType.wrapAround,
          ));
      await tester.pumpWidget(scene(0));
      await _run(tester, 0.5);
      expect(particles.first.trailCount, greaterThan(3));
      await tester.pumpWidget(scene(1));
      // Scattered afresh: nothing of the old trail may be left.
      for (final p in particles) {
        expect(p.trailCount, 0);
      }
    });

    test('BurstEmitter.area spawns each particle at its own point', () {
      final emitter = BurstEmitter(
        controller: BurstEmitterController(),
        area: (size) => Rect.fromLTWH(0, -20, size.width, 10),
        particleCount: 50,
        pattern: const RadialBurst(minSpeed: 0, maxSpeed: 0),
        particleFactory: (_, __) => _dot(lifetime: 5),
      )..initialize(const Size(300, 200));
      emitter
        ..trigger()
        ..updateParticles(0, 300, 200, const Size(300, 200));
      final xs = {for (final p in emitter.particles) p.position.dx.round()};
      expect(xs.length, greaterThan(30), reason: 'spread out, not one point');
      for (final p in emitter.particles) {
        expect(p.position.dx, inInclusiveRange(0, 300));
        expect(p.position.dy, inInclusiveRange(-20, -10));
      }
      // A burst sent to a point still starts there.
      emitter
        ..clear()
        ..trigger(at: const Offset(7, 9))
        ..updateParticles(0, 300, 200, const Size(300, 200));
      expect(emitter.particles.every((p) => p.position == const Offset(7, 9)),
          isTrue);
      // The factory spelling takes it too.
      expect(
        Emitter.burst(
          area: (size) => Offset.zero & size,
          particleCount: 1,
          particleFactory: (_, __) => _dot(lifetime: 1),
        ).area,
        isNotNull,
      );
    });
  });
}
