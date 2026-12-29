import 'package:flutter/scheduler.dart';

/// Callback that provides deltaTime dt (in seconds) and time correction factor.
typedef RunnerCallback = void Function(double dt, double timeCorrection);

/// Runner provides a simple game loop, that updates the Engine on every frame.
class Runner {
  double _correction = 1.0;
  Ticker? _ticker;
  RunnerCallback? _dtCallback;

  // Maintain previous duration to calculate the next deltaTime.
  Duration _previousTime = Duration.zero;
  bool _hasPreviousTime = false;

  // Maintain previous deltaTime (in seconds) to calculate next time correction.
  // Initially, assumed that we are ticking at 60 frames per second.
  double _prevDeltaTime = 1 / 60;

  /// Creates a game loop that calls [dtCallback] on every frame.
  ///
  /// The ticker is created through [vsync] so it is muted whenever the widget's
  /// [TickerMode] disables animation (e.g. the route is covered by an opaque
  /// page) instead of scheduling frames forever.
  void run(TickerProvider vsync, RunnerCallback dtCallback) {
    _dtCallback = dtCallback;
    _ticker?.dispose();
    _hasPreviousTime = false;
    _ticker = vsync.createTicker(_tick);
    _ticker!.start();
  }

  /// Whether the loop is currently producing frames.
  bool get isRunning => _ticker?.isActive ?? false;

  /// Calculates time delta and correction factor from current time.
  void _tick(Duration currentTime) {
    final diff = _hasPreviousTime ? currentTime - _previousTime : Duration.zero;
    _previousTime = currentTime;
    _hasPreviousTime = true;

    // New delta time in seconds.
    final deltaTime = diff.inMicroseconds / Duration.microsecondsPerSecond;

    // Calculate time correction. Guard against a zero previous delta (first
    // frame) so the correction never divides by zero.
    _correction = _prevDeltaTime > 0 ? deltaTime / _prevDeltaTime : 1.0;
    if (deltaTime > 0) _prevDeltaTime = deltaTime;
    _dtCallback?.call(deltaTime, _correction);
  }

  /// Stops producing frames until [resume] is called. Unlike a muted ticker,
  /// a paused runner schedules no frames at all.
  void pause() {
    final ticker = _ticker;
    if (ticker != null && ticker.isActive) ticker.stop();
    _hasPreviousTime = false;
  }

  /// Restarts the loop after [pause]. The first frame after resuming has a
  /// delta of zero, so nothing jumps.
  void resume() {
    final ticker = _ticker;
    if (ticker == null || ticker.isActive) return;
    _hasPreviousTime = false;
    ticker.start();
  }

  /// Stops the runner, and reset all values.
  void stop() {
    _ticker?.dispose();
    _correction = 1.0;
    _previousTime = Duration.zero;
    _hasPreviousTime = false;
    _prevDeltaTime = 1 / 60;
    _ticker = null;
    _dtCallback = null;
  }
}
