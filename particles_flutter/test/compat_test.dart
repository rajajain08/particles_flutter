// Behaviour that code written against 3.2.0 relies on, and the traps found
// in the second review of 3.5.0. One test per finding.
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

Widget _host(Widget child, {Size size = const Size(400, 300)}) => MaterialApp(
      home: Center(
        child: SizedBox(width: size.width, height: size.height, child: child),
      ),
    );

Future<void> _run(WidgetTester tester, double seconds) async {
  final ticks = (seconds * 30).round();
  for (var i = 0; i < ticks; i++) {
    await tester.pump(const Duration(microseconds: 33333));
  }
}

CircularParticle _dot({
  Offset velocity = Offset.zero,
  double? lifetime,
  Offset? at,
  Color color = Colors.white,
}) =>
    CircularParticle(
      radius: 2,
      color: color,
      velocity: velocity,
      lifetime: lifetime,
      startPosition: at,
    );

int _alive(BurstEmitter emitter) =>
    emitter.particles.where((p) => !p.isExpired).length;

/// Written the way a 3.2.0 user had to: overriding `emit` was the only way
/// to decide where particles are released.
class _RowEmitter extends Emitter {
  const _RowEmitter() : super(startPosition: Offset.zero);

  static int calls = 0;

  @override
  Future<void> emit(List<Particle> particles, List<Particle> render) async {
    calls++;
    for (var i = 0; i < particles.length; i++) {
      particles[i].updatePosition = Offset(10.0 + i * 10, 50);
      render.add(particles[i]);
    }
  }
}

class _WobblyTriangle extends TriangularParticle {
  _WobblyTriangle()
      : super(width: 8, height: 8, color: Colors.white, velocity: Offset.zero);

  int built = 0;

  @override
  Path getTrianglePath() {
    built++;
    return super.getTrianglePath();
  }
}

/// A recipe as people write it: the emitter is built inline, and the tap
/// handler also calls setState.
class _InlineSparks extends StatefulWidget {
  const _InlineSparks({required this.controller, this.color = Colors.amber});

  final BurstEmitterController controller;
  final Color color;

  @override
  State<_InlineSparks> createState() => _InlineSparksState();
}

class _InlineSparksState extends State<_InlineSparks> {
  int taps = 0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (details) {
        widget.controller.trigger(at: details.localPosition);
        setState(() => taps++);
      },
      child: Particles(
        particles: const [],
        burstEmitters: [
          BurstEmitter(
            controller: widget.controller,
            particleCount: 40,
            particleFactory: (_, __) =>
                _dot(lifetime: 1.2, color: widget.color),
          ),
        ],
      ),
    );
  }
}

