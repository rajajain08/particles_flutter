// What a batch has to put up with: particles without a size, positions
// that are not numbers, and a paint that ends in an exception. None of it
// may throw, cost the particles that are fine their place in the batch,
// or turn up in another widget's picture.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';
import 'package:particles_flutter/src/component/particle_line.dart';
import 'package:particles_flutter/src/painters/image_atlas.dart';
import 'package:particles_flutter/src/painters/particle_painter.dart';
import 'package:particles_flutter/src/painters/sprite_batch.dart';

import 'support/painters.dart';
import 'support/pictures.dart';

Offset _cell(int i) => Offset(14.0 + (i % 8) * 30, 14.0 + (i ~/ 8) * 30);

CircularParticle _dot(int i, {double radius = 3, double glow = 0}) =>
    CircularParticle(
      radius: radius,
      glowSigma: glow,
      color: Colors.white,
      velocity: Offset.zero,
      startPosition: _cell(i),
    );

RectangularParticle _box(int i, {double width = 6, double height = 8}) =>
    RectangularParticle(
      width: width,
      height: height,
      color: Colors.white,
      velocity: Offset.zero,
      startPosition: _cell(i),
    )..rotation = i * 0.3;

ConfettiParticle _piece(int i, {double width = 6, double height = 8}) =>
    ConfettiParticle(
      width: width,
      height: height,
      flipSpeed: 0,
      color: Colors.white,
      velocity: Offset.zero,
      startPosition: _cell(i),
    )..rotation = i * 0.3;

TextParticle _letter(int i) => TextParticle(
      text: 'A',
      fontSize: 14,
      velocity: Offset.zero,
      startPosition: _cell(i),
    );

/// A canvas that gives up in the middle of a paint: its [failAt]th call of
/// `drawLine` throws.
class _FailingCanvas extends TestRecordingCanvas {
  _FailingCanvas(this.failAt);

  final int failAt;
  int _lines = 0;

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) {
    if (++_lines == failAt) throw StateError('the canvas gave up');
  }
}

/// A burst of sixty [particle]s with trails, a few frames into its flight,
/// and the painter that draws it.
Future<ParticlePainter> _burstWithTrails(
  WidgetTester tester,
  Particle Function() particle, {
  BlendMode blendMode = BlendMode.srcOver,
}) async {
  final controller = BurstEmitterController();
  await tester.pumpWidget(host(Particles(
    key: UniqueKey(),
    blendMode: blendMode,
    particles: const [],
    burstEmitters: [
      BurstEmitter(
        controller: controller,
        particleCount: 60,
        enableTrails: true,
        particleFactory: (_, __) => particle(),
      ),
    ],
  )));
  controller.trigger();
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  return tester
      .widget<CustomPaint>(find.descendant(
        of: find.byType(Particles),
        matching: find.byType(CustomPaint),
      ))
      .painter! as ParticlePainter;
}

