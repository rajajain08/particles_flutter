// ParticleEffect.text and ParticleEffect.shape: particles that assemble
// into a word, an icon or an image, hold it, morph when it changes and
// make way for the pointer.
import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

const _canvas = Size(400, 300);

Widget _host(Widget effect, {Size size = _canvas}) => MaterialApp(
      home: Center(
        child: SizedBox(width: size.width, height: size.height, child: effect),
      ),
    );

Particles _engine(WidgetTester tester) =>
    tester.widget<Particles>(find.byType(Particles));

Future<void> _run(WidgetTester tester, double seconds) async {
  final ticks = (seconds * 60).round();
  for (var i = 0; i < ticks; i++) {
    await tester.pump(const Duration(microseconds: 16667));
  }
}

/// Lets the off-frame work (drawing the text, reading it back) finish,
/// then builds with the result.
Future<void> _sampled(WidgetTester tester, {int rounds = 6}) async {
  for (var i = 0; i < rounds; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
    await tester.pump();
  }
}

/// Shows [effect] and waits until its particles are sitting still.
Future<List<Particle>> _assembled(
  WidgetTester tester,
  Widget effect, {
  Size size = _canvas,
}) async {
  await tester.pumpWidget(_host(effect, size: size));
  await _sampled(tester);
  await _run(tester, 4);
  return _engine(tester).particles;
}

/// The pixels of [text] as the effect lays it out: sampled with the
/// package's own sampler and centered on a canvas of [size].
Future<Set<(int, int)>> _glyphPixels(
  WidgetTester tester,
  String text, {
  required double fontSize,
  String? fontFamily,
  Size size = _canvas,
}) async {
  late List<Offset> points;
  await tester.runAsync(() async {
    points = await ParticleShapeSampler.fromText(
      text,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        fontFamily: fontFamily,
        color: Colors.white,
      ),
      step: 1,
      alphaThreshold: 96,
    );
  });
  final centered = ParticleShapeSampler.centered(points, size);
  return {for (final p in centered) (p.dx.round(), p.dy.round())};
}

/// How far [point] is from the nearest of [pixels], up to [limit].
double _distanceTo(Set<(int, int)> pixels, Offset point, {int limit = 12}) {
  final x = point.dx.round(), y = point.dy.round();
  var best = double.infinity;
  for (var dy = -limit; dy <= limit; dy++) {
    for (var dx = -limit; dx <= limit; dx++) {
      if (!pixels.contains((x + dx, y + dy))) continue;
      final d =
          (Offset((x + dx).toDouble(), (y + dy).toDouble()) - point).distance;
      if (d < best) best = d;
    }
  }
  return best;
}

Rect _boundsOf(Iterable<Offset> points) {
  var rect = Rect.fromPoints(points.first, points.first);
  for (final p in points) {
    rect = rect.expandToInclude(Rect.fromPoints(p, p));
  }
  return rect;
}

/// The farthest any particle is from the point it belongs on.
double _worstOffTarget(List<Particle> particles) => particles
    .map((p) => (p.position - p.target!).distance)
    .fold(0.0, (a, b) => max(a, b));

/// A red disc on nothing, as a PNG.
Future<Uint8List> _discPng({Color color = const Color(0xFFFF0000)}) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawCircle(const Offset(20, 20), 18, Paint()..color = color);
  final picture = recorder.endRecording();
  final image = await picture.toImage(40, 40);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();
  return bytes!.buffer.asUint8List();
}

/// A triangle drawn as an outline [stroke] pixels wide, 512 pixels across,
/// as a PNG: line art, which never fills a patch of the picture.
Future<Uint8List> _outlinePng({double stroke = 2}) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawPath(
    Path()
      ..moveTo(256, 20)
      ..lineTo(492, 480)
      ..lineTo(20, 480)
      ..close(),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = const Color(0xFFFFFFFF),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(512, 512);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();
  return bytes!.buffer.asUint8List();
}

/// How far [point] is from the segment between [a] and [b].
double _distanceToSegment(Offset point, Offset a, Offset b) {
  final along = b - a;
  final t = (((point - a).dx * along.dx + (point - a).dy * along.dy) /
          along.distanceSquared)
      .clamp(0.0, 1.0);
  return (point - (a + along * t)).distance;
}

/// An image that never arrives.
class _StalledImage extends ImageProvider<_StalledImage> {
  @override
  Future<_StalledImage> obtainKey(ImageConfiguration configuration) =>
      Future.value(this);

