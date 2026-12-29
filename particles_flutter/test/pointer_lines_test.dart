// ParticleInteraction.connectPointer: lines from the pointer to the particles
// around it, drawn like the lines between particles and only while the
// pointer is on the canvas.
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';
import 'package:particles_flutter/src/painters/particle_painter.dart';

/// The canvas fills the 800 x 600 test surface, so local and global
/// positions are the same.
Widget _host(Widget child) =>
    Directionality(textDirection: TextDirection.ltr, child: child);

CircularParticle _dot(Offset at, {Color color = Colors.white}) =>
    CircularParticle(
      radius: 2,
      color: color,
      velocity: Offset.zero,
      startPosition: at,
    );

class _Line {
  _Line(this.from, this.to, this.color, this.width);

  final Offset from, to;
  final Color color;
  final double width;

  double get length => (to - from).distance;

  @override
  String toString() => 'line $from -> $to, alpha ${color.a}';
}

/// Records line segments as they are drawn, with the color and width the
/// (shared) paint has at that moment.
class _LineCanvas implements Canvas {
  final List<_Line> lines = [];
  int single = 0, batches = 0;
  final List<Offset> circles = [];

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) {
    single++;
    lines.add(_Line(p1, p2, paint.color, paint.strokeWidth));
  }

  @override
  void drawRawPoints(PointMode pointMode, Float32List points, Paint paint) {
    batches++;
    for (var i = 0; i + 3 < points.length; i += 4) {
      lines.add(_Line(
        Offset(points[i], points[i + 1]),
        Offset(points[i + 2], points[i + 3]),
        paint.color,
        paint.strokeWidth,
      ));
    }
  }

  @override
  void drawCircle(Offset c, double radius, Paint paint) => circles.add(c);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

CustomPaint _canvas(WidgetTester tester) =>
    tester.widget<CustomPaint>(find.descendant(
      of: find.byType(Particles),
      matching: find.byType(CustomPaint),
    ));

/// What the engine paints right now.
_LineCanvas _painted(WidgetTester tester) {
  final paint = _canvas(tester);
  final canvas = _LineCanvas();
  paint.painter!.paint(canvas, paint.size);
  return canvas;
}

List<_Line> _lines(WidgetTester tester) => _painted(tester).lines;

/// The lines that end at [pointer].
List<_Line> _to(List<_Line> lines, Offset pointer) =>
    lines.where((line) => (line.to - pointer).distance < 1e-3).toList();

Future<TestGesture> _mouse(WidgetTester tester, Offset at) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: at);
  return mouse;
}

const _frame = Duration(microseconds: 16667);

/// Dots on a ring of radius 20, 40, ... around [center].
List<CircularParticle> _rings(Offset center, int count,
        {Color color = Colors.white}) =>
    [
      for (var i = 0; i < count; i++)
        _dot(
          center + Offset(cos(i * 2.4), sin(i * 2.4)) * (20.0 * (i + 1)),
          color: color,
        ),
    ];

const _center = Offset(400, 300);

