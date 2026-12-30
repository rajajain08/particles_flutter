// A batch draws a particle from a sprite, and a sprite cannot show
// everything: a long thin rectangle, a piece of confetti with very round
// corners, a halo much tighter or wider than its circle, a blend mode that
// acts on transparent pixels. Such particles paint themselves, and look
// exactly as they do without batching; what is still batched looks like
// the particles drawn one by one. Colors outside sRGB are converted on
// their way into a batch.
import 'dart:math';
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

/// Forty-eight places a little off the pixel grid, where an edge shows what
/// it is made of.
Offset _spot(int i) => Offset(15.3 + (i % 12) * 18.37, 30.0 + (i ~/ 12) * 35.1);

List<Particle> _rectangles(double width, double height, {int count = 48}) => [
      for (var i = 0; i < count; i++)
        RectangularParticle(
          width: width,
          height: height,
          color: Colors.white,
          velocity: Offset.zero,
          startPosition: _spot(i),
        )..rotation = 0.05 + i * 0.07,
    ];

List<Particle> _confetti(double width, double height, double cornerRadius) => [
      for (var i = 0; i < 40; i++)
        ConfettiParticle(
          width: width,
          height: height,
          cornerRadius: cornerRadius,
          flipSpeed: 0,
          color: Colors.white,
          velocity: Offset.zero,
          startPosition: _cell(i),
        )..rotation = i * 0.3,
    ];

List<Particle> _glowing(double radius, double sigma) => [
      for (var i = 0; i < 40; i++)
        CircularParticle(
          radius: radius,
          glowSigma: sigma,
          color: Colors.white,
          velocity: Offset.zero,
          startPosition: _cell(i),
        ),
    ];

List<Particle> _soft(double radius, double softness) => [
      for (var i = 0; i < 40; i++)
        CircularParticle.soft(
          radius: radius,
          softness: softness,
          color: Colors.white,
          velocity: Offset.zero,
          startPosition: _cell(i),
        ),
    ];

List<RecordedInvocation> _batched(List<Particle> particles) =>
    record(ParticlePainter(particles: particles, lines: const []));