  @override
  ImageStreamCompleter loadImage(
          _StalledImage key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(Completer<ImageInfo>().future);
}

void main() {
  group('ParticleEffect.text', () {
    testWidgets('shows nothing until the points are ready', (tester) async {
      await tester
          .pumpWidget(_host(const ParticleEffect.text(text: 'HI', seed: 1)));
      expect(find.byType(Particles), findsNothing);
      // It holds its place all the same.
      expect(tester.getSize(find.byType(ParticleEffect)), _canvas);
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(Particles), findsNothing);

      await _sampled(tester);
      expect(find.byType(Particles), findsOneWidget);
      expect(tester.getSize(find.byType(Particles)), _canvas);
      expect(_engine(tester).particles, isNotEmpty);
      // Nothing has moved yet: they start out scattered, and unseen.
      for (final p in _engine(tester).particles) {
        expect(p.currentOpacity, 0);
      }
    });

    testWidgets('the particles fly in and end up on the letters',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.text(
        text: 'HI',
        fontSize: 80,
        seed: 2,
      )));
      await _sampled(tester);
      final particles = _engine(tester).particles;
      final glyph = await _glyphPixels(tester, 'HI', fontSize: 80);
      expect(glyph.length, greaterThan(2000));

      // Scattered over the canvas at first, most of them off the letters.
      final scattered =
          particles.where((p) => _distanceTo(glyph, p.position) > 6).length;
      expect(scattered, greaterThan(particles.length ~/ 3));

      await _run(tester, 4);
      for (final p in particles) {
        expect(_distanceTo(glyph, p.position), lessThan(2.5),
            reason: 'a particle is off the letters at ${p.position}');
        expect(p.currentVelocity.distance, lessThan(12));
        expect(p.currentOpacity, greaterThan(0.6));
      }

      // And they cover the letters, not just a corner of them: nowhere on
      // the glyph is far from a particle.
      final pitch = sqrt(glyph.length / particles.length);
      final cells = <(int, int)>{
        for (final p in particles)
          ((p.position.dx / pitch).floor(), (p.position.dy / pitch).floor()),
      };
      var uncovered = 0;
      for (final (x, y) in glyph) {
        final cx = (x / pitch).floor(), cy = (y / pitch).floor();
        var near = false;
        for (var dy = -1; dy <= 1 && !near; dy++) {
          for (var dx = -1; dx <= 1 && !near; dx++) {
            near = cells.contains((cx + dx, cy + dy));
          }
        }
        if (!near) uncovered++;
      }
      expect(uncovered / glyph.length, lessThan(0.01));
    });

    testWidgets('with a real typeface: on the strokes, out of the holes',
        (tester) async {
      // The test font draws every letter as a box. The Flutter SDK ships
      // Roboto; with it the letters have strokes, bowls and counters.
      final root = Platform.environment['FLUTTER_ROOT'];
      final font =
          File('$root/bin/cache/artifacts/material_fonts/Roboto-Black.ttf');
      if (root == null || !font.existsSync()) {
        markTestSkipped('Roboto is not in the Flutter SDK cache');
        return;
      }
      await tester.runAsync(() async {
        final loader = FontLoader('RealSans')
          ..addFont(Future.value(ByteData.view(font.readAsBytesSync().buffer)));
        await loader.load();
      });

      final particles = await _assembled(
        tester,
        const ParticleEffect.text(
          text: 'BOO',
          fontSize: 110,
          fontFamily: 'RealSans',
          seed: 4,
        ),
      );
      final glyph = await _glyphPixels(tester, 'BOO',
          fontSize: 110, fontFamily: 'RealSans');
      // The letters really have holes: the middle of an O is empty.
      final box = _boundsOf(glyph.map((p) => Offset(p.$1 + 0.0, p.$2 + 0.0)));
      expect(glyph.length, lessThan(box.width * box.height * 0.75));

      expect(particles.length, greaterThan(300));
      for (final p in particles) {
        expect(_distanceTo(glyph, p.position), lessThan(2.5),
            reason: 'a particle sits in a hole or outside, at ${p.position}');
      }
    });

    testWidgets('they shimmer, very slightly', (tester) async {
      final particles = await _assembled(
        tester,
        const ParticleEffect.text(text: 'HI', fontSize: 80, seed: 5),
      );
      final watched = particles.take(40).toList();
      final lowest = List.filled(watched.length, 2.0);
      final highest = List.filled(watched.length, 0.0);
      final strayed = List.filled(watched.length, 0.0);
      for (var frame = 0; frame < 240; frame++) {
        await tester.pump(const Duration(microseconds: 16667));
        for (var i = 0; i < watched.length; i++) {
          final p = watched[i];
          lowest[i] = min(lowest[i], p.currentOpacity);
          highest[i] = max(highest[i], p.currentOpacity);
          strayed[i] = max(strayed[i], (p.position - p.target!).distance);
        }
      }
      for (var i = 0; i < watched.length; i++) {
        // Each one glints…
        expect(highest[i] - lowest[i], greaterThan(0.1));
        // …without ever going dark or wandering off.
        expect(lowest[i], greaterThan(0.6));
        expect(strayed[i], lessThan(1.5));
      }
    });

    testWidgets('a new word morphs the same particles; nothing restarts',
        (tester) async {
      Widget word(String text) =>
          _host(ParticleEffect.text(text: text, fontSize: 60, seed: 6));
      await tester.pumpWidget(word('HI'));
      await _sampled(tester);
      await _run(tester, 4);
      final engineState = tester.state(find.byType(Particles));
      final list = _engine(tester).particles;
      final before = List.of(list);
      final places = [for (final p in before) p.position];
      final hi = await _glyphPixels(tester, 'HI', fontSize: 60);
      final hello = await _glyphPixels(tester, 'HELLO', fontSize: 60);
      expect(_worstOffTarget(before), lessThan(1.5));

      await tester.pumpWidget(word('HELLO'));
      // Until the new points have been taken, the old word stays as it is.
      await tester.pump(const Duration(milliseconds: 16));
      expect(_engine(tester).particles, hasLength(before.length));
      await _sampled(tester);

      // The same engine, the same list, and every particle that was there
      // is still there: the word is longer, so more have joined them.
      expect(tester.state(find.byType(Particles)), same(engineState));
      expect(_engine(tester).particles, same(list));
      expect(list.length, greaterThan(before.length * 2));
      expect(list.toSet().containsAll(before), isTrue);
      expect(list.toSet(), hasLength(list.length));

      // No pop: a frame later nobody has jumped, and the newcomers have
      // come out of particles that were there, unseen at first.
      await tester.pump(const Duration(milliseconds: 16));
      for (var i = 0; i < before.length; i++) {
        expect((before[i].position - places[i]).distance, lessThan(4));
      }
      final recruits = list.where((p) => !before.contains(p)).toList();
      for (final recruit in recruits) {
        expect(_distanceTo(hi, recruit.position), lessThan(4));
        expect(recruit.currentOpacity, lessThan(0.1));
      }

      await _run(tester, 4);
      for (final p in list) {
        expect(_distanceTo(hello, p.position), lessThan(2.5));
        expect(p.currentOpacity, greaterThan(0.6));
      }
      // They spread over the whole new word.
      final spread = _boundsOf(list.map((p) => p.position));
      final wanted =
          _boundsOf(hello.map((p) => Offset(p.$1 + 0.0, p.$2 + 0.0)));
      expect(spread.width, greaterThan(wanted.width - 8));
    });

    testWidgets('a shorter word: the spare particles fade out, then go',
        (tester) async {
      Widget word(String text) =>
          _host(ParticleEffect.text(text: text, fontSize: 60, seed: 7));
      await tester.pumpWidget(word('HELLO'));
      await _sampled(tester);
      await _run(tester, 4);
      final list = _engine(tester).particles;
      final before = List.of(list);
      final i = await _glyphPixels(tester, 'I', fontSize: 60);

      await tester.pumpWidget(word('I'));
      await _sampled(tester);
      // Nobody has been taken away yet…
      expect(list, hasLength(before.length));
      await _run(tester, 0.3);
      // …the spare ones are fading on their way to a neighbour's place…
      final fading = list.where((p) => p.currentOpacity < 0.5).length;
      expect(fading, greaterThan(before.length ~/ 2));
      await _run(tester, 3);
      // …and then they are gone, and the rest are the old particles.
      expect(list.length, lessThan(before.length ~/ 2));
      expect(before.toSet().containsAll(list), isTrue);
      for (final p in list) {
        expect(_distanceTo(i, p.position), lessThan(2.5));
      }

      // An empty text empties the canvas the same way, and a word after
      // it fills the same engine again.
      final engineState = tester.state(find.byType(Particles));
      await tester.pumpWidget(word(''));
      await _sampled(tester);
      await _run(tester, 1.5);
      expect(list, isEmpty);
      expect(tester.state(find.byType(Particles)), same(engineState));
      await tester.pumpWidget(word('HI'));
      await _sampled(tester);
      await _run(tester, 4);
      expect(tester.state(find.byType(Particles)), same(engineState));
      expect(_engine(tester).particles, same(list));
      expect(list, isNotEmpty);
      expect(_worstOffTarget(list), lessThan(1.5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the text changing while it is being sampled: the last wins',
        (tester) async {
      Widget word(String text) =>
          _host(ParticleEffect.text(text: text, fontSize: 50, seed: 8));
      await tester.pumpWidget(word('A'));
      await tester.pumpWidget(word('ABCDE'));
      await tester.pumpWidget(word('ABC'));
      await _sampled(tester);
      await _run(tester, 4);
      final abc = await _glyphPixels(tester, 'ABC', fontSize: 50);
      final particles = _engine(tester).particles;
      expect(particles, isNotEmpty);
      for (final p in particles) {
        expect(_distanceTo(abc, p.position), lessThan(2.5));
      }
      final spread = _boundsOf(particles.map((p) => p.position));
      final wanted = _boundsOf(abc.map((p) => Offset(p.$1 + 0.0, p.$2 + 0.0)));
      expect(spread.width, closeTo(wanted.width, 8));

      // And again while it is on screen: several changes in a row.
      await tester.pumpWidget(word('ABCDEF'));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pumpWidget(word('A'));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pumpWidget(word('AB'));
      await _sampled(tester);
      await _run(tester, 4);
      final ab = await _glyphPixels(tester, 'AB', fontSize: 50);
      for (final p in _engine(tester).particles) {
        expect(_distanceTo(ab, p.position), lessThan(2.5));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('taken off the screen while it is being sampled',
        (tester) async {
      await tester
          .pumpWidget(_host(const ParticleEffect.text(text: 'GONE', seed: 9)));
      await tester.pumpWidget(_host(const SizedBox()));
      await _sampled(tester);
      expect(find.byType(Particles), findsNothing);
      expect(tester.takeException(), isNull);

      // And while a change of word is being sampled.
      await tester
          .pumpWidget(_host(const ParticleEffect.text(text: 'ONE', seed: 9)));
      await _sampled(tester);
      await tester
          .pumpWidget(_host(const ParticleEffect.text(text: 'TWO', seed: 9)));
      await tester.pumpWidget(_host(const SizedBox()));
      await _sampled(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the mouse parts the particles and they flow back',
        (tester) async {
      final particles = await _assembled(
        tester,
        const ParticleEffect.text(text: 'HI', fontSize: 80, seed: 10),
      );
      expect(_worstOffTarget(particles), lessThan(1.5));
      // The middle of the canvas is the middle of the word.
      final where = tester.getCenter(find.byType(ParticleEffect));
      const local = Offset(200, 150);
      final near =
          particles.where((p) => (p.target! - local).distance < 20).toList();
      expect(near.length, greaterThan(10));

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: where - const Offset(150, 0));
      await mouse.moveTo(where);
      await _run(tester, 1.2);
      // A hole has opened around the pointer…
      for (final p in particles) {
        expect((p.position - local).distance, greaterThan(22));
      }
      for (final p in near) {
        expect((p.position - p.target!).distance, greaterThan(8));
      }
      // …and only around it.
      final far = particles.where((p) => (p.target! - local).distance > 75);
      expect(far, isNotEmpty);
      for (final p in far) {
        expect((p.position - p.target!).distance, lessThan(1.5));
      }

      // The mouse leaves the effect: everything flows back.
      await mouse.moveTo(where + const Offset(0, 400));
      await _run(tester, 2.5);
      expect(_worstOffTarget(particles), lessThan(1.5));
      await mouse.removePointer();
    });

    testWidgets('a mouse button released outside the effect lets them return',
        (tester) async {
      final particles = await _assembled(
        tester,
        const ParticleEffect.text(text: 'HELLO', fontSize: 70, seed: 24),
      );
      final box = tester.getRect(find.byType(ParticleEffect));
      // Pressed on the left end of the word, dragged out past the left
      // edge of the effect, and let go there.
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: box.centerLeft + const Offset(30, 0));
      await mouse.down(box.centerLeft + const Offset(30, 0));
      await _run(tester, 0.5);
      expect(_worstOffTarget(particles), greaterThan(8));
      await mouse.moveTo(box.centerLeft + const Offset(-12, 0));
      await mouse.up();
      await _run(tester, 2.5);
      expect(_worstOffTarget(particles), lessThan(1.5),
          reason: 'nothing is left pushed away by a pointer that has gone');
      await mouse.removePointer();
    });

    testWidgets('a touch scatters them; lifting the finger lets them return',
        (tester) async {
      final particles = await _assembled(
        tester,
        const ParticleEffect.text(text: 'HI', fontSize: 80, seed: 11),
      );
      final where = tester.getCenter(find.byType(ParticleEffect));
      const local = Offset(200, 150);
      final near =
          particles.where((p) => (p.target! - local).distance < 30).toList();

      // A quick tap is enough to send the ones around it flying.
      await tester.tapAt(where);
      await _run(tester, 0.15);
      final kicked =
          near.where((p) => (p.position - p.target!).distance > 6).length;
      expect(kicked, greaterThan(near.length ~/ 2));
      await _run(tester, 2.5);
      expect(_worstOffTarget(particles), lessThan(1.5));

      // A finger held down keeps them away; they return when it lifts.
      final finger = await tester.startGesture(where);
      await _run(tester, 1);
      for (final p in particles) {
        expect((p.position - local).distance, greaterThan(22));
      }
      await finger.up();
      await _run(tester, 2.5);
      expect(_worstOffTarget(particles), lessThan(1.5));
    });

    testWidgets('interactive: false takes no notice of the pointer',
        (tester) async {
      final particles = await _assembled(
        tester,
        const ParticleEffect.text(
            text: 'HI', fontSize: 80, seed: 12, interactive: false),
      );
      final where = tester.getCenter(find.byType(ParticleEffect));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: where);
      await tester.tapAt(where);
      await _run(tester, 1);
      expect(_worstOffTarget(particles), lessThan(1.5));
      await mouse.removePointer();
    });

    testWidgets('it takes no pointer event from the widgets around it',
        (tester) async {
      var under = 0, child = 0;
      await tester.pumpWidget(MaterialApp(
        home: Stack(children: [
          Align(
            alignment: Alignment.topCenter,
            child: ElevatedButton(
                onPressed: () => under++, child: const Text('under')),
          ),
          Positioned.fill(
            child: ParticleEffect.text(
              text: 'OVER',
              seed: 13,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: ElevatedButton(
                    onPressed: () => child++, child: const Text('child')),
              ),
            ),
          ),
        ]),
      ));
      await _sampled(tester);
      await _run(tester, 1);
      expect(_engine(tester).particles, isNotEmpty);
      await tester.tap(find.text('under'));
      await tester.tap(find.text('child'));
      expect(under, 1, reason: 'a tap went through the effect');
      expect(child, 1, reason: 'the wrapped child is tapped as usual');
    });

    testWidgets('count is the number of particles; by default it follows size',
        (tester) async {
      for (final count in [1, 7, 50, 60, 300, 1500]) {
        final particles = await _assembled(
          tester,
          ParticleEffect.text(text: 'HI', seed: 14, count: count),
        );
        expect(particles, hasLength(count));
        // Every one has a place of its own, and the places are spread
        // over the word.
        expect(particles.every((p) => p.target != null), isTrue);
        expect({for (final p in particles) p.target}, hasLength(count),
            reason: 'no two particles share a place');
        if (count >= 60) {
          final spread = _boundsOf(particles.map((p) => p.target!));
          expect(spread.width, greaterThan(150));
        }
        await tester.pumpWidget(const SizedBox());
      }

      Future<int> defaultCount(Size size) async {
        final particles = await _assembled(
          tester,
          const ParticleEffect.text(text: 'HELLO', seed: 14),
          size: size,
        );
        final count = particles.length;
        // The word fits the box, with room around it.
        final box = _boundsOf(particles.map((p) => p.target!));
        expect(box.width, inInclusiveRange(size.width * 0.6, size.width * 0.9));
        expect(box.left, greaterThan(0));
        expect(box.right, lessThan(size.width));
        expect(box.center.dx, closeTo(size.width / 2, 2));
        expect(box.center.dy, closeTo(size.height / 2, 2));
        await tester.pumpWidget(const SizedBox());
        return count;
      }

      tester.view.physicalSize = const Size(1300, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final small = await defaultCount(const Size(300, 160));
      final wide = await defaultCount(const Size(1200, 420));
      // Enough dots to read the word at 300 px, not a flood at 1200 px.
      // (The test font draws solid boxes, which take two or three times
      // the dots real letters do.)
      expect(small, inInclusiveRange(250, 3200));
      expect(wide, inInclusiveRange(1500, 4600));
      expect(wide, greaterThan(small * 1.4));
    });

    testWidgets('alignment and fontSize place and size the word',
        (tester) async {
      Future<Rect> box(Alignment alignment, {double? fontSize}) async {
        final particles = await _assembled(
          tester,
          ParticleEffect.text(
            text: 'HI',
            seed: 15,
            alignment: alignment,
            fontSize: fontSize,
          ),
        );
        final rect = _boundsOf(particles.map((p) => p.target!));
        await tester.pumpWidget(const SizedBox());
        return rect;
      }

      final top = await box(Alignment.topLeft, fontSize: 40);
      final bottom = await box(Alignment.bottomRight, fontSize: 40);
      expect(top.left, lessThan(40));
      expect(top.top, lessThan(40));
      expect(top.left, greaterThan(0));
      expect(bottom.right, greaterThan(360));
      expect(bottom.bottom, greaterThan(260));
      expect(bottom.bottom, lessThan(300));
      expect(top.width, closeTo(80, 6));
      final big = await box(Alignment.center, fontSize: 100);
      expect(big.width, closeTo(200, 10));
    });

    testWidgets('colors run through the word from left to right',
        (tester) async {
      const red = Color(0xFFFF0000), blue = Color(0xFF0000FF);
      final particles = await _assembled(
        tester,
        const ParticleEffect.text(text: 'HELLO', seed: 16, colors: [red, blue]),
      );
      final box = _boundsOf(particles.map((p) => p.target!));
      for (final p in particles) {
        final across = (p.target!.dx - box.left) / box.width;
        expect(p.currentColor.r, closeTo(1 - across, 0.03));
        expect(p.currentColor.b, closeTo(across, 0.03));
      }

      // New colors are taken on where the particles are.
      final list = _engine(tester).particles;
      final places = [for (final p in list) p.position];
      await tester.pumpWidget(_host(const ParticleEffect.text(
        text: 'HELLO',
        seed: 16,
        colors: [Color(0xFF00FF00)],
      )));
      await _run(tester, 1.5);
      expect(_engine(tester).particles, same(list));
      for (var i = 0; i < list.length; i++) {
        expect(list[i].currentColor.g, closeTo(1, 0.01));
        expect(list[i].currentColor.r, closeTo(0, 0.01));
        expect((list[i].position - places[i]).distance, lessThan(1.5));
      }
    });

    testWidgets('paused from the start, the word is simply there',
        (tester) async {
      await tester.pumpWidget(_host(const ParticleEffect.text(
        text: 'HI',
        fontSize: 80,
        seed: 17,
        paused: true,
      )));
      await _sampled(tester);
      expect(tester.binding.hasScheduledFrame, isFalse);
      final particles = _engine(tester).particles;
      final glyph = await _glyphPixels(tester, 'HI', fontSize: 80);
      expect(particles, isNotEmpty);
      for (final p in particles) {
        expect(_distanceTo(glyph, p.position), lessThan(2.5));
        expect(p.currentOpacity, 1);
      }

      // A new word while paused is shown at once, too.
      await tester.pumpWidget(_host(const ParticleEffect.text(
        text: 'HELLO',
        fontSize: 80,
        seed: 17,
        paused: true,
      )));
      await _sampled(tester);
      final hello = await _glyphPixels(tester, 'HELLO', fontSize: 80);
      final now = _engine(tester).particles;
      expect(now.length, greaterThan(particles.length ~/ 2));
      for (final p in now) {
        expect(_distanceTo(hello, p.position), lessThan(2.5));
        expect(p.currentOpacity, 1);
      }
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets(
        'paused, it still takes a new size, new colors and a new '
        'scale', (tester) async {
      tester.view.physicalSize = const Size(1300, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Widget word({
        Size size = const Size(300, 160),
        List<Color>? colors,
        double scale = 1,
        bool paused = true,
      }) =>
          _host(
            ParticleEffect.text(
              text: 'HI',
              seed: 23,
              paused: paused,
              colors: colors,
              scale: scale,
            ),
            size: size,
          );
      // What the dots look like when it is not paused, at each size.
      Future<(double, double)> running(Size size) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(word(size: size, paused: false));
        await _sampled(tester);
        await _run(tester, 4);
        final particles = _engine(tester).particles;
        return (
          particles.first.currentScale,
          _boundsOf(particles.map((p) => p.position)).width,
        );
      }

      final (smallDot, smallWidth) = await running(const Size(300, 160));
      final (bigDot, bigWidth) = await running(const Size(1200, 640));
      expect(bigDot, greaterThan(smallDot * 1.5));

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(word());
      await _sampled(tester);
      var particles = _engine(tester).particles;
      expect(particles.first.currentScale, closeTo(smallDot, 0.01));

      // Resized while paused: the word is where and as it would be.
      await tester.pumpWidget(word(size: const Size(1200, 640)));
      await _sampled(tester);
      particles = _engine(tester).particles;
      expect(particles.first.currentScale, closeTo(bigDot, 0.01));
      expect(_boundsOf(particles.map((p) => p.position)).width,
          closeTo(bigWidth, 2));
      expect(_worstOffTarget(particles), 0);
      await tester.pumpWidget(word());
      await _sampled(tester);
      particles = _engine(tester).particles;
      expect(particles.first.currentScale, closeTo(smallDot, 0.01));
      expect(_boundsOf(particles.map((p) => p.position)).width,
          closeTo(smallWidth, 2));

      // New colors and a new scale, still paused.
      await tester
          .pumpWidget(word(colors: const [Color(0xFF00FF00)], scale: 2));
      await tester.pump();
      particles = _engine(tester).particles;
      for (final p in particles) {
        expect(p.currentColor, const Color(0xFF00FF00));
        expect(p.currentScale, closeTo(smallDot * 2, 0.02));
      }
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('a seed makes it reproducible', (tester) async {
      Future<List<Offset>> flight(int seed) async {
        await tester.pumpWidget(_host(
          KeyedSubtree(
            key: UniqueKey(),
            child: ParticleEffect.text(text: 'HI', fontSize: 70, seed: seed),
          ),
        ));
        await _sampled(tester);
        await _run(tester, 0.6);
        return [for (final p in _engine(tester).particles) p.position];
      }

      final a = await flight(3);
      final b = await flight(3);
      final c = await flight(4);
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    testWidgets('survives no particles, a tiny box, a resize and a hot reload',
        (tester) async {
      // No particles.
      await tester.pumpWidget(
          _host(const ParticleEffect.text(text: 'HI', count: 0, seed: 18)));
      await _sampled(tester);
      await _run(tester, 0.5);
      expect(_engine(tester).particles, isEmpty);
      expect(tester.takeException(), isNull);
      // …and some again: they are recruited into the running effect.
      await tester.pumpWidget(
          _host(const ParticleEffect.text(text: 'HI', count: 80, seed: 18)));
      await _sampled(tester);
      await _run(tester, 3);
      expect(_engine(tester).particles, hasLength(80));
      expect(_worstOffTarget(_engine(tester).particles), lessThan(1.5));

      // A tiny box, and no box at all.
      for (final size in const [Size(14, 9), Size(3, 200), Size.zero]) {
        await tester.pumpWidget(_host(
          const ParticleEffect.text(text: 'HELLO', seed: 18),
          size: size,
        ));
        await _sampled(tester);
        await _run(tester, 0.5);
        expect(tester.takeException(), isNull, reason: '$size');
        for (final p in find.byType(Particles).evaluate().isEmpty
            ? const <Particle>[]
            : _engine(tester).particles) {
          expect(p.position.dx.isFinite && p.position.dy.isFinite, isTrue);
        }
      }

      // A resize: the same particles move to where the word now is.
      await tester.pumpWidget(const SizedBox());
      final particles = await _assembled(
          tester, const ParticleEffect.text(text: 'HI', seed: 18));
      final engineState = tester.state(find.byType(Particles));
      final was = _boundsOf(particles.map((p) => p.position));
      tester.view.physicalSize = const Size(1000, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host(
        const ParticleEffect.text(text: 'HI', seed: 18),
        size: const Size(800, 600),
      ));
      await _sampled(tester);
      await _run(tester, 4);
      expect(tester.state(find.byType(Particles)), same(engineState));
      final now = _engine(tester).particles;
      expect(now, same(particles));
      final box = _boundsOf(now.map((p) => p.position));
      expect(box.center.dx, closeTo(400, 3));
      expect(box.center.dy, closeTo(300, 3));
      expect(box.width, greaterThan(was.width * 1.6));
      expect(_worstOffTarget(now), lessThan(1.5));

      // A hot reload starts it over, without errors.
      tester.binding.buildOwner!.reassemble(tester.binding.rootElement!);
      await tester.pump();
      await _sampled(tester);
      expect(tester.state(find.byType(Particles)), isNot(same(engineState)));
      await _run(tester, 4);
      expect(_worstOffTarget(_engine(tester).particles), lessThan(1.5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('scale sizes the dots, live', (tester) async {
      final particles = await _assembled(
        tester,
        const ParticleEffect.text(text: 'HI', fontSize: 80, seed: 20),
      );
      final dot = particles.first.currentScale;
      // A dot is a little under half the way to its neighbour wide.
      final a = particles[0].target!, b = particles[1].target!;
      expect(dot, inInclusiveRange(0.8, (a - b).distance * 0.55));
      expect(particles.every((p) => p.currentScale == dot), isTrue);

      await tester.pumpWidget(_host(const ParticleEffect.text(
          text: 'HI', fontSize: 80, seed: 20, scale: 2)));
      await tester.pump(const Duration(microseconds: 16667));
      // It grows into the new size rather than jumping to it.
      expect(particles.first.currentScale, inExclusiveRange(dot, dot * 1.5));
      await _run(tester, 1.5);
      expect(_engine(tester).particles, same(particles));
      expect(particles.first.currentScale, closeTo(dot * 2, dot * 0.02));
      expect(_worstOffTarget(particles), lessThan(1.5));
    });

    testWidgets('a screen reader is told the word', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
          _host(const ParticleEffect.text(text: 'You won', seed: 21)));
      // Before the particles are there, and after.
      expect(find.bySemanticsLabel('You won'), findsOneWidget);
      await _sampled(tester);
      expect(find.bySemanticsLabel('You won'), findsOneWidget);
      await tester.pumpWidget(
          _host(const ParticleEffect.text(text: 'Again?', seed: 21)));
      expect(find.bySemanticsLabel('Again?'), findsOneWidget);
      expect(find.bySemanticsLabel('You won'), findsNothing);
      // A shape is decoration, like every other effect.
      await tester.pumpWidget(
          _host(const ParticleEffect.shape(icon: Icons.star, seed: 21)));
      await _sampled(tester);
      expect(find.bySemanticsLabel(RegExp('.+')), findsNothing);
      handle.dispose();
    });

    testWidgets('a second finger does not pull the hole away from the first',
        (tester) async {
      final particles = await _assembled(
        tester,
        const ParticleEffect.text(text: 'HELLO', fontSize: 70, seed: 22),
      );
      final origin = tester.getTopLeft(find.byType(ParticleEffect));
      const first = Offset(80, 150), second = Offset(320, 150);
      final one = await tester.startGesture(origin + first, pointer: 1);
      await _run(tester, 0.8);
      final two = await tester.startGesture(origin + second, pointer: 2);
      for (var frame = 0; frame < 60; frame++) {
        await two.moveBy(const Offset(0, 0.5));
        await tester.pump(const Duration(microseconds: 16667));
      }
      // The hole is still under the first finger; nothing has opened under
      // the second.
      for (final p in particles) {
        expect((p.position - first).distance, greaterThan(22));
      }
      final underSecond =
          particles.where((p) => (p.target! - second).distance < 30);
      expect(underSecond, isNotEmpty);
      for (final p in underSecond) {
        expect((p.position - p.target!).distance, lessThan(1.5));
      }
      await two.up();
      await one.up();
      await _run(tester, 2.5);
      expect(_worstOffTarget(particles), lessThan(1.5));
    });

    testWidgets('speed is applied live', (tester) async {
      await tester.pumpWidget(
          _host(const ParticleEffect.text(text: 'HI', seed: 19, speed: 2)));
      await _sampled(tester);
      expect(_engine(tester).timeScale, 2);
      final list = _engine(tester).particles;
      await tester.pumpWidget(
          _host(const ParticleEffect.text(text: 'HI', seed: 19, speed: 0.5)));
      await tester.pump();
      expect(_engine(tester).timeScale, 0.5);
      expect(_engine(tester).particles, same(list));
    });
  });

  group('ParticleEffect.shape', () {
    testWidgets('an icon is drawn in particles', (tester) async {
      final particles = await _assembled(
        tester,
        const ParticleEffect.shape(icon: Icons.favorite, size: 120, seed: 1),
      );
      expect(particles.length, greaterThan(200));
      expect(_worstOffTarget(particles), lessThan(1.5));
      // In the middle of the widget, and no bigger than asked for.
      final box = _boundsOf(particles.map((p) => p.position));
      expect(box.center.dx, closeTo(200, 3));
      expect(box.center.dy, closeTo(150, 3));
      expect(box.longestSide, lessThanOrEqualTo(124));
      expect(box.longestSide, greaterThan(60));
    });

    testWidgets('an image is drawn in its own colors, where it is opaque',
        (tester) async {
      late Uint8List png;
      await tester.runAsync(() async => png = await _discPng());
      final particles = await _assembled(
        tester,
        ParticleEffect.shape(image: MemoryImage(png), size: 120, seed: 2),
      );
      expect(particles.length, greaterThan(200));
      // The picture is a red disc of radius 18 in a 40 px square, shown
      // three times as large in the middle of the widget.
      for (final p in particles) {
        expect((p.position - const Offset(200, 150)).distance, lessThan(57));
        expect(p.currentColor.r, greaterThan(0.95));
        expect(p.currentColor.g, lessThan(0.05));
        expect(p.currentColor.b, lessThan(0.05));
      }
      // It is filled, edge to edge.
      final box = _boundsOf(particles.map((p) => p.position));
      expect(box.width, closeTo(108, 8));
      expect(box.height, closeTo(108, 8));
      final middle = particles
          .where((p) => (p.position - const Offset(200, 150)).distance < 15);
      expect(middle, isNotEmpty);

      // `colors` tints it instead.
      final list = _engine(tester).particles;
      await tester.pumpWidget(_host(ParticleEffect.shape(
        image: MemoryImage(png),
        size: 120,
        seed: 2,
        colors: const [Color(0xFF0000FF)],
      )));
      await _run(tester, 1.5);
      expect(_engine(tester).particles, same(list));
      for (final p in list) {
        expect(p.currentColor.b, closeTo(1, 0.01));
        expect(p.currentColor.r, closeTo(0, 0.01));
      }
    });

    testWidgets('a new image or icon morphs the same particles',
        (tester) async {
      late Uint8List red, green;
      await tester.runAsync(() async {
        red = await _discPng();
        green = await _discPng(color: const Color(0xFF00FF00));
      });
      final list = await _assembled(
        tester,
        ParticleEffect.shape(image: MemoryImage(red), size: 90, seed: 3),
      );
      final engineState = tester.state(find.byType(Particles));
      final before = List.of(list);

      await tester.pumpWidget(_host(
        ParticleEffect.shape(image: MemoryImage(green), size: 150, seed: 3),
      ));
      await _sampled(tester);
      await _run(tester, 4);
      expect(tester.state(find.byType(Particles)), same(engineState));
      expect(_engine(tester).particles, same(list));
      expect(list.toSet().containsAll(before), isTrue);
      for (final p in list) {
        expect(p.currentColor.g, greaterThan(0.95));
        expect(p.currentColor.r, lessThan(0.05));
      }
      expect(_boundsOf(list.map((p) => p.position)).width, closeTo(135, 10));

      // From an image to an icon.
      await tester.pumpWidget(_host(
        const ParticleEffect.shape(icon: Icons.star, size: 100, seed: 3),
      ));
      await _sampled(tester);
      await _run(tester, 4);
      expect(tester.state(find.byType(Particles)), same(engineState));
      expect(_worstOffTarget(list), lessThan(1.5));
      for (final p in list) {
        expect(p.currentColor, const Color(0xFFFFFFFF));
      }
    });

    testWidgets('by default the shape fits the widget, whatever its size',
        (tester) async {
      tester.view.physicalSize = const Size(1300, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final size in const [Size(200, 300), Size(1200, 800)]) {
        final particles = await _assembled(
          tester,
          const ParticleEffect.shape(icon: Icons.favorite, seed: 4),
          size: size,
        );
        final box = _boundsOf(particles.map((p) => p.position));
        expect(box.longestSide, closeTo(size.shortestSide * 0.72, 6));
        expect(box.center.dx, closeTo(size.width / 2, 3));
        expect(box.center.dy, closeTo(size.height / 2, 3));
        expect(particles.length, inInclusiveRange(300, 4600));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('line art is drawn as a line of dots, at every size',
        (tester) async {
      late Uint8List png;
      await tester.runAsync(() async => png = await _outlinePng());
      final image = MemoryImage(png);
      final counts = <double, int>{};
      for (final side in [100.0, 160.0, 180.0, 200.0, 260.0, 380.0]) {
        final particles = await _assembled(
          tester,
          ParticleEffect.shape(image: image, seed: 7),
          size: Size(side, side),
        );
        counts[side] = particles.length;
        // The triangle fits the box as any other shape does (72 % of it),
        // and every dot is on one of its three sides.
        final k = side * 0.72 / 474;
        final middle = Offset(side / 2, side / 2);
        Offset at(double x, double y) =>
            middle + (Offset(x, y) - const Offset(256, 250)) * k;
        final corners = [at(256, 20), at(492, 480), at(20, 480)];
        for (final p in particles) {
          final off = [
            for (var i = 0; i < 3; i++)
              _distanceToSegment(p.position, corners[i], corners[(i + 1) % 3]),
          ].reduce(min);
          expect(off, lessThan(3 + k * 4), reason: 'at $side px');
        }
        // All three sides are there, corner to corner.
        final box = _boundsOf(particles.map((p) => p.position));
        expect(box.width, closeTo(472 * k, 8), reason: 'at $side px');
        expect(box.height, closeTo(460 * k, 8), reason: 'at $side px');
        await tester.pumpWidget(const SizedBox());
      }
      // Never a single dot, never thousands, and no leaps from one size
      // to the next.
      for (final count in counts.values) {
        expect(count, inInclusiveRange(30, 900), reason: '$counts');
      }
      final sides = counts.keys.toList();
      for (var i = 1; i < sides.length; i++) {
        expect(counts[sides[i]]! / counts[sides[i - 1]]!,
            inInclusiveRange(0.6, 2.5),
            reason: '$counts');
      }

      // An exact count is given that many places along the line.
      for (final count in [12, 200]) {
        final particles = await _assembled(
          tester,
          ParticleEffect.shape(image: image, seed: 7, count: count),
        );
        expect(particles, hasLength(count));
        expect({for (final p in particles) p.target}, hasLength(count));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets(
        'an image that never arrives does not hold up what is asked '
        'for next', (tester) async {
      await tester.pumpWidget(
          _host(ParticleEffect.shape(image: _StalledImage(), seed: 8)));
      await _sampled(tester);
      expect(find.byType(Particles), findsNothing);
      await tester.pumpWidget(
          _host(const ParticleEffect.shape(icon: Icons.star, seed: 8)));
      await _sampled(tester);
      await _run(tester, 4);
      expect(_engine(tester).particles.length, greaterThan(100));
      expect(_worstOffTarget(_engine(tester).particles), lessThan(1.5));

      // And taken off the screen while it waits.
      await tester.pumpWidget(
          _host(ParticleEffect.shape(image: _StalledImage(), seed: 8)));
      await _sampled(tester);
      await tester.pumpWidget(const SizedBox());
      await _sampled(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an image that cannot be loaded is reported, not thrown',
        (tester) async {
      await tester.pumpWidget(_host(ParticleEffect.shape(
        image: MemoryImage(Uint8List.fromList(const [1, 2, 3])),
        seed: 5,
      )));
      await _sampled(tester);
      await _run(tester, 0.3);
      expect(tester.takeException(), isNotNull);
      // The effect is still there, with nothing to show.
      expect(find.byType(ParticleEffect), findsOneWidget);
      await _run(tester, 0.3);
      expect(tester.takeException(), isNull);
    });

    test('it needs an icon or an image, and not both', () {
      expect(() => ParticleEffect.shape(), throwsAssertionError);
      expect(
        () => ParticleEffect.shape(
          icon: Icons.star,
          image: MemoryImage(Uint8List(0)),
        ),
        throwsAssertionError,
      );
    });

    testWidgets('survives no particles, a tiny box and a hot reload',
        (tester) async {
      await tester.pumpWidget(_host(
          const ParticleEffect.shape(icon: Icons.star, count: 0, seed: 6)));
      await _sampled(tester);
      await _run(tester, 0.5);
      expect(_engine(tester).particles, isEmpty);
      for (final size in const [Size(9, 14), Size.zero]) {
        await tester.pumpWidget(_host(
          const ParticleEffect.shape(icon: Icons.star, seed: 6),
          size: size,
        ));
        await _sampled(tester);
        await _run(tester, 0.5);
        expect(tester.takeException(), isNull, reason: '$size');
      }
      await tester.pumpWidget(
          _host(const ParticleEffect.shape(icon: Icons.star, seed: 6)));
      await _sampled(tester);
      await _run(tester, 1);
      tester.binding.buildOwner!.reassemble(tester.binding.rootElement!);
      await tester.pump();
      await _sampled(tester);
      await _run(tester, 4);
      expect(_worstOffTarget(_engine(tester).particles), lessThan(1.5));
      expect(tester.takeException(), isNull);
    });
  });
}