void main() {
  group('lines to the pointer', () {
    testWidgets('appear when the cursor comes, reach maxDistance and fade',
        (tester) async {
      // 20, 40, ... 200 px from the centre.
      final particles = _rings(_center, 10);
      const style = ConnectionStyle(
        maxDistance: 110,
        color: Color(0x80FFFFFF),
        strokeWidth: 2.5,
      );
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        connectionStyle: style,
        interaction: const ParticleInteraction.none(
          enableHover: true,
          connectPointer: true,
        ),
      )));
      await tester.pump(_frame);
      expect(_lines(tester), isEmpty, reason: 'no pointer yet');

      final mouse = await _mouse(tester, const Offset(790, 590));
      await tester.pump(_frame);
      expect(_lines(tester), isEmpty, reason: 'nothing near that corner');

      await mouse.moveTo(_center);
      await tester.pump(_frame);
      final lines = _lines(tester);
      // 20, 40, 60, 80 and 100 px away: five within 110.
      expect(lines, hasLength(5));
      for (final line in lines) {
        expect(line.to, _center, reason: 'every line ends at the pointer');
        expect(particles.map((p) => p.position), contains(line.from));
        expect(line.length, lessThan(110));
        expect(line.width, 2.5);
        // Like the lines between particles: the style's color, fading out
        // toward maxDistance.
        expect(line.color.r, 1);
        expect(line.color.a,
            closeTo(style.color!.a * (1 - line.length / 110), 1e-6));
      }
      final byLength = [...lines]..sort((a, b) => a.length.compareTo(b.length));
      expect(byLength.first.color.a, greaterThan(byLength.last.color.a * 4));

      await mouse.removePointer();
      await tester.pump(_frame);
      expect(_lines(tester), isEmpty, reason: 'the pointer is gone');
    });

    testWidgets('follow the cursor and let go of what falls behind',
        (tester) async {
      final left = _dot(const Offset(200, 300));
      final right = _dot(const Offset(600, 300));
      await tester.pumpWidget(_host(Particles(
        particles: [left, right],
        connectionStyle: const ConnectionStyle(maxDistance: 120),
        interaction: const ParticleInteraction.none(
          enableHover: true,
          connectPointer: true,
        ),
      )));
      final mouse = await _mouse(tester, const Offset(250, 330));
      await mouse.moveTo(const Offset(250, 330));
      await tester.pump(_frame);
      var lines = _lines(tester);
      expect(lines, hasLength(1));
      expect(lines.single.from, left.position);
      expect(lines.single.to, const Offset(250, 330));

      await mouse.moveTo(const Offset(400, 300));
      await tester.pump(_frame);
      expect(_lines(tester), isEmpty, reason: '200 px from both');

      await mouse.moveTo(const Offset(560, 280));
      await tester.pump(_frame);
      lines = _lines(tester);
      expect(lines, hasLength(1));
      expect(lines.single.from, right.position);
      expect(lines.single.to, const Offset(560, 280));
      await mouse.removePointer();
    });

    testWidgets('disappear when the cursor leaves the canvas', (tester) async {
      final particles = _rings(const Offset(200, 150), 4);
      await tester.pumpWidget(_host(Center(
        child: SizedBox(
          width: 400,
          height: 300,
          child: Particles(
            particles: particles,
            interaction: const ParticleInteraction.none(
              enableHover: true,
              connectPointer: true,
            ),
          ),
        ),
      )));
      // The canvas spans (200, 150)..(600, 450) of the screen.
      final mouse = await _mouse(tester, const Offset(10, 10));
      await mouse.moveTo(_center);
      await tester.pump(_frame);
      final lines = _lines(tester);
      expect(lines, hasLength(4));
      // In the canvas's own coordinates.
      expect(lines.every((line) => line.to == const Offset(200, 150)), isTrue);

      await mouse.moveTo(const Offset(100, 300));
      await tester.pump(_frame);
      expect(_lines(tester), isEmpty);

      // And back again.
      await mouse.moveTo(_center);
      await tester.pump(_frame);
      expect(_lines(tester), hasLength(4));
      await mouse.removePointer();
    });

    testWidgets('a finger draws them while it is down, wherever it drags',
        (tester) async {
      final particles = _rings(_center, 4);
      final away = _dot(const Offset(700, 500));
      await tester.pumpWidget(_host(Particles(
        particles: [...particles, away],
        // No enableHover: a touch needs none.
        interaction: const ParticleInteraction.none(connectPointer: true),
      )));
      await tester.pump(_frame);
      expect(_lines(tester), isEmpty);

      final finger = await tester.startGesture(_center);
      await tester.pump(_frame);
      expect(_to(_lines(tester), _center), hasLength(4));

      await finger.moveTo(const Offset(690, 480));
      await tester.pump(_frame);
      final lines = _lines(tester);
      expect(lines, hasLength(1));
      expect(lines.single.from, away.position);
      expect(lines.single.to, const Offset(690, 480));

      await finger.up();
      await tester.pump(_frame);
      expect(_lines(tester), isEmpty, reason: 'the finger was lifted');
      // Nothing was pushed: this interaction only draws.
      expect(away.position, const Offset(700, 500));
    });

    testWidgets('need enableHover for a cursor, and connectPointer at all',
        (tester) async {
      final particles = _rings(_center, 4);
      Future<int> linesWith(ParticleInteraction interaction) async {
        await tester.pumpWidget(_host(Particles(
          key: UniqueKey(),
          particles: particles,
          interaction: interaction,
        )));
        final mouse = await _mouse(tester, const Offset(10, 10));
        await mouse.moveTo(_center);
        await tester.pump(_frame);
        final count = _lines(tester).length;
        await mouse.removePointer();
        await tester.pump(_frame);
        return count;
      }

      expect(
        await linesWith(const ParticleInteraction.none(connectPointer: true)),
        0,
        reason: 'a hovering cursor is ignored without enableHover',
      );
      expect(
        await linesWith(const ParticleInteraction.none(enableHover: true)),
        0,
      );
      expect(
        await linesWith(const ParticleInteraction.none(
          enableHover: true,
          connectPointer: true,
        )),
        4,
      );
      // With any mode.
      for (final mode in PointerMode.values) {
        expect(
          await linesWith(ParticleInteraction(
            mode: mode,
            // Too small to move anything in one frame.
            awayRadius: 1,
            enableHover: true,
            connectPointer: true,
          )),
          4,
          reason: '$mode',
        );
      }
    });

    testWidgets('follow every rule of the connection style', (tester) async {
      final particles = _rings(_center, 6);
      Future<List<_Line>> drawn(ConnectionStyle style) async {
        await tester.pumpWidget(_host(Particles(
          key: UniqueKey(),
          particles: particles,
          connectionStyle: style,
          interaction: const ParticleInteraction.none(
            enableHover: true,
            connectPointer: true,
          ),
        )));
        final mouse = await _mouse(tester, const Offset(10, 10));
        await mouse.moveTo(_center);
        await tester.pump(_frame);
        final lines = _lines(tester);
        await mouse.removePointer();
        await tester.pump(_frame);
        return lines;
      }

      // The defaults: 110 px, 1.2 wide, fading.
      var lines = await drawn(const ConnectionStyle());
      expect(lines, hasLength(5));
      for (final line in lines) {
        expect(line.width, closeTo(1.2, 1e-6));
      }
      expect(lines.map((line) => line.color.a).toSet(), hasLength(5));

      // maxDistance is the reach of the pointer.
      expect(await drawn(const ConnectionStyle(maxDistance: 45)), hasLength(2));
      expect(
          await drawn(const ConnectionStyle(maxDistance: 500)), hasLength(6));

      // Without the fade every line is drawn at full strength.
      lines = await drawn(const ConnectionStyle(
        color: Color(0xFF00FF00),
        distanceFade: false,
        strokeWidth: 4,
      ));
      expect(lines, hasLength(5));
      for (final line in lines) {
        expect(line.color, const Color(0xFF00FF00));
        expect(line.width, 4);
      }

      // Distances that connect nothing between particles connect nothing
      // to the pointer either.
      for (final distance in [0.0, -10.0, double.nan, double.infinity]) {
        expect(await drawn(ConnectionStyle(maxDistance: distance)), isEmpty);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('borrow the color of the particle they reach', (tester) async {
      final red =
          _dot(_center + const Offset(40, 0), color: const Color(0xFFFF0000));
      final blue =
          _dot(_center + const Offset(0, 60), color: const Color(0x800000FF));
      await tester.pumpWidget(_host(Particles(
        particles: [red, blue],
        connectionStyle: const ConnectionStyle(maxDistance: 100),
        interaction: const ParticleInteraction.none(
          enableHover: true,
          connectPointer: true,
        ),
      )));
      final mouse = await _mouse(tester, const Offset(10, 10));
      await mouse.moveTo(_center);
      await tester.pump(_frame);
      final lines = _lines(tester);
      expect(lines, hasLength(2));
      final toRed = lines.singleWhere((line) => line.from == red.position);
      final toBlue = lines.singleWhere((line) => line.from == blue.position);
      // The particle's own color (not the white of some stand-in), faded
      // with distance: 40 and 60 px of 100.
      expect(toRed.color.r, 1);
      expect(toRed.color.b, 0);
      expect(toRed.color.a, closeTo(0.6, 1e-6));
      expect(toBlue.color.b, 1);
      expect(toBlue.color.r, 0);
      expect(toBlue.color.a, closeTo(0x80 / 255 * 0.4, 1e-6));
      await mouse.removePointer();
    });

    testWidgets('are drawn with the network, not instead of it',
        (tester) async {
      // A row of dots 30 px apart: each connects to its neighbour.
      final particles = [
        for (var i = 0; i < 8; i++) _dot(Offset(100.0 + i * 30, 300)),
      ];
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        connectDots: true,
        connectionStyle: const ConnectionStyle(maxDistance: 40),
        interaction: const ParticleInteraction.none(
          enableHover: true,
          connectPointer: true,
        ),
      )));
      await tester.pump(_frame);
      expect(_lines(tester), hasLength(7));

      // 25 px above the third dot: in reach of it and, at 39 px, of the
      // dot on either side.
      const pointer = Offset(160, 275);
      final mouse = await _mouse(tester, const Offset(10, 10));
      await mouse.moveTo(pointer);
      await tester.pump(_frame);
      final lines = _lines(tester);
      expect(_to(lines, pointer), hasLength(3));
      expect(lines, hasLength(7 + 3));

      await mouse.removePointer();
      await tester.pump(_frame);
      expect(_lines(tester), hasLength(7));
    });

    testWidgets('join the batch when there are many lines', (tester) async {
      final rng = Random(11);
      final particles = [
        for (var i = 0; i < 300; i++)
          _dot(Offset(rng.nextDouble() * 800, rng.nextDouble() * 600)),
      ];
      // Drawn as textured quads the lines cannot be read back, so the
      // scene is checked twice: with batching off, where every segment
      // shows, and with it on, where the painter says how many it drew.
      Widget scene({required bool batched}) => _host(Particles(
            key: ValueKey(batched),
            particles: particles,
            batched: batched,
            connectDots: true,
            connectionStyle: const ConnectionStyle(
              maxDistance: 70,
              color: Color(0x66FFFFFF),
            ),
            interaction: const ParticleInteraction.none(
              enableHover: true,
              connectPointer: true,
            ),
          ));
      await tester.pumpWidget(scene(batched: true));
      await tester.pump(_frame);
      _painted(tester);
      final batchedNetwork = ParticlePainter.debugBatchedLineCount;
      expect(batchedNetwork, greaterThan(200));
      final hover = await _mouse(tester, const Offset(10, 10));
      await hover.moveTo(_center);
      await tester.pump(_frame);
      final quads = _painted(tester);
      expect(quads.single, 0, reason: 'one draw call for all of them');
      expect(quads.batches, 0);
      final near =
          particles.where((p) => (p.position - _center).distance < 70).length;
      expect(near, greaterThan(3));
      expect(ParticlePainter.debugBatchedLineCount, batchedNetwork + near);
      await hover.removePointer();

      await tester.pumpWidget(_host(Particles(
        key: const ValueKey(false),
        particles: particles,
        batched: false,
        connectDots: true,
        connectionStyle: const ConnectionStyle(
          maxDistance: 70,
          color: Color(0x66FFFFFF),
        ),
        interaction: const ParticleInteraction.none(
          enableHover: true,
          connectPointer: true,
        ),
      )));
      await tester.pump(_frame);
      final network = _painted(tester);
      expect(network.lines.length, greaterThan(200));
      expect(network.single, 0, reason: 'batched');

      final mouse = await _mouse(tester, const Offset(10, 10));
      await mouse.moveTo(_center);
      await tester.pump(_frame);
      final withPointer = _painted(tester);
      // (A batch holds its coordinates as 32-bit floats.)
      Offset single(Offset o) {
        final floats = Float32List.fromList([o.dx, o.dy]);
        return Offset(floats[0], floats[1]);
      }

      final expected = particles
          .where((p) => (p.position - _center).distance < 70)
          .map((p) => single(p.position))
          .toSet();
      expect(expected.length, greaterThan(3));
      expect(withPointer.single, 0, reason: 'still one batch per fade step');
      expect(withPointer.batches, lessThanOrEqualTo(16));
      final toPointer = _to(withPointer.lines, _center);
      expect(toPointer.map((line) => line.from).toSet(), expected);
      expect(withPointer.lines.length, network.lines.length + expected.length);
      await mouse.removePointer();
    });

    testWidgets('move nothing when the interaction is ParticleInteraction.none',
        (tester) async {
      final particles = [
        for (final p in _rings(_center, 8))
          CircularParticle(
            radius: 2,
            color: Colors.white,
            velocity: const Offset(4, 3),
            startPosition: p.position,
          ),
      ];
      final starts = [for (final p in particles) p.position];
      var elapsed = 0.0;
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        onTick: (_, dt) => elapsed += dt,
        interaction: const ParticleInteraction.none(
          enableHover: true,
          connectPointer: true,
        ),
      )));
      final mouse = await _mouse(tester, const Offset(10, 10));
      await mouse.moveTo(_center);
      for (var i = 0; i < 60; i++) {
        await mouse.moveTo(_center + Offset(i % 7, i % 5));
        await tester.pump(_frame);
      }
      await mouse.down(_center);
      await tester.pump(_frame);
      await mouse.up();
      await tester.pump(_frame);
      expect(_lines(tester), isNotEmpty);
      for (var i = 0; i < particles.length; i++) {
        final p = particles[i];
        expect(p.currentVelocity, const Offset(4, 3));
        // Exactly where its own velocity took it in that second.
        final drifted = p.position - starts[i] - const Offset(4, 3) * elapsed;
        expect(drifted.distance, lessThan(1e-9));
      }
      expect(elapsed, closeTo(1, 0.05));
      await mouse.removePointer();
    });

    testWidgets('gather as attract gathers the particles', (tester) async {
      final rng = Random(4);
      final particles = [
        for (var i = 0; i < 80; i++)
          CircularParticle(
            radius: 2,
            color: Colors.white,
            velocity:
                Offset(rng.nextDouble() * 40 - 20, rng.nextDouble() * 40 - 20),
            startPosition: Offset(
                200 + rng.nextDouble() * 400, 150 + rng.nextDouble() * 300),
          ),
      ];
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        boundType: BoundType.bounce,
        // One by one, so that each line can be read off the canvas.
        batched: false,
        connectionStyle: const ConnectionStyle(maxDistance: 60),
        interaction: const ParticleInteraction(
          mode: PointerMode.attract,
          awayRadius: 160,
          connectPointer: true,
        ),
      )));
      final finger = await tester.startGesture(_center);
      await tester.pump(_frame);
      final atFirst = _lines(tester).length;
      for (var i = 0; i < 180; i++) {
        await tester.pump(_frame);
      }
      final lines = _lines(tester);
      expect(lines.length, greaterThan(atFirst + 8));
      expect(lines.every((line) => line.to == _center), isTrue);
      await finger.up();
      await tester.pump(_frame);
      expect(_lines(tester), isEmpty);
    });
  });

  group('behind the scenes', () {
    testWidgets('the lines are pooled with the others and reused',
        (tester) async {
      final particles = _rings(_center, 5);
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        interaction: const ParticleInteraction.none(
          enableHover: true,
          connectPointer: true,
        ),
      )));
      final dynamic painter = _canvas(tester).painter;
      final pool = painter.lines as List;
      expect(pool, isEmpty);
      final mouse = await _mouse(tester, const Offset(10, 10));
      await mouse.moveTo(_center);
      await tester.pump(_frame);
      expect((painter.activeLineCount as int Function())(), 5);
      expect(pool, hasLength(5));
      final first = pool.first as Object;
      // A second of hovering allocates nothing more.
      for (var i = 0; i < 60; i++) {
        await mouse.moveTo(_center + Offset(i % 3, 0));
        await tester.pump(_frame);
      }
      expect(identical(_canvas(tester).painter, painter), isTrue);
      expect(pool, hasLength(5));
      expect(identical(pool.first, first), isTrue);
      // Leaving empties the frame, not the pool.
      await mouse.removePointer();
      await tester.pump(_frame);
      expect((painter.activeLineCount as int Function())(), 0);
      expect(pool, hasLength(5));
    });

    testWidgets('the pointer never turns up among the particles',
        (tester) async {
      final particles = _rings(_center, 5);
      List<Particle>? ticked;
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        batched: false,
        onTick: (list, _) => ticked = list,
        interaction: const ParticleInteraction.none(
          enableHover: true,
          connectPointer: true,
        ),
      )));
      final mouse = await _mouse(tester, const Offset(10, 10));
      await mouse.moveTo(_center);
      await tester.pump(_frame);
      final dynamic painter = _canvas(tester).painter;
      expect(painter.particles, same(particles));
      expect(ticked, same(particles));
      expect(particles, hasLength(5));
      final painted = _painted(tester);
      expect(painted.circles, hasLength(5));
      expect(painted.circles, isNot(contains(_center)));
      await mouse.removePointer();
    });

    testWidgets('a paused scene still draws them, and keeps them up to date',
        (tester) async {
      final particles = _rings(_center, 4);
      final away = _dot(const Offset(100, 100));
      await tester.pumpWidget(_host(Particles(
        particles: [...particles, away],
        paused: true,
        interaction: const ParticleInteraction.none(
          enableHover: true,
          connectPointer: true,
        ),
      )));
      await tester.pump(_frame);
      await tester.pump(_frame);
      expect(tester.binding.hasScheduledFrame, isFalse);

      final mouse = await _mouse(tester, const Offset(790, 590));
      await mouse.moveTo(_center);
      expect(tester.binding.hasScheduledFrame, isTrue,
          reason: 'the lines have to be painted');
      await tester.pump();
      expect(_to(_lines(tester), _center), hasLength(4));

      await mouse.moveTo(const Offset(120, 110));
      await tester.pump();
      var lines = _lines(tester);
      expect(lines, hasLength(1));
      expect(lines.single.from, away.position);
      expect(lines.single.to, const Offset(120, 110));

      await mouse.removePointer();
      await tester.pump();
      lines = _lines(tester);
      expect(lines, isEmpty);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('a paused scene redoes its network when a tap moves particles',
        (tester) async {
      // Two dots joined by a line; a tap between them pushes them apart,
      // out of each other's reach.
      final a = _dot(const Offset(400, 300));
      final b = _dot(const Offset(440, 300));
      await tester.pumpWidget(_host(Particles(
        particles: [a, b],
        paused: true,
        connectDots: true,
        connectionStyle: const ConnectionStyle(maxDistance: 60),
        interaction:
            const ParticleInteraction(awayRadius: 50, onTapAnimation: false),
      )));
      await tester.pump(_frame);
      expect(_lines(tester), hasLength(1));

      await tester.tapAt(const Offset(420, 300));
      await tester.pump();
      expect(a.position.dx, closeTo(370, 1e-9));
      expect(b.position.dx, closeTo(470, 1e-9));
      expect(_lines(tester), isEmpty, reason: '100 px apart now');

      // And a tap that brings them together again connects them again.
      await tester.tapAt(const Offset(340, 300));
      await tester.pump();
      expect(a.position.dx, closeTo(390, 1e-9));
      await tester.tapAt(const Offset(490, 300));
      await tester.pump();
      expect(b.position.dx, closeTo(440, 1e-9));
      final lines = _lines(tester);
      expect(lines, hasLength(1));
      expect(lines.single.length, closeTo(50, 1e-9));
    });

    testWidgets('in an emitter scene only released particles are joined',
        (tester) async {
      final particles = [
        for (var i = 0; i < 6; i++)
          CircularParticle(
              radius: 2, color: Colors.white, velocity: Offset.zero),
      ];
      await tester.pumpWidget(_host(Particles(
        particles: particles,
        // Everything is released at the very spot the pointer is on: the
        // waiting particles sit at (0, 0) until their turn.
        particleEmitter: const Emitter(
          startPosition: Offset(30, 30),
          delay: Duration(seconds: 1),
        ),
        connectionStyle: const ConnectionStyle(maxDistance: 100),
        interaction: const ParticleInteraction.none(
          enableHover: true,
          connectPointer: true,
        ),
      )));
      final mouse = await _mouse(tester, const Offset(790, 590));
      await mouse.moveTo(const Offset(10, 10));
      await tester.pump(_frame);
      // One released; five waiting at the origin, 14 px from the pointer.
      expect(_lines(tester), hasLength(1));
      for (var i = 0; i < 62; i++) {
        await tester.pump(_frame);
      }
      expect(_lines(tester), hasLength(2));
      await mouse.removePointer();
    });
  });
}
