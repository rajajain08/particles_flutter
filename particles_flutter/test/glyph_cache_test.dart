// The pictures of text that text particles share. Every text and style is
// drawn once and kept for as long as it is being drawn — however many of
// them there are — and let go once it has not been drawn for a few frames.
// A particle that still holds a picture that was let go asks for a new one.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';
import 'package:particles_flutter/src/painters/image_atlas.dart';
import 'package:particles_flutter/src/painters/particle_painter.dart';

import 'support/painters.dart';
import 'support/pictures.dart';

/// [count] letters, each in a color of its own: a style of its own, and so
/// a picture of its own. Crowds of different [family] share none.
List<TextParticle> _crowd(int count, {int family = 0}) => [
      for (var i = 0; i < count; i++)
        TextParticle(
          text: 'A',
          fontSize: 14,
          color: Color.fromARGB(255, 255 - family, i % 256, i ~/ 256),
          velocity: Offset.zero,
          startPosition: Offset(14.0 + (i % 8) * 30, 14.0 + (i ~/ 8 % 5) * 30),
        ),
    ];

List<ui.Image> _pictures(List<TextParticle> crowd) =>
    [for (final p in crowd) p.glyphImage];

/// Shows [lists], one painter each, in one widget tree: every pump of a
/// frame that follows `repaint.value++` paints them all.
Future<void> _show(
  WidgetTester tester,
  List<List<Particle>> lists,
  ValueNotifier<int> repaint, {
  bool batched = true,
}) =>
    tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(children: [
        for (final list in lists)
          CustomPaint(
            size: stageSize,
            painter: ParticlePainter(
              particles: list,
              lines: const [],
              batched: batched,
              repaint: repaint,
            ),
          ),
      ]),
    ));

