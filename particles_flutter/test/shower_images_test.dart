// ConfettiStyle.rain, BurstEmitterController.clear, ImageParticle.load and
// ParticleEffect.images.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

/// A 2×1 opaque red PNG.
final Uint8List _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x02, 0x00, 0x00, 0x00, 0x7B, 0x40, 0xE8, 0xDD, 0x00, 0x00, 0x00,
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0x00,
  0x44, 0x00, 0x08, 0xFE, 0x01, 0xFF, 0xC6, 0x9E, 0x79, 0xF7, 0x00, 0x00,
  0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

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

/// Lets real image decoding finish, then rebuilds.
Future<void> _settleImages(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
  }
}

void main() {
  group('ConfettiStyle.rain', () {
    testWidgets('paper starts above the widget and showers down through it',
        (tester) async {
      var completed = 0;
      await tester.pumpWidget(_host(ParticleEffect.confetti(
        style: ConfettiStyle.rain,
        seed: 6,
        onComplete: () => completed++,
      )));
      await tester.pump(const Duration(milliseconds: 16));
      final engine = _engine(tester);
      expect(engine.clipBehavior, Clip.hardEdge,
          reason: 'the waiting paper must not show above the widget');
      final pieces = _live(engine);
      expect(pieces, hasLength(140));
      for (final piece in pieces) {
        expect(piece.position.dy, lessThan(10), reason: 'starts above');
        expect(piece.position.dx, inInclusiveRange(-5, 405));
      }

      // Pieces keep arriving for seconds rather than in one clump.
      final visibleAt = <int>[];
      for (var second = 0; second < 5; second++) {
        await _run(tester, 1);
        visibleAt.add(_live(engine)
            .where((p) => p.position.dy > 0 && p.position.dy < 300)
            .length);
      }
      expect(visibleAt.where((n) => n > 10).length, greaterThanOrEqualTo(3));
      for (final piece in _live(engine)) {
        expect(piece.currentVelocity.dy, greaterThan(0), reason: 'falling');
      }

      // Everything lives long enough to leave through the bottom.
      var diedOnScreen = 0;
      for (var i = 0; i < 300 && completed == 0; i++) {
        final before = _live(engine).toSet();
        await tester.pump(const Duration(microseconds: 33333));
        final after = _live(engine).toSet();
        diedOnScreen +=
            before.difference(after).where((p) => p.position.dy < 280).length;
      }
      expect(completed, 1);
      expect(diedOnScreen, lessThan(8));
    });

    testWidgets('a trigger starts another shower', (tester) async {
      final controller = BurstEmitterController();
      await tester.pumpWidget(_host(ParticleEffect.confetti(
        style: ConfettiStyle.rain,
        controller: controller,
        autoPlay: false,
        count: 30,
      )));
      await _run(tester, 0.2);
      expect(_live(_engine(tester)), isEmpty);
      controller.trigger();
      await _run(tester, 0.2);
      expect(_live(_engine(tester)), hasLength(30));
    });

    testWidgets('showConfetti can rain too', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showConfetti(context, style: ConfettiStyle.rain),
            child: const Text('Rain'),
          ),
        ),
      ));
      await tester.tap(find.text('Rain'));
      await tester.pump();
      expect(tester.widget<ParticleEffect>(find.byType(ParticleEffect)).style,
          ConfettiStyle.rain);
      await _run(tester, 14);
      expect(find.byType(ParticleEffect), findsNothing);
    });
  });

  group('clear', () {
    testWidgets('controller.clear removes what is on screen, now',
        (tester) async {
      final controller = BurstEmitterController();
      var completed = 0;
      await tester.pumpWidget(_host(ParticleEffect.confetti(
        controller: controller,
        autoPlay: true,
        onComplete: () => completed++,
      )));
      await _run(tester, 1);
      expect(_live(_engine(tester)), isNotEmpty);

      controller.clear();
      expect(_live(_engine(tester)), isEmpty);
      await tester.pump(const Duration(milliseconds: 16));
      expect(completed, 1, reason: 'an emptied canvas counts as finished');

      // Still usable afterwards.
      controller.trigger();
      await _run(tester, 0.2);
      expect(_live(_engine(tester)), isNotEmpty);
    });

    test('clear drops queued bursts but keeps the schedule', () {
      final emitter = BurstEmitter(
        particleCount: 4,
        repeatCount: 0,
        repeatInterval: const Duration(seconds: 1),
        particleFactory: (_, __) => CircularParticle(
          radius: 2,
          color: Colors.white,
          velocity: Offset.zero,
          lifetime: 5,
        ),
      )..initialize(const Size(100, 100));
      emitter.updateParticles(0.016, 100, 100, const Size(100, 100));
      expect(emitter.particles, hasLength(4));
      emitter
        ..trigger()
        ..clear();
      expect(emitter.particles, isEmpty);
      emitter.updateParticles(0.5, 100, 100, const Size(100, 100));
      expect(emitter.particles, isEmpty, reason: 'the queued burst is gone');
      emitter.updateParticles(0.6, 100, 100, const Size(100, 100));
      expect(emitter.particles, hasLength(4), reason: 'the schedule goes on');
    });
  });

  group('ImageParticle.load', () {
    testWidgets('decodes any ImageProvider into a ui.Image', (tester) async {
      late ui.Image image;
      await tester.runAsync(() async {
        image = await ImageParticle.loadImage(MemoryImage(_png));
      });
      expect(image.width, 2);
      expect(image.height, 1);
      final particle = ImageParticle(
        particleImage: image,
        width: 20,
        height: 10,
        color: Colors.white,
        velocity: Offset.zero,
      );
      final canvas = TestRecordingCanvas();
      particle.paint(canvas, Size.zero);
      expect(
        canvas.invocations.map((i) => i.invocation.memberName),
        contains(#drawImageRect),
      );
      image.dispose();
    });

    testWidgets('reports a broken image as an error', (tester) async {
      Object? error;
      await tester.runAsync(() async {
        try {
          await ImageParticle.loadImage(
              MemoryImage(Uint8List.fromList([1, 2, 3, 4])));
        } catch (e) {
          error = e;
        }
      });
      expect(error, isNotNull);
      // The framework also reports image decode failures on its own.
      tester.takeException();
    });
  });

  group('ParticleEffect.images', () {
    testWidgets('draws nothing while loading, then drifts the images',
        (tester) async {
      await tester.pumpWidget(_host(ParticleEffect.images(
        images: [MemoryImage(_png)],
        seed: 3,
        imageSize: 40,
      )));
      expect(find.byType(Particles), findsNothing, reason: 'still loading');
      // It already holds its space.
      expect(tester.getSize(find.byType(ParticleEffect)), const Size(400, 300));

      await _settleImages(tester);
      final particles = _engine(tester).particles;
      expect(particles, isNotEmpty);
      for (final p in particles) {
        expect(p, isA<ImageParticle>());
        final image = p as ImageParticle;
        // 2:1 image: proportions kept, longer side scaled around imageSize.
        expect(image.width / image.height, closeTo(2, 0.001));
        expect(image.width, inInclusiveRange(40 * 0.6, 40 * 1.4));
      }
      await _run(tester, 2);
      final meanVy =
          particles.map((p) => p.currentVelocity.dy).reduce((a, b) => a + b) /
              particles.length;
      expect(meanVy, greaterThan(15), reason: 'falling by default');
      expect(tester.takeException(), isNull);

      // Tearing down releases the images without complaint.
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });

    testWidgets('rising floats them up; new images reload the scene',
        (tester) async {
      await tester.pumpWidget(_host(ParticleEffect.images(
        images: [MemoryImage(_png)],
        rising: true,
        count: 5,
      )));
      await _settleImages(tester);
      final first = _engine(tester).particles;
      expect(first, hasLength(5));
      expect(first.every((p) => p.velocity.dy < 0), isTrue);

      // An equal provider list changes nothing...
      await tester.pumpWidget(_host(ParticleEffect.images(
        images: [MemoryImage(_png)],
        rising: true,
        count: 5,
      )));
      await tester.pump();
      expect(_engine(tester).particles, same(first));

      // ...a different one loads again and starts a new scene.
      await tester.pumpWidget(_host(ParticleEffect.images(
        images: [MemoryImage(_png, scale: 2)],
        rising: true,
        count: 5,
      )));
      await _settleImages(tester);
      expect(_engine(tester).particles, isNot(same(first)));
      expect(_engine(tester).particles, hasLength(5));
    });

    testWidgets('a broken image is reported and skipped, not fatal',
        (tester) async {
      await tester.pumpWidget(_host(ParticleEffect.images(
        images: [
          MemoryImage(Uint8List.fromList([9, 9, 9])),
          MemoryImage(_png),
        ],
        count: 4,
      )));
      await _settleImages(tester);
      // Reported once (by this package and/or the image pipeline)...
      Object? reported;
      do {
        final next = tester.takeException();
        if (next == null) break;
        reported = next;
      } while (true);
      expect(reported, isNotNull);
      // ...and the good image still shows.
      expect(_engine(tester).particles, hasLength(4));
    });

    testWidgets('no images at all builds an empty, harmless effect',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.images(images: [])));
      await _settleImages(tester);
      await _run(tester, 0.5);
      expect(tester.takeException(), isNull);
    });

    testWidgets('removed before loading finishes: nothing leaks or throws',
        (tester) async {
      await tester.pumpWidget(
          _host(ParticleEffect.images(images: [MemoryImage(_png)])));
      await tester.pumpWidget(const SizedBox());
      await _settleImages(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
