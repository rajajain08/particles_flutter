// The atlas that batched images and text are drawn from: which images get
// into it and when, how long they stay, and who it belongs to.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';
import 'package:particles_flutter/src/painters/image_atlas.dart';
import 'package:particles_flutter/src/painters/particle_painter.dart';

import 'support/painters.dart';
import 'support/pictures.dart';

/// A square test picture, opaque right up to its edge unless [inset]
/// leaves a transparent border.
ui.Image _picture(int side, Color color, {double inset = 0}) {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble()).deflate(inset),
    Paint()..color = color,
  );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(side, side);
  picture.dispose();
  return image;
}

Offset _cell(int i) => Offset(14.0 + (i % 8) * 30, 14.0 + (i ~/ 8 % 5) * 30);

/// [count] particles that draw [image].
List<Particle> _stamps(ui.Image image, int count) => [
      for (var i = 0; i < count; i++)
        ImageParticle(
          particleImage: image,
          width: 12,
          height: 12,
          color: Colors.white,
          velocity: Offset.zero,
          startPosition: _cell(i),
        ),
    ];

/// How many handles on [image] are open: its owner's, and one for every
/// copy somebody else has taken.
int _handles(ui.Image image) => image.debugGetOpenHandleStackTraces()!.length;

/// What [atlas] answers when the paint in progress asks for [images],
/// which it is told have a transparent edge (so that it need not look).
List<int> _cells(ImageAtlas atlas, List<ui.Image> images) => [
      for (final image in images) atlas.cellOf(image, clearEdged: true),
    ];

/// Reading an image back takes real time.
Future<void> _letEdgesBeRead(WidgetTester tester, {int milliseconds = 200}) =>
    tester.runAsync(
        () => Future<void>.delayed(Duration(milliseconds: milliseconds)));