void main() {
  group('a particle without a size', () {
    testWidgets('a glow around a radius of zero is not drawn, and not an error',
        (tester) async {
      for (final soft in [false, true]) {
        await tester.pumpWidget(host(Particles(
          key: ValueKey(soft),
          particles: [
            for (var i = 0; i < 40; i++)
              if (soft)
                CircularParticle.soft(
                  radius: 0,
                  color: Colors.white,
                  velocity: Offset.zero,
                  startPosition: _cell(i),
                )
              else
                _dot(i, radius: 0, glow: 4),
          ],
        )));
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull, reason: 'soft: $soft');
        expect(drawing(paintCalls(tester)), isEmpty, reason: 'soft: $soft');
      }
    });

    testWidgets('fire, smoke and bokeh at a scale of zero do not throw',
        (tester) async {
      for (final effect in const [
        ParticleEffect.fire(scale: 0, seed: 1),
        ParticleEffect.smoke(scale: 0, seed: 1),
        ParticleEffect.bokeh(scale: 0, seed: 1),
      ]) {
        await tester.pumpWidget(MaterialApp(
          home: SizedBox(
            width: 800,
            height: 600,
            child: KeyedSubtree(key: UniqueKey(), child: effect),
          ),
        ));
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(tester.takeException(), isNull, reason: '$effect, frame $i');
        }
      }
    });

    test('is left out of the batch; the others stay in it', () {
      for (final (name, odd) in [
        ('no radius, a glow', _dot(35, radius: 0, glow: 4)),
        ('no radius', _dot(35, radius: 0)),
        ('a negative radius', _dot(35, radius: -3)),
        ('a negative radius, a glow', _dot(35, radius: -3, glow: 4)),
        ('a radius that is not a number', _dot(35, radius: double.nan)),
        ('a scale of zero', _dot(35)..updateCurrentScale = 0),
      ]) {
        final particles = <Particle>[
          for (var i = 0; i < 40; i++) i == 35 ? odd : _dot(i),
        ];
        final calls =
            record(ParticlePainter(particles: particles, lines: const []));
        expect(atlasSizes(calls), [39], reason: name);
      }
    });

    testWidgets('shows nothing in a batch, as it shows nothing on its own',
        (tester) async {
      // Every fifth one has no size; the reference has an invisible
      // particle in its place.
      List<Particle> scene({required bool withOdd}) => [
            for (var i = 0; i < 40; i++)
              if (i % 5 == 3)
                if (withOdd)
                  [
                    _box(i, width: 0),
                    _box(i, height: 0),
                    _piece(i, width: 0),
                    _box(i, width: double.nan),
                    _dot(i, radius: 0, glow: 4),
                    _dot(i, radius: -4),
                    _dot(i, radius: -4, glow: 3),
                    _dot(i, radius: double.nan, glow: 3),
                  ][i ~/ 5]
                else
                  _box(i)..updateCurrentOpacity = 0
              else
                [_box(i), _piece(i), _dot(i, glow: 2)][i % 3],
          ];
      final plain = await shoot(
          tester,
          ParticlePainter(
              particles: scene(withOdd: false),
              lines: const [],
              batched: false));
      final batched = await shoot(tester,
          ParticlePainter(particles: scene(withOdd: true), lines: const []));
      final d = await compare(tester, plain, batched);
      expect(d.lit, greaterThan(3000), reason: 'something was drawn');
      expect(d.mean, lessThan(1), reason: '$d');
      expect(d.brightnessChange.abs(), lessThan(0.02), reason: '$d');
    });

    test('every blur ratio has a halo, whatever it is', () {
      int nearest(double ratio) {
        var best = 0;
        for (var level = 1; level < SpriteSheet.glowLevels; level++) {
          if ((ratio / SpriteSheet.glowRatio(level) - 1).abs() <
              (ratio / SpriteSheet.glowRatio(best) - 1).abs()) {
            best = level;
          }
        }
        return best;
      }

      for (var ratio = 0.01; ratio < 20; ratio *= 1.013) {
        final level = SpriteSheet.glowLevelFor(ratio);
        // Nearest on a logarithmic scale; one level off is as near where
        // two are equally far.
        expect((level - nearest(ratio)).abs(), lessThanOrEqualTo(1),
            reason: 'ratio $ratio');
      }
      const last = SpriteSheet.glowLevels - 1;
      expect(SpriteSheet.glowLevelFor(0), 0);
      expect(SpriteSheet.glowLevelFor(-1), 0);
      expect(SpriteSheet.glowLevelFor(double.negativeInfinity), 0);
      // Nothing over nothing: a soft particle with a radius of zero.
      expect(SpriteSheet.glowLevelFor(double.nan), 0);
      // Something over nothing: a glow around a radius of zero.
      expect(SpriteSheet.glowLevelFor(double.infinity), last);
      expect(SpriteSheet.glowLevelFor(1e300), last);
      expect(SpriteSheet.glowLevelFor(5e-324), 0);
    });

    test('an opacity that is not a number is no opacity', () {
      final particles = <Particle>[
        for (var i = 0; i < 40; i++) _dot(i),
        for (var i = 0; i < 40; i++) _letter(i),
      ];
      particles[7].updateCurrentOpacity = double.nan;
      particles[47].updateCurrentOpacity = double.nan;
      addTearDown(() => ImageAtlas.release(particles));
      final painter = ParticlePainter(particles: particles, lines: const []);
      record(painter);
      final calls = record(painter);
      expect(drawing(calls), [#drawRawAtlas, #drawVertices]);
      final colors = calls
          .singleWhere((c) => c.invocation.memberName == #drawRawAtlas)
          .invocation
          .positionalArguments[3] as Int32List;
      expect(colors[7].toUnsigned(32) >> 24, 0);
      expect(colors[8].toUnsigned(32) >> 24, 255);

      // Nor does it stop the lines that take their color from it.
      const style = ConnectionStyle(maxDistance: 400);
      final calls2 = record(ParticlePainter(particles: const [], lines: [
        for (var i = 0; i < 30; i++)
          ParticleLine(particles[i], particles[i + 1], 30, style),
      ]));
      expect(drawing(calls2), [#drawVertices]);
    });
  });

  group('a position that is not a number', () {
    // Sixty particles on a canvas, drawn one by one; then the same with
    // one more in their middle that is nowhere, batched. The one more is
    // not drawn either way, so the pictures are the same — unless it
    // takes the batch, or the rest of it, along.
    Future<void> expectOnlyTheOddOneMissing(
      WidgetTester tester,
      Particle Function(int i) particle, {
      required void Function(Particle p) spoil,
      int paints = 1,
      String? reason,
    }) async {
      final sound = <Particle>[for (var i = 0; i < 40; i++) particle(i)];
      final spoilt = <Particle>[
        for (var i = 0; i < 20; i++) particle(i),
        particle(20),
        for (var i = 20; i < 40; i++) particle(i),
      ];
      spoil(spoilt[20]);
      final plain = await shoot(tester,
          ParticlePainter(particles: sound, lines: const [], batched: false));
      final batched = await shoot(
          tester, ParticlePainter(particles: spoilt, lines: const []),
          paints: paints);
      ImageAtlas.release(spoilt);
      final d = await compare(tester, plain, batched);
      expect(d.lit, greaterThan(1500), reason: 'something was drawn');
      expect(d.brightnessChange.abs(), lessThan(0.03), reason: '$reason: $d');
      expect(d.mean / d.brightnessA, lessThan(0.2), reason: '$reason: $d');
    }

    const nowhere = [
      Offset(double.nan, 40),
      Offset(40, double.nan),
      Offset(double.infinity, 40),
      Offset(40, double.negativeInfinity),
      Offset(double.infinity, double.negativeInfinity),
      // Numbers still, but not in the 32 bits a batch hands them over in.
      Offset(3.5e38, 40),
      Offset(40, -1e300),
    ];

    testWidgets('does not empty a batch of rectangles and confetti',
        (tester) async {
      for (final at in nowhere) {
        await expectOnlyTheOddOneMissing(
          tester,
          (i) => i.isEven ? _box(i) : _piece(i),
          spoil: (p) => p.position = at,
          reason: 'at $at',
        );
      }
    });

    testWidgets('does not empty a batch that has circles and halos in it',
        (tester) async {
      for (final at in nowhere) {
        await expectOnlyTheOddOneMissing(
          tester,
          (i) => i % 4 == 0 ? _box(i) : _dot(i, glow: i.isEven ? 3 : 0),
          spoil: (p) => p.position = at,
          reason: 'at $at',
        );
      }
    });

    testWidgets('does not cut a batch of circles short', (tester) async {
      for (final at in nowhere) {
        await expectOnlyTheOddOneMissing(
          tester,
          (i) => _dot(i, glow: i % 3 == 0 ? 3 : 0),
          spoil: (p) => p.position = at,
          reason: 'at $at',
        );
      }
    });

    testWidgets('does not empty a batch of text', (tester) async {
      for (final at in nowhere) {
        await expectOnlyTheOddOneMissing(
          tester,
          _letter,
          spoil: (p) => p.position = at,
          paints: 2,
          reason: 'at $at',
        );
      }
    });

    testWidgets('nor does an angle or a scale that is not one', (tester) async {
      await expectOnlyTheOddOneMissing(
        tester,
        (i) => i.isEven ? _box(i) : _piece(i),
        spoil: (p) => p.rotation = double.nan,
        reason: 'rotation',
      );
      for (final scale in [double.infinity, double.nan, 1e38]) {
        await expectOnlyTheOddOneMissing(
          tester,
          _letter,
          spoil: (p) => p.updateCurrentScale = scale,
          paints: 2,
          reason: 'scale $scale',
        );
      }
    });

    testWidgets('does not take the lines of a network along', (tester) async {
      const style = ConnectionStyle(maxDistance: 400, strokeWidth: 2);
      // Lines from every dot to the one after it and the one below it.
      List<ParticleLine> between(List<Particle> dots) => [
            for (var i = 0; i + 1 < dots.length; i++)
              ParticleLine(dots[i], dots[i + 1], 30, style),
            for (var i = 0; i + 8 < dots.length; i++)
              ParticleLine(dots[i], dots[i + 8], 30, style),
          ];
      for (final at in nowhere) {
        final sound = <Particle>[for (var i = 0; i < 40; i++) _dot(i)];
        // The same, and three lines more: to and from a dot that is nowhere.
        final lost = _dot(0)..position = at;
        final lines = [
          ...between(sound).sublist(0, 30),
          ParticleLine(sound[3], lost, 30, style),
          ParticleLine(lost, sound[12], 30, style),
          ParticleLine(lost, lost, 0, style),
          ...between(sound).sublist(30),
        ];
        final plain = await shoot(
            tester,
            ParticlePainter(
                particles: const [], lines: between(sound), batched: false));
        final batched = await shoot(
            tester, ParticlePainter(particles: const [], lines: lines));
        final d = await compare(tester, plain, batched);
        expect(d.lit, greaterThan(1500), reason: 'something was drawn');
        expect(d.brightnessChange.abs(), lessThan(0.03), reason: 'at $at: $d');
      }
    });
  });

  group('a paint that ends in an exception', () {
    testWidgets('leaves no sprites behind for the next painter',
        (tester) async {
      // Glowing circles with trails: their sprites are waiting in the batch
      // while the trails are drawn, and a trail is where the canvas fails.
      final failing = await _burstWithTrails(
        tester,
        () => CircularParticle(
          radius: 2,
          glowSigma: 3,
          color: Colors.amber,
          velocity: Offset.zero,
          lifetime: 5,
          trailEnabled: true,
        ),
      );
      final healthy = ParticlePainter(
          particles: [for (var i = 0; i < 40; i++) _dot(i)], lines: const []);
      expect(atlasSizes(record(healthy)), [40]);
      for (var i = 0; i < 3; i++) {
        expect(() => failing.paint(_FailingCanvas(40), const Size(400, 300)),
            throwsStateError);
      }
      // Its own forty, and nothing of the burst.
      expect(atlasSizes(record(healthy)), [40]);
      expect(drawing(record(healthy)), [#drawRawAtlas]);
    });

    testWidgets('leaves no quads behind for the next painter', (tester) async {
      final failing = await _burstWithTrails(
        tester,
        () => TextParticle(
          text: 'A',
          fontSize: 14,
          velocity: Offset.zero,
          lifetime: 5,
          trailEnabled: true,
        ),
      );
      final healthy = ParticlePainter(
          particles: [for (var i = 0; i < 40; i++) _dot(i)], lines: const []);
      expect(() => failing.paint(_FailingCanvas(40), const Size(400, 300)),
          throwsStateError);
      // No letters from the sprite sheet among its circles.
      expect(drawing(record(healthy)), [#drawRawAtlas]);
      expect(atlasSizes(record(healthy)), [40]);
    });

    testWidgets('does not leave its blend mode on the shared paints',
        (tester) async {
      final failing = await _burstWithTrails(
        tester,
        () => CircularParticle(
          radius: 2,
          color: Colors.amber,
          velocity: Offset.zero,
          lifetime: 5,
          trailEnabled: true,
        ),
        blendMode: BlendMode.plus,
      );
      expect(() => failing.paint(_FailingCanvas(40), const Size(400, 300)),
          throwsStateError);
      // A particle somebody paints by hand, outside any engine.
      final canvas = TestRecordingCanvas();
      _dot(0).paint(canvas, Size.zero);
      final paint = canvas.invocations.single.invocation.positionalArguments
          .whereType<ui.Paint>()
          .single;
      expect(paint.blendMode, BlendMode.srcOver);
    });
  });
}