void main() {
  group('Emitter', () {
    testWidgets('a subclass that overrides emit() still drives emission',
        (tester) async {
      _RowEmitter.calls = 0;
      final particles = [for (var i = 0; i < 5; i++) _dot()];
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        particleEmitter: const _RowEmitter(),
      )));
      await tester.pump(const Duration(milliseconds: 16));
      expect(_RowEmitter.calls, 1);
      expect(particles.map((p) => p.position.dx), [10, 20, 30, 40, 50]);
      expect(particles.every((p) => p.position.dy == 50), isTrue);
    });

    testWidgets('a plain emitter is released on the engine clock',
        (tester) async {
      final particles = [for (var i = 0; i < 6; i++) _dot()];
      Widget scene({required bool paused}) => _host(Particles(
            paused: paused,
            particles: particles,
            particleEmitter: const Emitter(
              startPosition: Offset(200, 150),
              delay: Duration(milliseconds: 100),
            ),
          ));
      await tester.pumpWidget(scene(paused: false));
      await _run(tester, 0.25);
      final painter = tester
          .widget<CustomPaint>(find.descendant(
              of: find.byType(Particles), matching: find.byType(CustomPaint)))
          .painter! as dynamic;
      final released = (painter.particles as List).length;
      expect(released, inInclusiveRange(2, 4));
      // Pausing the animation pauses emission too; no timers are left over.
      await tester.pumpWidget(scene(paused: true));
      await tester.pump(const Duration(seconds: 2));
      expect((painter.particles as List).length, released);
    });

    test('emit() called by hand still releases everything', () async {
      final particles = [for (var i = 0; i < 4; i++) _dot()];
      final render = <Particle>[];
      await const Emitter(startPosition: Offset(7, 9), clusterSize: 2)
          .emit(particles, render);
      expect(render, hasLength(4));
    });
  });

  group('BurstEmitter across rebuilds', () {
    testWidgets('inline emitters survive a setState in the tap handler',
        (tester) async {
      final controller = BurstEmitterController();
      await tester.pumpWidget(_host(_InlineSparks(controller: controller)));
      await tester.tapAt(const Offset(400, 300));
      await _run(tester, 0.2);

      BurstEmitter emitter() =>
          tester.widget<Particles>(find.byType(Particles)).burstEmitters.single;
      expect(_alive(emitter()), 40, reason: 'the burst fired');

      // More rebuilds while they fly: nothing is thrown away.
      final first = emitter();
      await tester.tapAt(const Offset(380, 280));
      await _run(tester, 0.2);
      expect(identical(emitter(), first), isFalse, reason: 'a new instance');
      expect(_alive(emitter()), 80);

      await _run(tester, 1.5);
      expect(_alive(emitter()), 0);
    });

    testWidgets('a trigger sent in the same build as a new emitter is kept',
        (tester) async {
      // The 3.2.0 pattern: something flips (a payment succeeds), build()
      // fires the controller, and the emitter list is built inline, so the
      // emitter that heard the trigger is replaced a moment later.
      for (final sameLength in [true, false]) {
        final controller = BurstEmitterController();
        Widget scene({required bool success}) => _host(Builder(
              key: ValueKey(sameLength),
              builder: (context) {
                if (success) controller.trigger();
                return Particles(
                  particles: const [],
                  burstEmitters: [
                    // With `sameLength` the new emitter takes over in place;
                    // otherwise the old ones are disposed and a new one
                    // attached.
                    for (var i = 0; i < (success || sameLength ? 1 : 2); i++)
                      BurstEmitter(
                        controller: controller,
                        particleCount: 5,
                        particleFactory: (_, __) => _dot(lifetime: 1),
                      ),
                  ],
                );
              },
            ));
        await tester.pumpWidget(scene(success: false));
        await _run(tester, 0.1);
        await tester.pumpWidget(scene(success: true));
        await tester.pump(const Duration(milliseconds: 16));
        final emitter = tester
            .widget<Particles>(find.byType(Particles))
            .burstEmitters
            .single;
        expect(_alive(emitter), 5, reason: 'sameLength: $sameLength');
      }
    });

    testWidgets('a rebuild does not restart an automatic schedule',
        (tester) async {
      var fired = 0;
      Widget scene() => _host(Particles(
            particles: const [],
            burstEmitters: [
              BurstEmitter(
                particleCount: 1,
                repeatCount: 0,
                initialDelay: const Duration(milliseconds: 500),
                repeatInterval: const Duration(seconds: 1),
                particleFactory: (_, __) {
                  fired++;
                  return _dot(lifetime: 0.2);
                },
              ),
            ],
          ));
      await tester.pumpWidget(scene());
      // Rebuild every frame for three seconds, as an animating parent would.
      for (var i = 0; i < 90; i++) {
        await tester.pumpWidget(scene());
        await tester.pump(const Duration(microseconds: 33333));
      }
      // 0.5 s, 1.5 s, 2.5 s. Restarting on every rebuild would give 0.
      expect(fired, 3);
    });

    testWidgets('a rebuilt emitter builds its own particles for new bursts',
        (tester) async {
      final controller = BurstEmitterController();
      await tester.pumpWidget(_host(_InlineSparks(controller: controller)));
      controller.trigger();
      await _run(tester, 0.2);
      await tester.pumpWidget(
          _host(_InlineSparks(controller: controller, color: Colors.red)));
      controller.trigger();
      await _run(tester, 0.2);
      final live = tester
          .widget<Particles>(find.byType(Particles))
          .burstEmitters
          .single
          .particles
          .where((p) => !p.isExpired)
          .toList();
      expect(live.where((p) => p.color == Colors.amber), hasLength(40),
          reason: 'the old burst keeps flying as it was');
      expect(live.where((p) => p.color == Colors.red), hasLength(40),
          reason: 'the new burst uses the new factory');
    });

    testWidgets('an emitter listed in two live engines advances once a frame',
        (tester) async {
      final emitter = BurstEmitter(
        controller: BurstEmitterController(),
        particleCount: 1,
        pattern: const DirectionalBurst(
            angle: 0, spreadVariance: 0, minSpeed: 100, maxSpeed: 100),
        particleFactory: (_, __) => _dot(lifetime: 10),
      );
      await tester.pumpWidget(MaterialApp(
        home: Row(children: [
          for (var i = 0; i < 2; i++)
            Expanded(
              child: Particles(particles: const [], burstEmitters: [emitter]),
            ),
        ]),
      ));
      await tester.pump(const Duration(milliseconds: 16));
      emitter.trigger(at: Offset.zero);
      await _run(tester, 1);
      // 100 px/s for one second, not two.
      expect(emitter.particles.single.position.dx, closeTo(100, 8));
    });

    test('particleCount: 0 fires nothing instead of asserting', () {
      final emitter = BurstEmitter(
        particleCount: 0,
        particleFactory: (_, __) => _dot(lifetime: 1),
      )
        ..initialize(const Size(100, 100))
        ..updateParticles(0.1, 100, 100, const Size(100, 100));
      expect(emitter.particles, isEmpty);
      expect(emitter.isIdle, isTrue);
    });
  });

  group('shapes and interaction', () {
    testWidgets('a TriangularParticle subclass draws its own path every frame',
        (tester) async {
      final triangle = _WobblyTriangle();
      await tester.pumpWidget(_host(Particles(particles: [triangle])));
      await _run(tester, 0.3);
      expect(triangle.built, greaterThan(5));
    });

    testWidgets('the cursor reaches as far as awayRadius by default',
        (tester) async {
      final particle = _dot(at: const Offset(200, 150));
      await tester.pumpWidget(_host(Particles(
        particles: [particle],
        interaction:
            const ParticleInteraction(awayRadius: 200, enableHover: true),
      )));
      await tester.pump(const Duration(milliseconds: 16));
      final origin = tester.getTopLeft(find.byType(Particles));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: origin + const Offset(40, 150));
      // 160 px from the particle: inside awayRadius, outside the old 80.
      await mouse.moveTo(origin + const Offset(40, 150));
      await _run(tester, 0.5);
      await mouse.moveTo(origin + const Offset(41, 150));
      await _run(tester, 0.5);
      expect(particle.position.dx, greaterThan(205));
      await mouse.removePointer();
    });

    testWidgets('a zero-lifetime particle is accepted and keeps respawning',
        (tester) async {
      final blink = _dot(lifetime: 0);
      await tester.pumpWidget(_host(Particles(
        particles: [blink],
        random: Random(1),
      )));
      final seen = <Offset>{};
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        seen.add(blink.position);
      }
      expect(seen.length, greaterThan(5));
      expect(tester.takeException(), isNull);
    });
  });

  group('hot reload', () {
    testWidgets('restarts the scene with the particles of the new build',
        (tester) async {
      var color = Colors.white;
      Widget scene() => _host(Builder(
            builder: (context) => Particles(
              particles: [for (var i = 0; i < 3; i++) _dot(color: color)],
            ),
          ));
      await tester.pumpWidget(scene());
      await _run(tester, 0.2);
      List<Particle> shown() => (tester
              .widget<CustomPaint>(find.descendant(
                  of: find.byType(Particles),
                  matching: find.byType(CustomPaint)))
              .painter! as dynamic)
          .particles as List<Particle>;
      expect(shown().every((p) => p.color == Colors.white), isTrue);

      // A plain rebuild keeps the scene...
      color = Colors.red;
      await tester.pumpWidget(scene());
      await tester.pump();
      expect(shown().every((p) => p.color == Colors.white), isTrue);

      // ...a hot reload starts it again from the edited code.
      // (What a hot reload does to the widget tree; the binding's own
      // reassembleApplication waits for a real frame, which the test clock
      // never delivers.)
      tester.binding.buildOwner!.reassemble(tester.binding.rootElement!);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(shown().every((p) => p.color == Colors.red), isTrue);
      expect(shown(), hasLength(3));
    });
  });
}