void main() {
  group('which images get in', () {
    testWidgets('one that is new in every frame is never copied',
        (tester) async {
      final particles = <Particle>[];
      final painter = ParticlePainter(particles: particles, lines: const []);
      addTearDown(() => ImageAtlas.release(particles));
      ui.Image? previous;
      for (var frame = 0; frame < 30; frame++) {
        final image = _picture(64, Color(0xFF000000 | (frame * 8)), inset: 4);
        particles
          ..clear()
          ..addAll(_stamps(image, 40));
        final calls = record(painter);
        expect(countOf(calls, #drawVertices), 0);
        expect(countOf(calls, #drawImageRect), 40);
        // Nobody holds on to it, and nobody reads it back.
        expect(_handles(image), 1, reason: 'frame $frame');
        previous?.dispose(); // its owner lets go of it
        previous = image;
        await _letEdgesBeRead(tester, milliseconds: 20);
      }
      expect(ImageAtlas.of(particles).length, 0);
      previous!.dispose();
    });

    testWidgets('one that stays is copied on its second paint, then batched',
        (tester) async {
      final image = _picture(64, const Color(0xFF40C4FF), inset: 4);
      addTearDown(image.dispose);
      final particles = _stamps(image, 40);
      final painter = ParticlePainter(particles: particles, lines: const []);
      addTearDown(() => ImageAtlas.release(particles));
      final atlas = ImageAtlas.of(particles);

      expect(countOf(record(painter), #drawImageRect), 40);
      expect(_handles(image), 1);
      // Drawn again: the atlas takes a handle and looks at its edge.
      expect(countOf(record(painter), #drawImageRect), 40);
      expect(_handles(image), 2);
      expect(atlas.length, 0, reason: 'not before its edge is known');

      await _letEdgesBeRead(tester);
      expect(drawing(record(painter)), [#drawVertices]);
      expect(atlas.length, 1);
      expect(_handles(image), 2);
    });

    testWidgets('one that is opaque up to its edge takes no room',
        (tester) async {
      // Eight photos that would fill the atlas, and one sprite.
      final photos = [
        for (var i = 0; i < 8; i++) _picture(500, const Color(0xFFFF5252)),
      ];
      final sprite = _picture(32, const Color(0xFF40C4FF), inset: 4);
      addTearDown(() {
        for (final image in [...photos, sprite]) {
          image.dispose();
        }
      });
      final particles = <Particle>[
        ..._stamps(sprite, 40),
        for (final photo in photos) ..._stamps(photo, 1),
      ];
      final painter = ParticlePainter(particles: particles, lines: const []);
      addTearDown(() => ImageAtlas.release(particles));
      final atlas = ImageAtlas.of(particles);
      record(painter);
      record(painter);
      expect(atlas.length, 0);
      await _letEdgesBeRead(tester);

      expect(drawing(record(painter)),
          [#drawVertices, for (var i = 0; i < 8; i++) #drawImageRect]);
      expect(atlas.length, 1);
      // The sprite and its border, at the top of an atlas that has not
      // had to grow.
      expect(atlas.rects.sublist(0, 4), [0, 0, 34, 34]);
      // The photos are not held on to either, once they have been looked
      // at.
      for (final photo in photos) {
        expect(_handles(photo), 1);
      }
      // And they are not looked at again.
      record(painter);
      for (final photo in photos) {
        expect(_handles(photo), 1);
      }
    });
  });

  group('how long they stay', () {
    testWidgets('an image that is no longer drawn is forgotten after a while',
        (tester) async {
      final staying = _picture(20, const Color(0xFF40C4FF));
      final leaving = _picture(24, const Color(0xFFFF5252));
      addTearDown(staying.dispose);
      addTearDown(leaving.dispose);
      final owner = Object();
      addTearDown(() => ImageAtlas.release(owner));
      final atlas = ImageAtlas.of(owner)..beginPaint(1);
      _cells(atlas, [staying, leaving]);
      atlas.beginPaint(2);
      expect(_cells(atlas, [staying, leaving]), [0, 1]);
      expect(_handles(leaving), 2);

      // Only one of them is drawn from here on. The atlas is nowhere near
      // full: nothing has to make room.
      final layout = atlas.layout;
      var paints = 0;
      while (atlas.length == 2 && paints < 1000) {
        atlas.beginPaint(3 + paints++);
        expect(_cells(atlas, [staying]), [0]);
      }
      expect(paints, inInclusiveRange(100, 300),
          reason: 'a few seconds of frames');
      expect(atlas.length, 1);
      expect(atlas.layout, isNot(layout), reason: 'cells may have moved');
      expect(_handles(leaving), 1, reason: 'the copy is let go of');
      expect(_handles(staying), 2);
    });

    testWidgets('so is one that left while it was waiting', (tester) async {
      // Eight images fill the atlas; a ninth waits for room, holding a
      // handle, and then its particles are gone.
      final images = [
        for (var i = 0; i < 9; i++) _picture(500, const Color(0xFF40C4FF)),
      ];
      addTearDown(() {
        for (final image in images) {
          image.dispose();
        }
      });
      final owner = Object();
      addTearDown(() => ImageAtlas.release(owner));
      final atlas = ImageAtlas.of(owner)..beginPaint(1);
      _cells(atlas, images);
      atlas.beginPaint(2);
      expect(_cells(atlas, images), [0, 1, 2, 3, 4, 5, 6, 7, lessThan(0)]);
      expect(_handles(images[8]), 2);
      for (var paint = 3; paint < 300; paint++) {
        atlas.beginPaint(paint);
        _cells(atlas, images.sublist(0, 8));
      }
      expect(atlas.length, 8);
      expect(_handles(images[8]), 1);
    });

    testWidgets('paints are counted past what 32 bits hold', (tester) async {
      final images = [
        for (var i = 0; i < 9; i++) _picture(500, const Color(0xFF40C4FF)),
      ];
      addTearDown(() {
        for (final image in images) {
          image.dispose();
        }
      });
      final owner = Object();
      addTearDown(() => ImageAtlas.release(owner));
      // A year of frames, give or take.
      final atlas = ImageAtlas.of(owner)..stamp = 0x7FFFFFFE;
      atlas.beginPaint(1);
      _cells(atlas, images);
      atlas.beginPaint(2);
      expect(atlas.stamp, 0x80000000);
      expect(_cells(atlas, images.sublist(0, 8)), [0, 1, 2, 3, 4, 5, 6, 7]);
      // All eight are in use in this paint, whatever its number: none of
      // them is thrown out for the ninth.
      final layout = atlas.layout;
      expect(_cells(atlas, [images[8]]), [lessThan(0)]);
      expect(atlas.layout, layout);
      expect(atlas.length, 8);
      atlas.beginPaint(3);
      expect(_cells(atlas, images.sublist(0, 8)), [0, 1, 2, 3, 4, 5, 6, 7]);
    });
  });

  group('transfer', () {
    late ui.Image image;
    setUp(() => image = _picture(20, const Color(0xFF40C4FF)));
    tearDown(() => image.dispose());

    ImageAtlas atlasWithTheImage(Object owner, int paint) {
      final atlas = ImageAtlas.of(owner)..beginPaint(paint);
      _cells(atlas, [image]);
      atlas.beginPaint(paint + 1);
      expect(_cells(atlas, [image]), [0]);
      return atlas;
    }

    testWidgets('hands the atlas of one owner to another', (tester) async {
      final from = Object(), to = Object();
      addTearDown(() => ImageAtlas.release(from));
      addTearDown(() => ImageAtlas.release(to));
      final atlas = atlasWithTheImage(from, 1);
      ImageAtlas.transfer(from, to);
      expect(identical(ImageAtlas.of(to), atlas), isTrue);
      // With what is in it: the image is not copied or looked at again.
      atlas.beginPaint(3);
      expect(_cells(ImageAtlas.of(to), [image]), [0]);
      expect(_handles(image), 2);
      // The old owner has none any more.
      expect(identical(ImageAtlas.of(from), atlas), isFalse);
      expect(ImageAtlas.of(from).length, 0);
      // Releasing the old owner does not touch what it gave away.
      ImageAtlas.release(from);
      expect(atlas.length, 1);
    });

    testWidgets('does nothing for an owner that has none', (tester) async {
      final to = Object();
      addTearDown(() => ImageAtlas.release(to));
      final atlas = atlasWithTheImage(to, 1);
      ImageAtlas.transfer(Object(), to);
      expect(identical(ImageAtlas.of(to), atlas), isTrue);
      expect(atlas.length, 1);
      ImageAtlas.transfer(to, to);
      expect(identical(ImageAtlas.of(to), atlas), isTrue);
      expect(atlas.length, 1);
    });

    testWidgets('releases an atlas the new owner already had', (tester) async {
      final from = Object(), to = Object();
      addTearDown(() => ImageAtlas.release(from));
      addTearDown(() => ImageAtlas.release(to));
      final taken = atlasWithTheImage(from, 1);
      final replaced = atlasWithTheImage(to, 3);
      expect(_handles(image), 3);
      ImageAtlas.transfer(from, to);
      expect(identical(ImageAtlas.of(to), taken), isTrue);
      expect(replaced.length, 0);
      expect(_handles(image), 2, reason: 'its copy is disposed');
    });
  });
}
