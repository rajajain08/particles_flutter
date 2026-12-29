// Runs every scenario for a few seconds and prints what a frame cost on
// each thread, as reported by the engine (FrameTiming): `build` is the UI
// thread (simulation + recording the picture), `raster` is the GPU thread.
//
//   flutter run -d macos --profile                       # everything
//   flutter run -d macos --profile --dart-define=ONLY=particles_flutter/circles
//   flutter run -d chrome --profile --dart-define=ONLY=...
//
// Results are printed as `BENCH_RESULT {json}` lines; tool/run.sh collects
// them. The window must be visible while it runs.
import 'dart:async';
import 'dart:convert';
import 'dart:io' show Directory, File, Platform, exit;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import 'scenario.dart';
import 'scenarios.dart';

const _only = String.fromEnvironment('ONLY');
const _warmUpMs = int.fromEnvironment('WARMUP_MS', defaultValue: 2000);
const _measureMs = int.fromEnvironment('MEASURE_MS', defaultValue: 5000);

/// `--dart-define=SNAPSHOT=true` also saves a picture of every scenario, as
/// the engine rendered it, and prints where (`BENCH_SNAPSHOT <path>`).
const _snapshot = bool.fromEnvironment('SNAPSHOT');

/// `--dart-define=SNAPSHOT_RATIO=2` saves those pictures at two pixels per
/// logical pixel (or any other whole number), to look at a scene as a
/// high-density display shows it. The default is one.
const _snapshotRatio = int.fromEnvironment('SNAPSHOT_RATIO', defaultValue: 1);

/// `--dart-define=PAINT_COST=true` also times the scene's painter on its
/// own: how long one call of its `paint` takes on the UI thread, recording
/// into a throwaway picture (`BENCH_PAINT <id> <microseconds>`). Frame
/// timings include the simulation and whatever else the machine is doing;
/// this is the drawing code alone, which is what to look at when changing
/// a painter.
const _paintCost = bool.fromEnvironment('PAINT_COST');

/// How many rounds of 40 paints `PAINT_COST` times. Raise it to keep the
/// painter busy for seconds while a CPU profiler watches.
const _paintCostRounds =
    int.fromEnvironment('PAINT_COST_ROUNDS', defaultValue: 9);

/// Scenario ids to run, read from the environment when the app starts:
/// `BENCH_IDS=particles_flutter/circles/1000,confetti/confetti/500`. Unlike
/// `ONLY` the ids are matched exactly and need no rebuild, which is what
/// `tool_run_chunked.py` relies on to launch the same build many times.
final Set<String>? _ids = kIsWeb
    ? null
    : Platform.environment['BENCH_IDS']
        ?.split(',')
        .where((id) => id.isNotEmpty)
        .toSet();

void main() {
  if (!kIsWeb && Platform.environment['BENCH_LIST'] != null) {
    // Just say what there is to run.
    for (final scenario in scenarios) {
      print('BENCH_ID ${scenario.id}');
    }
    exit(0);
  }
  runApp(const BenchApp());
}

class BenchApp extends StatefulWidget {
  const BenchApp({super.key});

  @override
  State<BenchApp> createState() => _BenchAppState();
}

