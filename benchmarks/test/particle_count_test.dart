// Counts what every scenario actually draws, to check that `count` in a
// scenario id is the number of particles alive and on screen.
//
//   flutter test test/particle_count_test.dart
//   ONLY=flutter_confetti/ flutter test test/particle_count_test.dart
//
// Each scenario is pumped on a 1280 x 800 surface (the benchmark window) at
// 120 frames a second, and at a few moments its render tree is painted into
// a canvas that counts instead of drawing. One `COUNT {json}` line is
// printed per sample:
//
//   drawn     shapes painted: circles, paths, rects, points and atlas sprites
//   onScreen  those whose centre is inside the window
//   moved     whether the shapes are somewhere else than in the last sample
//   lines     line segments (network scenes)
//
// particles_flutter draws images, text and (in big scenes) rectangles and
// confetti with `drawVertices`, which cannot be read back: those show up
// under `calls` only, and its lines are counted by its painter.
//   calls     canvas draw calls, by method
//
// `confetti` (the package) steps its simulation by the wall clock, not by
// the frame clock a widget test controls, so its scenarios are pumped in
// real time here. The count it holds in the real app is checked there, with
// `--dart-define=CONFETTI_PROBE=true`.
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particle_benchmarks/scenarios.dart';
import 'package:particles_flutter/particles_flutter.dart' as pf;
import 'package:particles_flutter/src/painters/particle_painter.dart' as pf;

const _window = Size(1280, 800);
const _frame = Duration(microseconds: 8333);

/// A canvas that tallies draw calls and where they land.
class CountingCanvas implements Canvas {
  CountingCanvas(this.viewport);

  final Rect viewport;

  int drawn = 0;
  int onScreen = 0;
  int transparent = 0;
  int lines = 0;
  final Map<String, int> calls = {};

  Offset _origin = Offset.zero;
  final List<Offset> _saved = [];

  void _call(String name) => calls[name] = (calls[name] ?? 0) + 1;

  /// Changes whenever a shape is drawn somewhere else.
  double positions = 0;

  void _shape(double x, double y) {
    final at = _origin + Offset(x, y);
    drawn++;
    positions += at.dx * 3 + at.dy;
    if (viewport.contains(at)) onScreen++;
  }

  @override
  void save() => _saved.add(_origin);

  @override
  void saveLayer(Rect? bounds, Paint paint) => _saved.add(_origin);

  @override
  void restore() {
    if (_saved.isNotEmpty) _origin = _saved.removeLast();
  }

  @override
  void restoreToCount(int count) {
    while (_saved.length + 1 > count && _saved.isNotEmpty) {
      _origin = _saved.removeLast();
    }
  }

  @override
  int getSaveCount() => _saved.length + 1;

  // Shapes drawn after a rotate or scale are drawn around the local origin
  // by every package here, so only translation is tracked.
  @override
  void translate(double dx, double dy) => _origin += Offset(dx, dy);

  @override
  void drawCircle(Offset c, double radius, Paint paint) {
    _call('drawCircle');
    _shape(c.dx, c.dy);
  }

  @override
  void drawPath(Path path, Paint paint) {
    _call('drawPath');
    final center = path.getBounds().center;
    _shape(center.dx, center.dy);
  }

  @override
  void drawRect(Rect rect, Paint paint) {
    // The stage background is not a particle.
    if (rect.width >= viewport.width && rect.height >= viewport.height) return;
    _call('drawRect');
    _shape(rect.center.dx, rect.center.dy);
  }

  @override
  void drawRRect(RRect rrect, Paint paint) {
    _call('drawRRect');
    _shape(rrect.center.dx, rrect.center.dy);
  }

  @override
  void drawOval(Rect rect, Paint paint) {
    _call('drawOval');
    _shape(rect.center.dx, rect.center.dy);
  }

  @override
  void drawArc(Rect rect, double start, double sweep, bool useCenter, Paint p) {
    _call('drawArc');
    _shape(rect.center.dx, rect.center.dy);
  }

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) {
    _call('drawLine');
    lines++;
  }

  @override
  void drawRawPoints(ui.PointMode mode, Float32List points, Paint paint) {
    _call('drawRawPoints');
    if (mode == ui.PointMode.points) {
      for (var i = 0; i + 1 < points.length; i += 2) {
        _shape(points[i], points[i + 1]);
      }
    } else if (mode == ui.PointMode.lines) {
      lines += points.length ~/ 4;
    } else {
      lines += points.length ~/ 2 - 1;
    }
  }

  @override
  void drawPoints(ui.PointMode mode, List<Offset> points, Paint paint) {
    _call('drawPoints');
    if (mode == ui.PointMode.points) {
      for (final p in points) {
        _shape(p.dx, p.dy);
      }
    } else if (mode == ui.PointMode.lines) {
      lines += points.length ~/ 2;
    } else {
      lines += points.length - 1;
    }
  }

  void _sprite(
      double scos, double ssin, double tx, double ty, Rect src, int? color) {
    // Centre of the source rect after the RSTransform.
    final hw = src.width / 2, hh = src.height / 2;
    _shape(tx + scos * hw - ssin * hh, ty + ssin * hw + scos * hh);
    if (color != null && (color >> 24) & 0xFF == 0) transparent++;
  }

  @override
  void drawRawAtlas(
    ui.Image atlas,
    Float32List rstTransforms,
    Float32List rects,
    Int32List? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) {
    _call('drawRawAtlas');
    for (var i = 0; i + 3 < rstTransforms.length; i += 4) {
      _sprite(
        rstTransforms[i],
        rstTransforms[i + 1],
        rstTransforms[i + 2],
        rstTransforms[i + 3],
        Rect.fromLTRB(rects[i], rects[i + 1], rects[i + 2], rects[i + 3]),
        colors?[i ~/ 4],
      );
    }
  }

  @override
  void drawAtlas(
    ui.Image atlas,
    List<RSTransform> transforms,
    List<Rect> rects,
    List<Color>? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) {
    _call('drawAtlas');
    for (var i = 0; i < transforms.length; i++) {
      final t = transforms[i];
      _sprite(t.scos, t.ssin, t.tx, t.ty, rects[i], colors?[i].toARGB32());
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final name = invocation.memberName.toString();
    if (name.contains('draw')) {
      _call(name.replaceAll('Symbol("', '').replaceAll('")', ''));
    }
    return null;
  }
}