Future<void> _frames(
    WidgetTester tester, ValueNotifier<int> repaint, int count) async {
  for (var i = 0; i < count; i++) {
    repaint.value++;
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  setUp(TextParticle.releaseGlyphs);
  tearDown(TextParticle.releaseGlyphs);

  testWidgets('more glyphs than the cache is meant for are drawn only once',
      (tester) async {
    for (final batched in [true, false]) {
      TextParticle.releaseGlyphs();
      final crowd = _crowd(300);
      final repaint = ValueNotifier(0);
      addTearDown(repaint.dispose);
      addTearDown(() => ImageAtlas.release(crowd));
      await _show(tester, [crowd], repaint, batched: batched);
      final pictures = _pictures(crowd);
      expect(pictures.toSet(), hasLength(300));
      await _frames(tester, repaint, 2);
      final layout = ImageAtlas.of(crowd).layout;
      await _frames(tester, repaint, 20);
      expect(TextParticle.debugGlyphCount, 300, reason: 'batched: $batched');
      for (var i = 0; i < crowd.length; i++) {
        expect(pictures[i].debugDisposed, isFalse,
            reason: 'batched: $batched, glyph $i');
      }
      // The same pictures still, in the same places of the atlas.
      expect([
        for (var i = 0; i < 300; i++)
          identical(_pictures(crowd)[i], pictures[i])
      ], everyElement(isTrue));
      expect(ImageAtlas.of(crowd).layout, layout);
    }
  });

  testWidgets(
      'painters that share a frame do not cost one another their glyphs',
      (tester) async {
    // 360 glyphs in use at once, by three painters; and a new one in every
    // frame, which is when the cache looks for something to let go of.
    final crowds = [for (var f = 0; f < 3; f++) _crowd(120, family: f)];
    final lists = [for (final crowd in crowds) List<Particle>.of(crowd)];
    final repaint = ValueNotifier(0);
    addTearDown(repaint.dispose);
    addTearDown(() => lists.forEach(ImageAtlas.release));
    await _show(tester, lists, repaint);
    final pictures = [for (final crowd in crowds) ..._pictures(crowd)];
    final newcomers = _crowd(12, family: 9);
    for (var frame = 0; frame < 12; frame++) {
      lists[frame % 3].add(newcomers[frame]);
      await _frames(tester, repaint, 1);
    }
    expect(TextParticle.debugGlyphCount, 372);
    expect([for (final picture in pictures) picture.debugDisposed],
        everyElement(isFalse));
  });

  testWidgets('glyphs that are no longer drawn make room, a few frames on',
      (tester) async {
    final first = _crowd(300), second = _crowd(300, family: 1);
    final list = List<Particle>.of(first);
    final repaint = ValueNotifier(0);
    addTearDown(repaint.dispose);
    addTearDown(() => ImageAtlas.release(list));
    await _show(tester, [list], repaint);
    await _frames(tester, repaint, 3);
    final old = _pictures(first);

    // Another crowd takes its place.
    list
      ..clear()
      ..addAll(second);
    await _frames(tester, repaint, 1);
    expect(TextParticle.debugGlyphCount, 600,
        reason: 'the first crowd was drawn a frame ago');
    expect([for (final picture in old) picture.debugDisposed],
        everyElement(isFalse));
    await _frames(tester, repaint, 4);
    expect(TextParticle.debugGlyphCount, 300);
    expect([for (final picture in old) picture.debugDisposed],
        everyElement(isTrue));
    final current = _pictures(second);
    expect([for (final picture in current) picture.debugDisposed],
        everyElement(isFalse));

    // A particle of the first crowd comes back: it holds a picture that is
    // gone, and draws a new one — batched and on its own.
    list.add(first[7]);
    await _frames(tester, repaint, 2);
    expect(tester.takeException(), isNull);
    final again = first[7].glyphImage;
    expect(again.debugDisposed, isFalse);
    expect(identical(again, old[7]), isFalse);
    final canvas = TestRecordingCanvas();
    first[8].paint(canvas, Size.zero);
    final drawn = canvas.invocations
        .singleWhere((c) => c.invocation.memberName == #drawImageRect)
        .invocation
        .positionalArguments
        .first as ui.Image;
    expect(drawn.debugDisposed, isFalse);
    expect(identical(drawn, old[8]), isFalse);
  });

  test('outside a frame, every paint of a painter counts as one', () {
    // A picture recorded by hand: there are no frames to count.
    final first = _crowd(300), second = _crowd(300, family: 1);
    final list = List<Particle>.of(first);
    final painter = ParticlePainter(particles: list, lines: const []);
    addTearDown(() => ImageAtlas.release(list));
    for (var i = 0; i < 5; i++) {
      record(painter);
    }
    final old = _pictures(first);
    for (var i = 0; i < 5; i++) {
      record(painter);
    }
    expect(TextParticle.debugGlyphCount, 300);
    expect([for (final picture in old) picture.debugDisposed],
        everyElement(isFalse));
    expect(identical(first[5].glyphImage, old[5]), isTrue);

    list
      ..clear()
      ..addAll(second);
    for (var i = 0; i < 5; i++) {
      record(painter);
    }
    expect(TextParticle.debugGlyphCount, 300);
    expect([for (final picture in old) picture.debugDisposed],
        everyElement(isTrue));
  });

  test('releaseGlyphs lets go of every glyph; what is drawn comes back', () {
    final crowd = _crowd(40);
    final painter = ParticlePainter(particles: crowd, lines: const []);
    addTearDown(() => ImageAtlas.release(crowd));
    record(painter);
    final old = _pictures(crowd);
    TextParticle.releaseGlyphs();
    expect(TextParticle.debugGlyphCount, 0);
    expect([for (final picture in old) picture.debugDisposed],
        everyElement(isTrue));
    record(painter);
    record(painter);
    expect(TextParticle.debugGlyphCount, 40);
    final current = _pictures(crowd);
    for (var i = 0; i < 40; i++) {
      expect(current[i].debugDisposed, isFalse);
      expect(identical(current[i], old[i]), isFalse);
    }
  });

  testWidgets('a font that has loaded lets go of every glyph, too',
      (tester) async {
    final crowd = _crowd(300);
    final painter = ParticlePainter(particles: crowd, lines: const []);
    addTearDown(() => ImageAtlas.release(crowd));
    record(painter);
    final old = _pictures(crowd);
    // What the engine sends when a font has been (down)loaded.
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/system',
      const JSONMessageCodec().encodeMessage({'type': 'fontsChange'}),
      (_) {},
    );
    expect(TextParticle.debugGlyphCount, 0);
    expect([for (final picture in old) picture.debugDisposed],
        everyElement(isTrue));
    record(painter);
    expect(TextParticle.debugGlyphCount, 300);
    expect(identical(crowd[3].glyphImage, old[3]), isFalse);
  });
}
