// Image and text particles in batches: a long run of them — any mix of
// images, emoji and sizes — is drawn from an atlas in one drawVertices
// call, and looks like the particles drawn one by one.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';
import 'package:particles_flutter/src/painters/image_atlas.dart';

import 'support/pictures.dart';

/// A [width] × [height] test picture: a colored block with a lighter
/// corner (so that turning and mirroring it shows), opaque right up to its
/// edge unless [inset] leaves a transparent border.
ui.Image _picture(
  int width,
  int height,
  Color color, {
  double inset = 0,
}) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final area =
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()).deflate(inset);
  canvas
    ..drawRect(area, Paint()..color = color)
    ..drawRect(
      Rect.fromLTWH(area.left, area.top, area.width / 2, area.height / 3),
      Paint()..color = const Color(0xFFFFFFFF),
    );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(width, height);
  picture.dispose();
  return image;
}

Offset _spot(int i) => Offset(18.0 + (i % 10) * 22.5, 18.0 + (i ~/ 10) * 31);

/// Text particles of several strings and sizes, turned, scaled and faded
/// every which way.
List<Particle> _letters(int count) => [
      for (var i = 0; i < count; i++)
        TextParticle(
          text: const ['A', 'bc', '#', 'Wy'][i % 4],
          fontSize: 12.0 + (i % 3) * 4,
          color: Color.fromARGB(255, 255, 120 + i * 2, 255 - i * 3),
          velocity: Offset.zero,
          startPosition: _spot(i),
          lifetime: 1000,
          startScale: 0.6 + (i % 5) * 0.2,
          endScale: 0.6 + (i % 5) * 0.2,
          startOpacity: 0.4 + (i % 4) * 0.2,
          endOpacity: 0.4 + (i % 4) * 0.2,
        )..rotation = i * 0.53,
    ];

/// [count] particles that draw [image] at [size] logical pixels.
List<Particle> _stamps(ui.Image Function(int i) image, int count,
        {double size = 10, FilterQuality Function(int i)? filter}) =>
    [
      for (var i = 0; i < count; i++)
        ImageParticle(
          particleImage: image(i),
          width: size,
          height: size,
          filterQuality: filter?.call(i) ?? FilterQuality.low,
          color: Colors.white,
          velocity: Offset.zero,
          startPosition: _spot(i),
        )..rotation = i * 0.3,
    ];

/// What [atlas] answers when the paint in progress asks for [images],
/// which it is told have a transparent edge (so that it need not look).
List<int> _cells(ImageAtlas atlas, List<ui.Image> images) => [
      for (final image in images) atlas.cellOf(image, clearEdged: true),
    ];

/// An image particle joins a batch once the outermost pixels of its image
/// have been read back and found transparent. That takes real time.
Future<void> _letEdgesBeRead(WidgetTester tester) async {
  await tester
      .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
  await tester.pump(const Duration(milliseconds: 16));
}