void main() {
  group('rectangles', () {
    test('a long thin one paints itself', () {
      // A rain streak, upright and lying down.
      for (final streaks in [_rectangles(1, 40), _rectangles(40, 1)]) {
        final calls = _batched(streaks);
        expect(countOf(calls, #drawVertices), 0);
        expect(countOf(calls, #drawRect), 48);
      }
    });

    test('up to two and a half times as long as it is wide, one is batched',
        () {
      expect(drawing(_batched(_rectangles(10, 25))), [#drawVertices]);
      expect(drawing(_batched(_rectangles(25, 10))), [#drawVertices]);
      expect(drawing(_batched(_rectangles(8, 8))), [#drawVertices]);
      expect(countOf(_batched(_rectangles(10, 25.5)), #drawRect), 48);
      expect(countOf(_batched(_rectangles(25.5, 10)), #drawRect), 48);
    });

    test('a streak among boxes is drawn in its place, between two batches', () {
      final particles = [
        ..._rectangles(6, 8, count: 40),
        ..._rectangles(1, 40, count: 1),
        ..._rectangles(6, 8, count: 40),
      ];
      expect(drawing(_batched(particles)),
          [#drawVertices, #drawRect, #drawVertices]);
    });

    testWidgets('streaks look the same with and without batching',
        (tester) async {
      for (final ratio in const [1.0, 2.0, 3.0]) {
        final d = await batchedAgainstPlain(tester, () => _rectangles(1, 40),
            pixelRatio: ratio);
        expect(d.lit, greaterThan(3000), reason: 'something was drawn');
        expect(d.worst, 0, reason: 'ratio $ratio: $d');
      }
    });

    testWidgets('the shapes that are batched look like the ones that are not',
        (tester) async {
      final rng = Random(7);
      List<Particle> boxes() => [
            for (var i = 0; i < 48; i++)
              () {
                final shorter = 6 + rng.nextDouble() * 12;
                final longer = shorter * (1 + rng.nextDouble() * 1.5);
                return RectangularParticle(
                  width: i.isEven ? shorter : longer,
                  height: i.isEven ? longer : shorter,
                  color: Color.fromARGB(255, 255, 255 - i * 3, 60 + i * 4),
                  velocity: Offset.zero,
                  startPosition: _spot(i) + const Offset(0, -8),
                )..rotation = 0.05 + i * 0.37;
              }(),
          ];
      for (final ratio in const [1.0, 2.0, 3.0]) {
        // The same boxes both times.
        final scene = boxes();
        expect(drawing(_batched(scene)), [#drawVertices]);
        List<Particle> copy() => [
              for (final p in scene.cast<RectangularParticle>())
                RectangularParticle(
                  width: p.width,
                  height: p.height,
                  color: p.color,
                  velocity: Offset.zero,
                  startPosition: p.position,
                )..rotation = p.rotation,
            ];
        final d = await batchedAgainstPlain(tester, copy, pixelRatio: ratio);
        expect(d.lit, greaterThan(3000), reason: 'something was drawn');
        // Edges are filtered instead of freshly anti-aliased: a shade here
        // and there, and no more light or less.
        expect(d.mean / d.brightnessA, lessThan(0.05),
            reason: 'ratio $ratio: $d');
        expect(d.brightnessChange.abs(), lessThan(0.01),
            reason: 'ratio $ratio: $d');
      }
    });
  });

  group('confetti', () {
    test('a piece rounder than a sprite paints itself', () {
      // A disc, and a pill.
      for (final pieces in [_confetti(10, 10, 5), _confetti(6, 14, 3)]) {
        final calls = _batched(pieces);
        expect(countOf(calls, #drawVertices), 0);
        expect(countOf(calls, #drawRRect), 40);
      }
    });

    test('corners up to a fifth of the shorter side stay in the batch', () {
      expect(drawing(_batched(_confetti(10, 14, 2))), [#drawVertices]);
      expect(drawing(_batched(_confetti(14, 10, 2))), [#drawVertices]);
      expect(drawing(_batched(_confetti(10, 14, 0))), [#drawVertices]);
      expect(drawing(_batched(_confetti(5, 7, 1))), [#drawVertices]);
      expect(countOf(_batched(_confetti(10, 14, 2.1)), #drawRRect), 40);
      expect(countOf(_batched(_confetti(14, 10, 2.1)), #drawRRect), 40);
    });

    testWidgets('round pieces look the same with and without batching',
        (tester) async {
      final d = await batchedAgainstPlain(tester, () => _confetti(10, 10, 5),
          pixelRatio: 2);
      expect(d.lit, greaterThan(3000), reason: 'something was drawn');
      expect(d.worst, 0, reason: '$d');
    });

    testWidgets('batched pieces have the corners they ask for, near enough',
        (tester) async {
      // From hardly rounded (the square sprite is the nearer one) to a
      // fifth of the side.
      for (final corner in const [0.4, 1.0, 1.25, 2.5, 4.0]) {
        final d = await batchedAgainstPlain(
            tester, () => _confetti(20, 28, corner),
            pixelRatio: 2);
        expect(d.lit, greaterThan(3000), reason: 'something was drawn');
        expect(d.brightnessChange.abs(), lessThan(0.015),
            reason: 'corner $corner: $d');
        expect(d.mean, lessThan(corner <= 1.25 ? 1.5 : 3),
            reason: 'corner $corner: $d');
      }
    });
  });

  group('halos', () {
    test('the sheet has halos from an eighth of the disc to eight times it',
        () {
      const last = SpriteSheet.glowLevels - 1;
      expect(SpriteSheet.glowRatio(0), 0.125);
      expect(SpriteSheet.glowRatio(last), 8);
      for (var level = 0; level <= last; level++) {
        expect(SpriteSheet.hasGlowFor(SpriteSheet.glowRatio(level)), isTrue);
      }
      // As far beyond the ends as halfway to the next level would be.
      expect(SpriteSheet.hasGlowFor(0.125 / 1.09), isTrue);
      expect(SpriteSheet.hasGlowFor(0.125 / 1.1), isFalse);
      expect(SpriteSheet.hasGlowFor(8 * 1.09), isTrue);
      expect(SpriteSheet.hasGlowFor(8 * 1.1), isFalse);
      expect(SpriteSheet.hasGlowFor(0), isFalse);
      expect(SpriteSheet.hasGlowFor(double.nan), isFalse);
      expect(SpriteSheet.hasGlowFor(double.infinity), isFalse);
    });

    test('a halo much tighter or wider than its circle is a real blur', () {
      for (final (name, circles) in [
        ('a thin rim', _glowing(5, 0.5)),
        ('a wide haze', _glowing(1, 20)),
      ]) {
        final calls = _batched(circles);
        expect(countOf(calls, #drawRawAtlas), 0, reason: name);
        // The blurred circle and the sharp one on top, for each.
        expect(countOf(calls, #drawCircle), 80, reason: name);
      }
      final calls = _batched(_soft(10, 0.05));
      expect(countOf(calls, #drawRawAtlas), 0);
      expect(countOf(calls, #drawCircle), 40);
    });

    test('a halo within the range is a sprite', () {
      // The halo is a blurred disc of 1.8 radii: sigma over that is what
      // counts.
      for (final sigma in const [1.04, 2.0, 9.0, 70.0, 78.0]) {
        expect(atlasSizes(_batched(_glowing(5, sigma))), [80],
            reason: 'sigma $sigma');
      }
      expect(countOf(_batched(_glowing(5, 1.0)), #drawRawAtlas), 0);
      expect(countOf(_batched(_glowing(5, 80)), #drawRawAtlas), 0);
      // The tightest of the out-of-focus lights of ParticleEffect.bokeh.
      expect(atlasSizes(_batched(_soft(10, 0.13))), [40]);
      expect(atlasSizes(_batched(_soft(10, 0.6))), [40]);
    });

    testWidgets('a thin rim looks the same with and without batching',
        (tester) async {
      for (final scene in [() => _glowing(5, 0.5), () => _soft(9, 0.05)]) {
        final d = await batchedAgainstPlain(tester, scene, pixelRatio: 2);
        expect(d.lit, greaterThan(3000), reason: 'something was drawn');
        expect(d.worst, 0, reason: '$d');
      }
    });

    testWidgets('batched halos look like blurs over the whole range',
        (tester) async {
      for (final ratio in const [0.115, 0.2, 1.0, 4.0, 8.5]) {
        final d = await batchedAgainstPlain(
            tester, () => _glowing(5, ratio * 9),
            pixelRatio: 2);
        expect(d.lit, greaterThan(3000), reason: 'something was drawn');
        expect(d.mean, lessThan(5.5), reason: 'ratio $ratio: $d');
        expect(d.brightnessChange.abs(), lessThan(0.06),
            reason: 'ratio $ratio: $d');
      }
    });

    testWidgets('the lights of ParticleEffect.bokeh are still one batch',
        (tester) async {
      // Their softness goes down to 0.13: just inside the range. (At one
      // pixel per pixel, where the biggest of them still has a sprite.)
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester
          .pumpWidget(host(const ParticleEffect.bokeh(count: 80, seed: 1)));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final calls = paintCalls(tester);
      expect(countOf(calls, #drawCircle), 0);
      expect(countOf(calls, #drawRawAtlas), 1);
    });
  });

  group('blend modes', () {
    // Under these a transparent pixel is not nothing: it erases, or
    // replaces, what is behind it.
    const acting = [
      BlendMode.clear,
      BlendMode.src,
      BlendMode.srcIn,
      BlendMode.dstIn,
      BlendMode.srcOut,
      BlendMode.dstATop,
      BlendMode.modulate,
    ];

    final rng = Random(5);
    final spots = [
      for (var i = 0; i < 60; i++)
        Offset(20 + rng.nextDouble() * 200, 20 + rng.nextDouble() * 120),
    ];

    /// Circles, rectangles and text that overlap, and lines between them.
    List<Particle> overlapping() => [
          for (var i = 0; i < 60; i++)
            CircularParticle(
              radius: 8,
              glowSigma: i % 4 == 0 ? 4 : 0,
              color: Color.fromARGB(200, 80 + i * 2, 250 - i * 2, 160),
              velocity: Offset.zero,
              startPosition: spots[i],
            ),
          for (var i = 0; i < 40; i++)
            RectangularParticle(
              width: 10,
              height: 14,
              color: Color.fromARGB(180, 250 - i * 3, 90, 60 + i * 4),
              velocity: Offset.zero,
              startPosition: spots[i] + const Offset(6, 4),
            )..rotation = i * 0.4,
          for (var i = 0; i < 40; i++)
            TextParticle(
              text: const ['A', '#'][i % 2],
              fontSize: 16,
              velocity: Offset.zero,
              startPosition: spots[59 - i],
            ),
        ];
    const style = ConnectionStyle(maxDistance: 400, strokeWidth: 2);
    List<ParticleLine> between(List<Particle> particles) => [
          for (var i = 0; i + 1 < 60; i++)
            ParticleLine(
              particles[i],
              particles[i + 1],
              (particles[i].position - particles[i + 1].position).distance,
              style,
            ),
        ];

    test('nothing is batched under a mode that acts on transparent pixels', () {
      for (final mode in acting) {
        final particles = overlapping();
        final painter = ParticlePainter(
            particles: particles, lines: between(particles), blendMode: mode);
        record(painter);
        final calls = record(painter);
        ImageAtlas.release(particles);
        expect(countOf(calls, #drawRawAtlas), 0, reason: '$mode');
        expect(countOf(calls, #drawVertices), 0, reason: '$mode');
        // Sixty circles, fifteen of them with a halo.
        expect(countOf(calls, #drawCircle), 75, reason: '$mode');
        expect(countOf(calls, #drawRect), 40, reason: '$mode');
        expect(countOf(calls, #drawImageRect), 40, reason: '$mode');
        expect(countOf(calls, #drawLine), 59, reason: '$mode');
      }
    });

    test('everything else is batched as ever', () {
      for (final mode in BlendMode.values) {
        if (acting.contains(mode)) continue;
        final particles = overlapping();
        final painter = ParticlePainter(
            particles: particles, lines: between(particles), blendMode: mode);
        record(painter);
        final calls = record(painter);
        ImageAtlas.release(particles);
        // Circles; rectangles; text; lines.
        expect(drawing(calls),
            [#drawRawAtlas, #drawVertices, #drawVertices, #drawVertices],
            reason: '$mode');
        for (final call in calls.where((c) => const {
              #drawRawAtlas,
              #drawVertices
            }.contains(c.invocation.memberName))) {
          final paint =
              call.invocation.positionalArguments.whereType<ui.Paint>().single;
          expect(paint.blendMode, mode);
        }
      }
    });

    testWidgets('the picture is the same with and without batching',
        (tester) async {
      for (final mode in acting) {
        final d = await batchedAgainstPlain(
          tester,
          overlapping,
          lines: between,
          blendMode: mode,
          paints: 2,
          backdrop: const Color(0xFF5080B0),
        );
        expect(d.worst, 0, reason: '$mode: $d');
      }
      // And near enough under the modes that are batched.
      for (final mode in const [
        BlendMode.srcOver,
        BlendMode.plus,
        BlendMode.screen,
        BlendMode.multiply,
        BlendMode.xor,
        BlendMode.difference,
      ]) {
        final d = await batchedAgainstPlain(
          tester,
          overlapping,
          lines: between,
          blendMode: mode,
          paints: 2,
          backdrop: const Color(0xFF5080B0),
        );
        expect(d.lit, greaterThan(3000), reason: 'something was drawn');
        expect(d.brightnessChange.abs(), lessThan(0.02), reason: '$mode: $d');
      }
    });

    test('unbatched, 24 or more lines of one color still go in fade steps', () {
      final dots = [for (var i = 0; i < 31; i++) _glowing(2, 0)[i]];
      const white = ConnectionStyle(maxDistance: 100, color: Colors.white);
      List<ParticleLine> lines(int count) => [
            for (var i = 0; i < count; i++)
              ParticleLine(dots[i], dots[i + 1], 3.0 + i * 3.3, white),
          ];
      // With batching switched off...
      var calls = record(ParticlePainter(
          particles: const [], lines: lines(30), batched: false));
      expect(countOf(calls, #drawLine), 0);
      expect(countOf(calls, #drawRawPoints), 16);
      // ...and under a blend mode that rules a batch out.
      calls = record(ParticlePainter(
          particles: const [], lines: lines(30), blendMode: BlendMode.src));
      expect(countOf(calls, #drawVertices), 0);
      expect(countOf(calls, #drawRawPoints), 16);
      // Fewer than that are stroked one by one.
      calls = record(ParticlePainter(
          particles: const [], lines: lines(23), batched: false));
      expect(countOf(calls, #drawLine), 23);
      expect(countOf(calls, #drawRawPoints), 0);
    });
  });

  group('colors outside sRGB', () {
    const p3 = Color.from(
      alpha: 1,
      red: 0.2,
      green: 0.9,
      blue: 0.3,
      colorSpace: ui.ColorSpace.displayP3,
    );

    List<Particle> discs(Color color) => [
          for (var i = 0; i < 40; i++)
            CircularParticle(
              radius: 8,
              color: color,
              velocity: Offset.zero,
              startPosition: _cell(i),
            ),
        ];

    test('a Display P3 color is converted before it is packed', () {
      final argb = discs(p3).first.paintArgb;
      // Its components taken for sRGB would be 51, 230, 77. This green is
      // outside sRGB: no red is left, and less blue.
      expect(argb, isNot(0xFF33E64D));
      expect(argb >> 24 & 0xFF, 255);
      expect(argb >> 16 & 0xFF, 0);
      expect(argb >> 8 & 0xFF, inInclusiveRange(231, 236));
      expect(argb & 0xFF, inInclusiveRange(33, 40));
      expect(Particle.rgbOf(p3), argb & 0xFFFFFF);
      // What the same color is in extended sRGB, clamped.
      final extended = p3.withValues(colorSpace: ui.ColorSpace.extendedSRGB);
      expect(argb & 0xFF, (extended.b * 255).round());
    });

    test('an extended sRGB color is clamped, an sRGB one left alone', () {
      const beyond = Color.from(
        alpha: 0.5,
        red: 1.2,
        green: -0.1,
        blue: 0.5,
        colorSpace: ui.ColorSpace.extendedSRGB,
      );
      expect(discs(beyond).first.paintArgb, 0x80FF0080);
      expect(discs(const Color(0xC0336699)).first.paintArgb, 0xC0336699);
    });

    testWidgets('batched, it is the color it is unbatched', (tester) async {
      final d = await batchedAgainstPlain(tester, () => discs(p3));
      expect(d.lit, greaterThan(3000), reason: 'something was drawn');
      expect(d.brightnessChange.abs(), lessThan(0.01), reason: '$d');
      expect(d.mean, lessThan(0.6), reason: '$d');
    });

    testWidgets('and so is the color of a network\'s lines', (tester) async {
      const style =
          ConnectionStyle(maxDistance: 400, strokeWidth: 3, color: p3);
      final d = await batchedAgainstPlain(
        tester,
        () => discs(const Color(0x00000000)),
        lines: (particles) => [
          for (var i = 0; i + 9 < 40; i++)
            ParticleLine(particles[i], particles[i + 9], 40, style),
        ],
      );
      expect(d.lit, greaterThan(3000), reason: 'something was drawn');
      expect(d.brightnessChange.abs(), lessThan(0.02), reason: '$d');
    });
  });
}
