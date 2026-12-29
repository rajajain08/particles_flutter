// How the painter walks a list in one pass: where a run of sprites starts
// and ends, when it turns into quads, and the shortcuts it takes per
// particle.
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';
import 'package:particles_flutter/src/painters/sprite_batch.dart';

import 'support/pictures.dart';

CircularParticle _dot(int i, {double glow = 0, Color color = Colors.white}) =>
    CircularParticle(
      radius: 2,
      glowSigma: glow,
      color: color,
      velocity: Offset.zero,
      startPosition: Offset(10.0 + (i % 60) * 6, 20.0 + (i % 7) * 10),
    );

RectangularParticle _box(int i) => RectangularParticle(
      width: 4,
      height: 6,
      color: Colors.white,
      velocity: Offset.zero,
      startPosition: Offset(10.0 + (i % 60) * 6, 100.0 + (i % 7) * 10),
    );

void main() {
  testWidgets('a rectangle late in a run of circles turns the rest to quads',
      (tester) async {
    await tester.pumpWidget(host(Particles(particles: [
      for (var i = 0; i < 40; i++) _dot(i),
      _box(0),
      for (var i = 0; i < 40; i++) _dot(i),
    ])));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = paintCalls(tester);
    // The circles before it were on their way as sprites and stay that;
    // nothing is drawn twice and nothing changes places.
    expect(drawing(calls), [#drawRawAtlas, #drawVertices]);
    expect(atlasSizes(calls), [40]);
  });

  testWidgets('a rectangle near the start makes the whole run quads',
      (tester) async {
    await tester.pumpWidget(host(Particles(particles: [
      for (var i = 0; i < 10; i++) _dot(i),
      _box(0),
      for (var i = 0; i < 40; i++) _dot(i),
    ])));
    await tester.pump(const Duration(milliseconds: 16));
    expect(drawing(paintCalls(tester)), [#drawVertices]);
  });

  testWidgets('31 sprites followed by something else are drawn one by one',
      (tester) async {
    await tester.pumpWidget(host(Particles(particles: [
      for (var i = 0; i < 31; i++) _dot(i),
      TriangularParticle(
        width: 4,
        height: 4,
        color: Colors.white,
        velocity: Offset.zero,
        startPosition: const Offset(5, 5),
      ),
      for (var i = 0; i < 32; i++) _dot(i),
    ])));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = paintCalls(tester);
    expect(drawing(calls), [
      for (var i = 0; i < 31; i++) #drawCircle,
      #drawPath,
      #drawRawAtlas,
    ]);
    expect(atlasSizes(calls), [32]);
  });

  testWidgets('more quads than one call holds are split, halos included',
      (tester) async {
    // 9,000 glowing circles after a rectangle: 18,001 quads.
    await tester.pumpWidget(host(Particles(particles: [
      _box(0),
      for (var i = 0; i < 9000; i++) _dot(i, glow: 3),
    ])));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = paintCalls(tester);
    expect(drawing(calls), [#drawVertices, #drawVertices]);
  });

  testWidgets('a sprite follows its particle through color and opacity',
      (tester) async {
    final particles = [
      for (var i = 0; i < 40; i++)
        CircularParticle(
          radius: 2,
          color: const Color(0xFF2040FF),
          endColor: i.isEven ? const Color(0xFFFF8000) : null,
          velocity: Offset.zero,
          startPosition: Offset(10.0 + i * 6, 50),
          lifetime: 1,
          endOpacity: i % 3 == 0 ? 0.2 : null,
        ),
    ];
    await tester.pumpWidget(host(Particles(particles: particles)));
    for (var frame = 0; frame < 12; frame++) {
      await tester.pump(const Duration(milliseconds: 40));
      final colors = paintCalls(tester)
          .singleWhere((c) => c.invocation.memberName == #drawRawAtlas)
          .invocation
          .positionalArguments[3] as Int32List;
      for (var i = 0; i < particles.length; i++) {
        expect(colors[i].toUnsigned(32), particles[i].paintColor.toARGB32(),
            reason: 'particle $i, frame $frame');
      }
    }
    // Set by hand between frames, too.
    particles[1].updateCurrentColor = const Color(0xFF00FF00);
    particles[2].updateCurrentOpacity = 0.25;
    final colors = paintCalls(tester)
        .singleWhere((c) => c.invocation.memberName == #drawRawAtlas)
        .invocation
        .positionalArguments[3] as Int32List;
    expect(colors[1].toUnsigned(32), 0xFF00FF00);
    expect(colors[2].toUnsigned(32), particles[2].paintColor.toARGB32());
    expect((colors[2] >> 24) & 0xFF, 64);
  });

  test('the disc level is the smallest sprite that is big enough', () {
    int search(double radius) {
      var level = 0;
      while (level < SpriteSheet.discLevels - 1 &&
          SpriteSheet.discRadius(level) < radius) {
        level++;
      }
      return level;
    }

    final rng = Random(1);
    for (var i = 0; i < 200000; i++) {
      final radius = rng.nextDouble() * 70;
      expect(SpriteSheet.discLevelFor(radius), search(radius),
          reason: 'radius $radius');
    }
    for (var level = 0; level < SpriteSheet.discLevels; level++) {
      final own = SpriteSheet.discRadius(level);
      for (final radius in [
        own,
        own * (1 - 1e-15),
        own * (1 + 1e-15),
        own - 1e-9,
        own + 1e-9,
      ]) {
        expect(SpriteSheet.discLevelFor(radius), search(radius),
            reason: 'radius $radius');
      }
    }
    for (final radius in [
      0.0,
      -1.0,
      double.nan,
      double.infinity,
      double.negativeInfinity,
      1e300,
      1.0,
      63.999,
      64.0,
      64.001,
    ]) {
      expect(SpriteSheet.discLevelFor(radius), search(radius),
          reason: 'radius $radius');
    }
    expect(SpriteSheet.maxDiscRadius,
        SpriteSheet.discRadius(SpriteSheet.discLevels - 1));
  });

  test('the box level is the smallest square that is big enough', () {
    int search(double side) {
      var level = 0;
      while (level < SpriteSheet.boxSides.length - 1 &&
          SpriteSheet.boxSides[level] < side) {
        level++;
      }
      return level;
    }

    for (var side = -2.0; side < 300; side += 0.01) {
      expect(SpriteSheet.boxLevelFor(side), search(side), reason: 'side $side');
    }
    for (final side in [
      8.0,
      16.0,
      32.0,
      64.0,
      128.0,
      double.nan,
      double.infinity,
      1e300,
    ]) {
      expect(SpriteSheet.boxLevelFor(side), search(side), reason: 'side $side');
    }
  });
}