void main() {
  testWidgets('a crowd of text particles is one drawVertices call',
      (tester) async {
    await tester.pumpWidget(host(Particles(particles: _letters(40))));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = paintCalls(tester);
    expect(drawing(calls), [#drawVertices]);
    expect(countOf(calls, #save), 0, reason: 'no per-particle transforms');
  });

  testWidgets('fewer than 32 are drawn one by one, as they always were',
      (tester) async {
    await tester.pumpWidget(host(Particles(particles: _letters(31))));
    await tester.pump(const Duration(milliseconds: 16));
    final calls = paintCalls(tester);
    expect(countOf(calls, #drawVertices), 0);
    expect(countOf(calls, #drawImageRect), 31);
  });

  testWidgets('batched: false and batchingEnabled switch it off',
      (tester) async {
    addTearDown(() => Particles.batchingEnabled = true);
    await tester.pumpWidget(host(Particles(
      batched: false,
      particles: _letters(40),
    )));
    await tester.pump(const Duration(milliseconds: 16));
    var calls = paintCalls(tester);
    expect(countOf(calls, #drawVertices), 0);
    expect(countOf(calls, #drawImageRect), 40);

    Particles.batchingEnabled = false;
    await tester.pumpWidget(host(Particles(
      key: const ValueKey(2),
      particles: _letters(40),
    )));
    await tester.pump(const Duration(milliseconds: 16));
    calls = paintCalls(tester);
    expect(countOf(calls, #drawVertices), 0);
    expect(countOf(calls, #drawImageRect), 40);
  });

  testWidgets('batched text is the same picture as unbatched text',
      (tester) async {
    for (final ratio in const [1.0, 2.0, 3.0]) {
      tester.view.devicePixelRatio = ratio;
      addTearDown(tester.view.reset);
      final plain = await render(
        tester,
        Particles(
            key: const ValueKey(0), batched: false, particles: _letters(60)),
        pixelRatio: ratio,
      );
      final batched = await render(
        tester,
        Particles(key: const ValueKey(1), particles: _letters(60)),
        pixelRatio: ratio,
      );
      expect(drawing(paintCalls(tester)), [#drawVertices]);
      final d = await compare(tester, plain, batched, 'text_${ratio.toInt()}x');
      expect(d.lit, greaterThan(3000), reason: 'something was drawn');
      // The atlas holds the very pixels drawImageRect samples, and text
      // has a transparent margin: nothing to tell the two apart.
      expect(d.mean, lessThan(0.02), reason: 'ratio $ratio: $d');
      expect(d.worst, lessThan(6), reason: 'ratio $ratio: $d');
    }
  });

  testWidgets('batched images are the same picture as unbatched images',
      (tester) async {
    final images = [
      _picture(24, 24, const Color(0xFF40C4FF), inset: 3),
      _picture(40, 20, const Color(0xFFFF5252)), // opaque to the edge
      _picture(9, 14, const Color(0xFF69F0AE), inset: 1), // drawn enlarged
      _picture(64, 64, const Color(0xFFFFD740), inset: 6),
    ];
    addTearDown(() {
      for (final image in images) {
        image.dispose();
      }
    });
    // Twelve of each image in a row, then the first one again.
    List<Particle> scene() => [
          for (var i = 0; i < 60; i++)
            ImageParticle(
              particleImage: images[(i ~/ 12) % 4],
              // Not the image's own proportions: stretched and squeezed.
              width: 7.0 + (i % 5) * 3,
              height: 6.0 + (i % 7) * 2,
              // The third image as hard pixels.
              filterQuality:
                  i ~/ 12 == 2 ? FilterQuality.none : FilterQuality.low,
              color: Color.fromRGBO(255, 255, 255, 0.5 + (i % 3) * 0.25),
              velocity: Offset.zero,
              startPosition: _spot(i),
              lifetime: 1000,
              // Negative scales turn the picture upside down.
              startScale: (i % 6 == 5 ? -1 : 1) * (0.7 + (i % 4) * 0.2),
              endScale: (i % 6 == 5 ? -1 : 1) * (0.7 + (i % 4) * 0.2),
            )..rotation = i * 0.41,
        ];
    for (final ratio in const [1.0, 2.0]) {
      tester.view.devicePixelRatio = ratio;
      addTearDown(tester.view.reset);
      final plain = await render(
        tester,
        Particles(
            key: ValueKey('plain $ratio'), batched: false, particles: scene()),
        pixelRatio: ratio,
      );
      final batchedScene =
          Particles(key: ValueKey('batched $ratio'), particles: scene());
      (await render(tester, batchedScene, pixelRatio: ratio)).dispose();
      await _letEdgesBeRead(tester);
      final batched = await render(tester, batchedScene, pixelRatio: ratio);
      // The first image is a batch; the twelve of the second, which is
      // opaque up to its edge, are drawn the ordinary way; the unfiltered
      // third is a batch of its own; the fourth and the first again share
      // one.
      expect(drawing(paintCalls(tester)), [
        #drawVertices,
        for (var i = 0; i < 12; i++) #drawImageRect,
        #drawVertices,
        #drawVertices,
      ]);
      final d =
          await compare(tester, plain, batched, 'images_${ratio.toInt()}x');
      expect(d.lit, greaterThan(3000), reason: 'something was drawn');
      // Every image in a batch has a transparent edge, so there is only
      // transparency around it either way. What is left is rounding, and
      // which side of a pixel boundary an unfiltered sample falls on.
      expect(d.mean, lessThan(0.05), reason: 'ratio $ratio: $d');
      expect(d.brightnessChange.abs(), lessThan(0.002),
          reason: 'ratio $ratio: $d');
    }
  });

  testWidgets(
      'an image joins a batch only once its edge is known to be transparent',
      (tester) async {
    final bordered = _picture(8, 8, const Color(0xFF40C4FF), inset: 1);
    final solid = _picture(8, 8, const Color(0xFFFF5252));
    addTearDown(bordered.dispose);
    addTearDown(solid.dispose);
    // Drawn at more than twice their size: where a soft edge would show.
    List<Particle> scene() => [
          for (var i = 0; i < 40; i++)
            ImageParticle(
              particleImage: i % 20 < 15 ? bordered : solid,
              width: 18,
              height: 18,
              color: Colors.white,
              velocity: Offset.zero,
              startPosition: _spot(i),
            )..rotation = i * 0.41,
        ];
    final plain = await render(
      tester,
      Particles(key: const ValueKey(0), batched: false, particles: scene()),
    );
    // Before the pixels have been read back, neither is trusted.
    final batchedScene = Particles(key: const ValueKey(1), particles: scene());
    (await render(tester, batchedScene)).dispose();
    expect(countOf(paintCalls(tester), #drawImageRect), 40);

    await _letEdgesBeRead(tester);
    final batched = await render(tester, batchedScene);
    final calls = paintCalls(tester);
    expect(countOf(calls, #drawImageRect), 10,
        reason: 'the solid one keeps its crisp, anti-aliased edge');
    expect(countOf(calls, #drawVertices), 2,
        reason: 'the bordered ones are batched, before and after');
    final d = await compare(tester, plain, batched, 'images_enlarged');
    expect(d.lit, greaterThan(3000), reason: 'something was drawn');
    expect(d.mean, lessThan(0.05), reason: '$d');
  });

  testWidgets('an image too big for the atlas is drawn the ordinary way',
      (tester) async {
    final small = _picture(48, 48, const Color(0xFF40C4FF), inset: 2);
    final huge = _picture(ImageAtlas.maxSide + 1, 8, const Color(0xFFFF5252));
    addTearDown(small.dispose);
    addTearDown(huge.dispose);
    await tester.pumpWidget(host(Particles(
      particles: _stamps((i) => i == 20 ? huge : small, 41),
    )));
    await tester.pump(const Duration(milliseconds: 16));
    paintCalls(tester);
    await _letEdgesBeRead(tester);
    expect(drawing(paintCalls(tester)),
        [#drawVertices, #drawImageRect, #drawVertices]);
  });

  testWidgets('a few batchable particles between others are not a batch',
      (tester) async {
    final small = _picture(48, 48, const Color(0xFF40C4FF), inset: 2);
    final huge = _picture(ImageAtlas.maxSide + 1, 8, const Color(0xFFFF5252));
    addTearDown(small.dispose);
    addTearDown(huge.dispose);
    // Seven that could be batched, one that cannot, and so on: a draw call
    // for every seven would cost more than drawing them.
    await tester.pumpWidget(host(Particles(
      particles: _stamps((i) => i % 8 == 7 ? huge : small, 40),
    )));
    await tester.pump(const Duration(milliseconds: 16));
    paintCalls(tester);
    await _letEdgesBeRead(tester);
    var calls = paintCalls(tester);
    expect(countOf(calls, #drawVertices), 0);
    expect(countOf(calls, #drawImageRect), 40);

    // Eight in a row are.
    await tester.pumpWidget(host(Particles(
      key: const ValueKey(2),
      particles: _stamps((i) => i % 9 == 8 ? huge : small, 45),
    )));
    await tester.pump(const Duration(milliseconds: 16));
    paintCalls(tester);
    await _letEdgesBeRead(tester);
    calls = paintCalls(tester);
    expect(countOf(calls, #drawVertices), 5);
    expect(countOf(calls, #drawImageRect), 5);
  });

  testWidgets('text and images share a batch; sprites do not join it',
      (tester) async {
    final image = _picture(48, 48, const Color(0xFF40C4FF), inset: 2);
    addTearDown(image.dispose);
    await tester.pumpWidget(host(Particles(
      particles: [
        for (var i = 0; i < 40; i++)
          CircularParticle(
            radius: 2,
            color: Colors.white,
            velocity: Offset.zero,
            startPosition: _spot(i),
          ),
        ..._letters(20),
        ..._stamps((_) => image, 20),
        for (var i = 0; i < 40; i++)
          RectangularParticle(
            width: 4,
            height: 6,
            color: Colors.white,
            velocity: Offset.zero,
            startPosition: _spot(i),
          ),
      ],
    )));
    await tester.pump(const Duration(milliseconds: 16));
    paintCalls(tester);
    await _letEdgesBeRead(tester);
    expect(drawing(paintCalls(tester)),
        [#drawRawAtlas, #drawVertices, #drawVertices]);
  });

  testWidgets('a blend mode reaches the batch', (tester) async {
    await tester.pumpWidget(host(Particles(
      blendMode: BlendMode.plus,
      particles: _letters(40),
    )));
    await tester.pump(const Duration(milliseconds: 16));
    final call = paintCalls(tester)
        .singleWhere((c) => c.invocation.memberName == #drawVertices);
    expect(call.invocation.positionalArguments[1], BlendMode.modulate);
    final paint = call.invocation.positionalArguments.whereType<Paint>().single;
    expect(paint.blendMode, BlendMode.plus);
    expect(paint.shader, isNotNull);
  });

  testWidgets('burst particles are batched too, skipping expired ones',
      (tester) async {
    final controller = BurstEmitterController();
    var built = 0;
    await tester.pumpWidget(host(Particles(
      particles: const [],
      burstEmitters: [
        BurstEmitter(
          controller: controller,
          particleCount: 70,
          particleFactory: (_, __) => TextParticle(
            text: const ['x', 'y'][built % 2],
            fontSize: 14,
            velocity: Offset.zero,
            // Half of them are gone quickly.
            lifetime: (built++).isEven ? 0.2 : 5,
          ),
        ),
      ],
    )));
    controller.trigger();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(drawing(paintCalls(tester)), [#drawVertices]);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    // 35 survivors: still a batch.
    expect(drawing(paintCalls(tester)), [#drawVertices]);
  });

  testWidgets('an emitter that is rebuilt on every frame still gets its batch',
      (tester) async {
    final controller = BurstEmitterController();
    // The emitter is made in build, as the README allows: a new object
    // every time the parent rebuilds, which here is every frame.
    Widget scene(int frame) => host(Particles(
          key: const ValueKey('scene'),
          particles: const [],
          burstEmitters: [
            BurstEmitter(
              controller: controller,
              particleCount: 60,
              particleFactory: (i, _) => TextParticle(
                text: const ['x', 'y', 'z'][i % 3],
                fontSize: 14,
                velocity: Offset.zero,
                lifetime: 5,
              ),
            ),
          ],
        ));
    await tester.pumpWidget(scene(0));
    controller.trigger();
    const frameTime = Duration(milliseconds: 16);
    BurstEmitter emitter() =>
        tester.widget<Particles>(find.byType(Particles)).burstEmitters.single;
    await tester.pumpWidget(scene(1), duration: frameTime);
    await tester.pumpWidget(scene(2), duration: frameTime);
    final first = emitter();
    final atlas = ImageAtlas.of(first);
    for (var frame = 3; frame <= 12; frame++) {
      // One frame, one rebuild, one new emitter: no emitter is painted
      // twice, so an atlas that started over with each would never have
      // seen an image often enough to take it in.
      await tester.pumpWidget(scene(frame), duration: frameTime);
      expect(emitter(), isNot(same(first)));
      expect(identical(ImageAtlas.of(emitter()), atlas), isTrue,
          reason: 'the atlas went on to the new emitter (frame $frame)');
    }
    expect(drawing(paintCalls(tester)), [#drawVertices]);
  });

  testWidgets('ParticleEffect.emoji is one draw call', (tester) async {
    await tester.pumpWidget(host(const ParticleEffect.emoji(
      emojis: ['a', 'b', 'c'],
      count: 120,
      seed: 3,
    )));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final calls = paintCalls(tester);
    expect(countOf(calls, #drawVertices), 1);
    expect(countOf(calls, #drawImageRect), 0);
  });

  group('the atlas', () {
    testWidgets('holds every image once, whoever asks', (tester) async {
      final images = [
        for (var i = 0; i < 5; i++)
          _picture(20 + i * 7, 30 - i * 3, const Color(0xFF40C4FF)),
      ];
      addTearDown(() {
        for (final image in images) {
          image.dispose();
        }
      });
      final owner = Object();
      addTearDown(() => ImageAtlas.release(owner));
      final atlas = ImageAtlas.of(owner)..beginPaint(1);
      // New in this paint: they may be gone by the next.
      expect(_cells(atlas, images), everyElement(lessThan(0)));
      expect(atlas.length, 0);
      atlas.beginPaint(2);
      final cells = _cells(atlas, images);
      expect(cells, [0, 1, 2, 3, 4]);
      expect(_cells(atlas, images), cells);
      expect(atlas.length, 5);
      for (var i = 0; i < 5; i++) {
        // A pixel of transparent border all round.
        final rects = atlas.rects, sizes = atlas.sizes;
        expect(rects[i * 4 + 2] - rects[i * 4], images[i].width + 2);
        expect(rects[i * 4 + 3] - rects[i * 4 + 1], images[i].height + 2);
        expect(sizes[i * 2], images[i].width);
        expect(sizes[i * 2 + 1], images[i].height);
        for (var j = 0; j < i; j++) {
          final a = Rect.fromLTRB(rects[i * 4], rects[i * 4 + 1],
              rects[i * 4 + 2], rects[i * 4 + 3]);
          final b = Rect.fromLTRB(rects[j * 4], rects[j * 4 + 1],
              rects[j * 4 + 2], rects[j * 4 + 3]);
          expect(a.overlaps(b), isFalse, reason: 'cells $i and $j');
        }
      }
    });

    testWidgets('can be released with its owner', (tester) async {
      final image = _picture(20, 20, const Color(0xFF40C4FF));
      addTearDown(image.dispose);
      final owner = Object();
      final atlas = ImageAtlas.of(owner)..beginPaint(1);
      _cells(atlas, [image]);
      atlas.beginPaint(2);
      expect(_cells(atlas, [image]), [0]);
      expect(identical(ImageAtlas.of(owner), atlas), isTrue);
      ImageAtlas.release(owner);
      expect(atlas.length, 0);
      // The image itself is the caller's, and is still good.
      expect(image.debugDisposed, isFalse);
      final next = ImageAtlas.of(owner)..beginPaint(3);
      expect(identical(next, atlas), isFalse);
      _cells(next, [image]);
      next.beginPaint(4);
      expect(_cells(next, [image]), [0]);
      ImageAtlas.release(owner);
      ImageAtlas.release(Object()); // nothing to release: no error
    });

    testWidgets('makes room by dropping what is no longer drawn',
        (tester) async {
      // Eight 500 px images fill the atlas.
      final images = [
        for (var i = 0; i < 10; i++)
          _picture(500, 500, const Color(0xFF40C4FF)),
      ];
      addTearDown(() {
        for (final image in images) {
          image.dispose();
        }
      });
      final owner = Object();
      addTearDown(() => ImageAtlas.release(owner));
      final atlas = ImageAtlas.of(owner)..beginPaint(1);
      _cells(atlas, images.sublist(0, 9));
      atlas.beginPaint(2);
      expect(_cells(atlas, images.sublist(0, 8)), [0, 1, 2, 3, 4, 5, 6, 7]);
      // All eight are in use in this paint: the ninth has to wait.
      final layout = atlas.layout;
      expect(_cells(atlas, [images[8]]), [lessThan(0)]);
      expect(atlas.layout, layout, reason: 'nothing moved');
      expect(atlas.length, 8);
      // A tenth turns up.
      expect(_cells(atlas, [images[9]]), [lessThan(0)]);

      // A later paint that only draws two of them, then the new one: the
      // six that were not asked for go, and the cells move.
      atlas.beginPaint(3);
      expect(_cells(atlas, [images[3], images[5], images[9]]), [3, 5, 2]);
      expect(atlas.layout, isNot(layout));
      expect(atlas.length, 3);
      expect(_cells(atlas, [images[3], images[5]]), [0, 1]);
      // The one that was turned away is welcome now.
      expect(_cells(atlas, [images[8]]), [3]);
    });

    testWidgets('a scene with more images than fit still draws them all',
        (tester) async {
      final images = [
        for (var i = 0; i < 10; i++)
          _picture(
              500, 500, Color.fromARGB(255, 40 + i * 20, 200 - i * 10, 255),
              inset: 20),
      ];
      addTearDown(() {
        for (final image in images) {
          image.dispose();
        }
      });
      final plain = await render(
        tester,
        Particles(
          key: const ValueKey(0),
          batched: false,
          particles: _stamps((i) => images[i % 10], 50, size: 16),
        ),
      );
      final batchedScene = Particles(
        key: const ValueKey(1),
        particles: _stamps((i) => images[i % 10], 50, size: 16),
      );
      (await render(tester, batchedScene)).dispose();
      await _letEdgesBeRead(tester);
      final batched = await render(tester, batchedScene);
      final calls = paintCalls(tester);
      expect(countOf(calls, #drawImageRect), 10,
          reason: 'two images of ten found no room: five particles each');
      expect(countOf(calls, #drawVertices), 5,
          reason: 'the eight that did, five times over');
      final d = await compare(tester, plain, batched, 'images_overflow');
      expect(d.lit, greaterThan(3000), reason: 'something was drawn');
      expect(d.mean, lessThan(0.3), reason: '$d');
    });

    testWidgets('images swapped in later replace the ones that left',
        (tester) async {
      final first = [
        for (var i = 0; i < 8; i++)
          _picture(500, 500, const Color(0xFF40C4FF), inset: 10),
      ];
      final second = [
        for (var i = 0; i < 8; i++)
          _picture(500, 500, const Color(0xFFFF5252), inset: 10),
      ];
      addTearDown(() {
        for (final image in [...first, ...second]) {
          image.dispose();
        }
      });
      final particles = _stamps((i) => first[i % 8], 40);
      await tester.pumpWidget(host(Particles(particles: particles)));
      await tester.pump(const Duration(milliseconds: 16));
      paintCalls(tester);
      await _letEdgesBeRead(tester);
      expect(drawing(paintCalls(tester)), [#drawVertices]);

      // New particles with new images, in the same list.
      final replacements = _stamps((i) => second[i % 8], 40);
      for (var i = 0; i < particles.length; i++) {
        particles[i] = replacements[i];
      }
      await tester.pump(const Duration(milliseconds: 16));
      paintCalls(tester);
      await _letEdgesBeRead(tester);
      expect(drawing(paintCalls(tester)), [#drawVertices]);
      expect(ImageAtlas.of(particles).length, 8,
          reason: 'the first eight made room for the second eight');
    });
  });
}