class _Sample {
  _Sample(this.seconds, this.canvas, this.extra);

  final double seconds;
  final CountingCanvas canvas;
  final Map<String, Object?> extra;
}

/// What particles_flutter itself says is alive, read from its public state.
Map<String, Object?> _referenceState(WidgetTester tester) {
  final found = find.byType(pf.Particles);
  if (found.evaluate().isEmpty) return const {};
  final widget = tester.widget<pf.Particles>(found.first);
  var alive = 0, visible = 0;
  final viewport = Offset.zero & _window;
  for (final emitter in widget.burstEmitters) {
    for (final p in emitter.particles) {
      if (p.isExpired) continue;
      alive++;
      if (viewport.contains(p.position)) visible++;
    }
  }
  return {
    'list': widget.particles.length,
    if (widget.burstEmitters.isNotEmpty) 'burstAlive': alive,
    if (widget.burstEmitters.isNotEmpty) 'burstOnScreen': visible,
  };
}

void main() {
  final only = Platform.environment['ONLY'] ?? '';
  final selected = [
    for (final scenario in scenarios)
      if (only.isEmpty || only.split(',').any(scenario.id.startsWith)) scenario,
  ];

  for (final scenario in selected) {
    testWidgets(scenario.id, (tester) async {
      tester.view
        ..devicePixelRatio = 2
        ..physicalSize = _window * 2;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: ColoredBox(
          color: const Color(0xFF0B1026),
          child: SizedBox.expand(child: scenario.build()),
        ),
      ));
      // Let anything that needs real time (decoding a bundled sprite) finish.
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();

      // Emitter scenes need their particle lifetime to fill up, and are
      // sampled through one emission cycle; falling scenes need a full fall
      // before the share of flakes in the off-screen margins settles.
      final emitter = scenario.scene == 'confetti' ||
          scenario.package == 'newton_particles';
      final sampleAt = emitter
          ? const [
              1.0,
              2.0,
              3.0,
              4.0,
              5.0,
              5.25,
              5.5,
              5.75,
              6.0,
              6.25,
              6.5,
              6.75,
              7.0,
              8.0
            ]
          : scenario.scene == 'snow'
              ? const [0.5, 2.0, 5.0, 10.0, 20.0, 30.0]
              : const [0.5, 2.0, 5.0];

      final realTime = scenario.package == 'confetti';
      final wallClock = Stopwatch()..start();
      final samples = <_Sample>[];
      var elapsed = Duration.zero;
      for (final at in sampleAt) {
        while (elapsed.inMicroseconds < at * 1e6) {
          if (realTime) {
            final early = (elapsed + _frame).inMicroseconds -
                wallClock.elapsedMicroseconds;
            if (early > 0) {
              await tester.runAsync(
                  () => Future<void>.delayed(Duration(microseconds: early)));
            }
          }
          await tester.pump(_frame);
          elapsed += _frame;
        }
        final canvas = CountingCanvas(Offset.zero & _window);
        final root = tester.renderObject(find.byType(MaterialApp));
        root.paint(TestRecordingPaintingContext(canvas), Offset.zero);
        if (scenario.package == 'particles_flutter') {
          // Its lines go out as one batch of quads, which a canvas cannot
          // count; the painter says how many there were.
          canvas.lines += pf.ParticlePainter.debugBatchedLineCount;
        }
        samples.add(_Sample(at, canvas, _referenceState(tester)));
      }

      double? previous;
      for (final s in samples) {
        final moved = previous != null && s.canvas.positions != previous;
        previous = s.canvas.positions;
        // ignore: avoid_print
        print('COUNT ${jsonEncode({
              'id': scenario.id,
              't': s.seconds,
              'drawn': s.canvas.drawn,
              'onScreen': s.canvas.onScreen,
              if (s.canvas.transparent > 0) 'transparent': s.canvas.transparent,
              if (s.canvas.lines > 0) 'lines': s.canvas.lines,
              'moved': moved,
              'calls': s.canvas.calls,
              ...s.extra,
            })}');
      }

      // Unmount so tickers and timers are released before the test ends.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