class _BenchAppState extends State<BenchApp> {
  late final List<Scenario> _queue = [
    for (final scenario in scenarios)
      if (_ids?.contains(scenario.id) ??
          (_only.isEmpty ||
              _only.split(',').any((prefix) => scenario.id.startsWith(prefix))))
        scenario,
  ];
  int _index = -1;
  Widget? _stage;
  final List<FrameTiming> _timings = [];
  bool _recording = false;
  final GlobalKey _stageKey = GlobalKey();
  DateTime _lastFrame = DateTime.now();
  Timer? _watchdog;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    // A hidden or sleeping window produces no frames; do not hang forever.
    _watchdog = Timer.periodic(const Duration(seconds: 5), (_) {
      if (DateTime.now().difference(_lastFrame) > const Duration(seconds: 20)) {
        print('BENCH_STALLED no frames for 20 s (is the window visible?)');
        _finish(2);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _next());
  }

  void _onTimings(List<FrameTiming> timings) {
    _lastFrame = DateTime.now();
    if (_recording) _timings.addAll(timings);
  }

  Future<void> _next() async {
    _index++;
    if (_index >= _queue.length) {
      print('BENCH_DONE ${_queue.length} scenarios');
      _finish(0);
      return;
    }
    final scenario = _queue[_index];
    for (var attempt = 1;; attempt++) {
      setState(() => _stage = KeyedSubtree(
            key: ValueKey('${scenario.id}#$attempt'),
            child: scenario.build(),
          ));
      await Future<void>.delayed(const Duration(milliseconds: _warmUpMs));
      _timings.clear();
      _recording = true;
      final watch = Stopwatch()..start();
      await Future<void>.delayed(const Duration(milliseconds: _measureMs));
      _recording = false;
      watch.stop();
      final timings = List.of(_timings);
      final seconds = watch.elapsedMicroseconds / 1e6;
      if (_starved(timings, seconds) && attempt < 4) {
        // The window was hidden or covered for part of the measurement;
        // what was recorded says nothing about the scene. Go again.
        print('BENCH_RETRY ${scenario.id} (${timings.length} frames in '
            '${seconds.toStringAsFixed(1)} s without being slow)');
        setState(() => _stage = null);
        await Future<void>.delayed(const Duration(seconds: 2));
        continue;
      }
      _report(scenario, timings, seconds);
      break;
    }
    if (_paintCost) _reportPaintCost(scenario);
    if (_snapshot && !kIsWeb) await _saveSnapshot(scenario);
    setState(() => _stage = null);
    // Let the previous scene's resources go before the next one starts.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    unawaited(_next());
  }

  /// Whether far fewer frames were produced than the display asks for
  /// although the frames that were produced had time to spare — the sign of
  /// a window the system stopped drawing, not of a slow scene.
  bool _starved(List<FrameTiming> timings, double seconds) {
    final view = PlatformDispatcher.instance.views.first;
    final refresh = view.display.refreshRate;
    if (refresh <= 0) return false;
    final fps = timings.length / seconds;
    if (fps >= refresh * 0.9) return false;
    if (timings.isEmpty) return true;
    var total = 0;
    for (final t in timings) {
      total += t.buildDuration.inMicroseconds + t.rasterDuration.inMicroseconds;
    }
    final meanMs = total / timings.length / 1000;
    // A scene that really needs more than a frame's worth of time is slow,
    // not starved.
    return meanMs < 1000 / refresh * 0.7;
  }

  void _report(Scenario scenario, List<FrameTiming> timings, double seconds) {
    final view = PlatformDispatcher.instance.views.first;
    Map<String, double> stats(Duration Function(FrameTiming) pick) {
      final ms = [for (final t in timings) pick(t).inMicroseconds / 1000]
        ..sort();
      if (ms.isEmpty) return const {};
      double at(double q) => ms[((ms.length - 1) * q).round()];
      double round(double v) => (v * 1000).round() / 1000;
      return {
        'mean': round(ms.reduce((a, b) => a + b) / ms.length),
        'p50': round(at(0.5)),
        'p90': round(at(0.9)),
        'p99': round(at(0.99)),
      };
    }

    print('BENCH_RESULT ${jsonEncode({
          'id': scenario.id,
          'package': scenario.package,
          'scene': scenario.scene,
          'count': scenario.count,
          'note': scenario.note,
          'frames': timings.length,
          'fps': (timings.length / seconds * 10).round() / 10,
          'build_ms': stats((t) => t.buildDuration),
          'raster_ms': stats((t) => t.rasterDuration),
          'size': [
            (view.physicalSize.width / view.devicePixelRatio).round(),
            (view.physicalSize.height / view.devicePixelRatio).round(),
          ],
          'dpr': view.devicePixelRatio,
          'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
          'mode': kProfileMode
              ? 'profile'
              : kReleaseMode
                  ? 'release'
                  : 'debug',
        })}');
  }

  /// Times the first custom painter of the scene: the median of several
  /// rounds, each the mean of many paints.
  void _reportPaintCost(Scenario scenario) {
    RenderCustomPaint? found;
    void visit(Element element) {
      if (found != null) return;
      final object = element.renderObject;
      if (object is RenderCustomPaint && object.painter != null) {
        found = object;
        return;
      }
      element.visitChildren(visit);
    }

    _stageKey.currentContext!.visitChildElements(visit);
    final target = found;
    if (target == null) {
      print('BENCH_PAINT ${scenario.id} no painter');
      return;
    }
    final painter = target.painter!;
    final size = target.size;
    double round() {
      const paints = 40;
      final watch = Stopwatch()..start();
      for (var i = 0; i < paints; i++) {
        final recorder = PictureRecorder();
        painter.paint(Canvas(recorder), size);
        recorder.endRecording().dispose();
      }
      return watch.elapsedMicroseconds / paints;
    }

    round(); // Warm up.
    final rounds = [for (var i = 0; i < _paintCostRounds; i++) round()]..sort();
    print('BENCH_PAINT ${scenario.id} '
        '${rounds[rounds.length ~/ 2].toStringAsFixed(1)} us '
        '(best ${rounds.first.toStringAsFixed(1)})');
  }

  Future<void> _saveSnapshot(Scenario scenario) async {
    try {
      final boundary = _stageKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image =
          await boundary.toImage(pixelRatio: _snapshotRatio.toDouble());
      final bytes = await image.toByteData(format: ImageByteFormat.png);
      image.dispose();
      final directory = Directory('${Directory.systemTemp.path}/particle_bench')
        ..createSync(recursive: true);
      final file =
          File('${directory.path}/${scenario.id.replaceAll('/', '_')}.png')
            ..writeAsBytesSync(bytes!.buffer.asUint8List());
      print('BENCH_SNAPSHOT ${file.path}');
    } catch (error) {
      print('BENCH_SNAPSHOT failed for ${scenario.id}: $error');
    }
  }

  void _finish(int code) {
    _watchdog?.cancel();
    if (!kIsWeb) exit(code);
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: _stageKey,
        child: ColoredBox(
          color: const Color(0xFF0B1026),
          child: SizedBox.expand(child: _stage ?? const SizedBox()),
        ),
      ),
    );
  }
}
