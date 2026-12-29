import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// What the meter last measured.
@immutable
class FrameStats {
  const FrameStats({this.fps, this.uiMs, this.gpuMs, this.frameMs = const []});

  /// Frames per second, counted from the frames that were actually drawn.
  final double? fps;

  /// Average time the UI thread spent building a frame, or `null` if the
  /// platform has not reported any.
  final double? uiMs;

  /// Average time spent rasterising a frame, or `null` if the platform
  /// does not report it.
  final double? gpuMs;

  /// UI + GPU time of the most recent frames, oldest first.
  final List<double> frameMs;
}

/// Measures the frame rate with a ticker and reads build and raster times
/// from the engine's [FrameTiming]s, publishing a new [FrameStats] about
/// twice a second.
class FrameMeter extends ValueNotifier<FrameStats> {
  FrameMeter(TickerProvider vsync) : super(const FrameStats()) {
    _ticker = vsync.createTicker(_onTick)..start();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  static const _window = Duration(milliseconds: 500);
  static const _history = 90;

  late final Ticker _ticker;
  Duration _windowStart = Duration.zero;
  int _frames = 0;

  int _timings = 0;
  int _uiMicros = 0;
  int _gpuMicros = 0;
  double? _uiMs;
  double? _gpuMs;
  final List<double> _frameMs = [];

  void _onTick(Duration elapsed) {
    _frames++;
    final span = elapsed - _windowStart;
    if (span < _window) return;
    final fps = _frames * Duration.microsecondsPerSecond / span.inMicroseconds;
    _frames = 0;
    _windowStart = elapsed;
    if (_timings > 0) {
      _uiMs = _uiMicros / _timings / 1000;
      // Some platforms report no raster time at all.
      _gpuMs = _gpuMicros > 0 ? _gpuMicros / _timings / 1000 : null;
      _timings = _uiMicros = _gpuMicros = 0;
    }
    value = FrameStats(
      fps: fps,
      uiMs: _uiMs,
      gpuMs: _gpuMs,
      frameMs: List.of(_frameMs),
    );
  }

  void _onTimings(List<FrameTiming> timings) {
    for (final timing in timings) {
      final ui = timing.buildDuration.inMicroseconds;
      final gpu = timing.rasterDuration.inMicroseconds;
      _timings++;
      _uiMicros += ui;
      _gpuMicros += gpu;
      _frameMs.add((ui + gpu) / 1000);
    }
    if (_frameMs.length > _history) {
      _frameMs.removeRange(0, _frameMs.length - _history);
    }
  }

  /// Forgets what was measured, for when the scene changes.
  void restart() {
    _frameMs.clear();
    _timings = _uiMicros = _gpuMicros = 0;
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _ticker.dispose();
    super.dispose();
  }
}
