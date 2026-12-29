// Connection lines as one batch of quads: a network's lines go to the
// canvas in a single drawVertices call and look like the strokes they
// replace.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';
import 'package:particles_flutter/src/painters/particle_painter.dart';
import 'package:particles_flutter/src/painters/sprite_batch.dart';

import 'support/pictures.dart';

/// [count] dots scattered over a [width] × [height] area, always the same
/// way.
List<Particle> _dots(
  int count, {
  double width = 240,
  double height = 160,
  Color Function(int i)? color,
}) {
  final rng = Random(1);
  return [
    for (var i = 0; i < count; i++)
      CircularParticle(
        radius: 1.5,
        color: color?.call(i) ?? Colors.white,
        velocity: Offset.zero,
        startPosition:
            Offset(rng.nextDouble() * width, rng.nextDouble() * height),
      ),
  ];
}

void main() {
  testWidgets('a network of lines is one drawVertices call', (tester) async {
    await tester.pumpWidget(host(Particles(
      connectDots: true,
      connectionStyle: const ConnectionStyle(maxDistance: 60),
      particles: _dots(20),
    )));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = paintCalls(tester);
    expect(drawing(calls).where((c) => c != #drawCircle), [#drawVertices]);
    expect(ParticlePainter.debugBatchedLineCount, greaterThan(24));
  });

  testWidgets('a few lines are stroked one by one, as they always were',
      (tester) async {
    // Three dots in a row: two short lines and one long one.
    await tester.pumpWidget(host(Particles(
      connectDots: true,
      particles: [
        for (var i = 0; i < 3; i++)
          CircularParticle(
            radius: 2,
            color: Colors.white,
            velocity: Offset.zero,
            startPosition: Offset(50.0 + i * 40, 50),
          ),
      ],
    )));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = paintCalls(tester);
    expect(countOf(calls, #drawLine), 3);
    expect(countOf(calls, #drawVertices), 0);
    expect(ParticlePainter.debugBatchedLineCount, 0);
  });

  testWidgets('batched: false and batchingEnabled keep the strokes',
      (tester) async {
    addTearDown(() => Particles.batchingEnabled = true);
    Widget scene({required bool batched, Key? key}) => host(Particles(
          key: key,
          batched: batched,
          connectDots: true,
          connectionStyle: const ConnectionStyle(maxDistance: 60),
          particles: _dots(20),
        ));
    await tester.pumpWidget(scene(batched: false));
    await tester.pump(const Duration(milliseconds: 16));
    var calls = paintCalls(tester);
    expect(countOf(calls, #drawVertices), 0);
    expect(countOf(calls, #drawRawPoints), greaterThan(0));

    Particles.batchingEnabled = false;
    await tester.pumpWidget(scene(batched: true, key: const ValueKey(2)));
    await tester.pump(const Duration(milliseconds: 16));
    calls = paintCalls(tester);
    expect(countOf(calls, #drawVertices), 0);
    expect(countOf(calls, #drawRawPoints), greaterThan(0));
  });

  testWidgets('more lines than one call holds are split, none is lost',
      (tester) async {
    // 190 dots within reach of each other: 17,955 lines.
    final rng = Random(4);
    await tester.pumpWidget(host(Particles(
      connectDots: true,
      connectionStyle: const ConnectionStyle(maxDistance: 400),
      particles: [
        for (var i = 0; i < 190; i++)
          CircularParticle(
            radius: 1,
            color: Colors.white,
            velocity: Offset.zero,
            startPosition:
                Offset(rng.nextDouble() * 100, rng.nextDouble() * 100),
          ),
      ],
    )));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = paintCalls(tester);
    expect(ParticlePainter.debugBatchedLineCount, 190 * 189 ~/ 2);
    expect(countOf(calls, #drawVertices), 2);
  });

  testWidgets('a batched network is the same picture as a stroked one',
      (tester) async {
    for (final ratio in const [1.0, 2.0, 3.0]) {
      for (final width in const [1.2, 2.0, 3.5]) {
        Widget scene({required bool batched}) => Particles(
              key: ValueKey(batched),
              batched: batched,
              connectDots: true,
              connectionStyle:
                  ConnectionStyle(maxDistance: 70, strokeWidth: width),
              particles: _dots(28),
            );
        tester.view.devicePixelRatio = ratio;
        addTearDown(tester.view.reset);
        final plain =
            await render(tester, scene(batched: false), pixelRatio: ratio);
        final batched =
            await render(tester, scene(batched: true), pixelRatio: ratio);
        final d = await compare(
            tester, plain, batched, 'lines_${ratio.toInt()}x_w$width');
        final reason = 'ratio $ratio, width $width: $d';
        expect(d.lit, greaterThan(1000), reason: 'something was drawn');
        // Edges are a filtered profile instead of computed coverage, and
        // the fade is exact instead of sixteen steps: single pixels may
        // differ by a shade, the picture as a whole may not.
        expect(d.mean, lessThan(1.5), reason: reason);
        expect(d.worst, lessThan(70), reason: reason);
        expect(d.brightnessChange.abs(), lessThan(0.015), reason: reason);
      }
    }
  });

  testWidgets('hairlines and strokes thinner than a pixel keep their weight',
      (tester) async {
    for (final ratio in const [1.0, 2.0]) {
      for (final width in const [0.0, 0.3, 0.8]) {
        if (width * ratio > 1) continue;
        Widget scene({required bool batched}) => Particles(
              key: ValueKey(batched),
              batched: batched,
              connectDots: true,
              connectionStyle:
                  ConnectionStyle(maxDistance: 70, strokeWidth: width),
              particles: _dots(28),
            );
        tester.view.devicePixelRatio = ratio;
        addTearDown(tester.view.reset);
        final plain =
            await render(tester, scene(batched: false), pixelRatio: ratio);
        final batched =
            await render(tester, scene(batched: true), pixelRatio: ratio);
        final d = await compare(
            tester, plain, batched, 'thin_${ratio.toInt()}x_w$width');
        final reason = 'ratio $ratio, width $width: $d';
        expect(d.lit, greaterThan(1000), reason: 'something was drawn');
        expect(d.mean, lessThan(1.2), reason: reason);
        // The software rasterizer these tests run on draws a hairline a
        // little lighter the more diagonal it is (about 8 % over all
        // directions); a quad is the same weight at every angle, as the
        // GPU rasterizers' hairlines are. Hence "brighter, by no more
        // than that".
        expect(d.brightnessChange, inInclusiveRange(-0.01, 0.12),
            reason: reason);
      }
    }
  });

  testWidgets('every line keeps the color and the fade of its particles',
      (tester) async {
    // Particles of different colors and opacities: unbatched, every line
    // is stroked on its own in its own color, with its exact fade.
    Widget scene({required bool batched}) => Particles(
          key: ValueKey(batched),
          batched: batched,
          connectDots: true,
          connectionStyle: const ConnectionStyle(maxDistance: 70),
          particles: _dots(
            28,
            color: (i) => HSVColor.fromAHSV(
                    0.35 + (i % 5) * 0.16, (i * 47 % 360).toDouble(), 0.8, 1)
                .toColor(),
          ),
        );
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final plain = await render(tester, scene(batched: false), pixelRatio: 2);
    final unbatched = paintCalls(tester);
    expect(countOf(unbatched, #drawLine), greaterThan(40));
    final batched = await render(tester, scene(batched: true), pixelRatio: 2);
    final calls = paintCalls(tester);
    expect(countOf(calls, #drawLine), 0);
    expect(countOf(calls, #drawVertices), 1);
    expect(
        ParticlePainter.debugBatchedLineCount, countOf(unbatched, #drawLine));
    final d = await compare(tester, plain, batched, 'lines_colored');
    expect(d.lit, greaterThan(5000), reason: 'something was drawn');
    expect(d.mean, lessThan(0.6), reason: '$d');
    expect(d.brightnessChange.abs(), lessThan(0.01), reason: '$d');
  });

  testWidgets('a style color, no fade and a blend mode reach the batch',
      (tester) async {
    Widget scene({required bool batched}) => Particles(
          key: ValueKey(batched),
          batched: batched,
          blendMode: BlendMode.plus,
          connectDots: true,
          connectionStyle: const ConnectionStyle(
            maxDistance: 60,
            color: Color(0x6640C4FF),
            distanceFade: false,
            strokeWidth: 2,
          ),
          particles: _dots(28),
        );
    final plain = await render(tester, scene(batched: false));
    final batched = await render(tester, scene(batched: true));
    final call = paintCalls(tester)
        .singleWhere((c) => c.invocation.memberName == #drawVertices);
    final paint = call.invocation.positionalArguments.whereType<Paint>().single;
    expect(paint.blendMode, BlendMode.plus);
    final d = await compare(tester, plain, batched, 'lines_styled');
    expect(d.lit, greaterThan(3000), reason: 'something was drawn');
    // Unfaded lines that add up: every edge pixel counts in full.
    expect(d.mean, lessThan(2), reason: '$d');
    expect(d.brightnessChange.abs(), lessThan(0.015), reason: '$d');
  });

  test('a line profile is picked so that its ramps stay a pixel wide', () {
    final tops = SpriteSheet.lineTops;
    for (var width = 1.0; width < 80; width += 0.05) {
      final top = tops[SpriteSheet.lineLevelFor(width)];
      // Screen pixels per sheet pixel; a ramp is two sheet pixels.
      final scale = width / (top + 2);
      expect(2 * scale, inInclusiveRange(0.8, 1.26), reason: 'width $width');
    }
    // Wider than the widest profile: the ramps grow with the stroke.
    expect(SpriteSheet.lineLevelFor(500), tops.length - 1);
  });
}
