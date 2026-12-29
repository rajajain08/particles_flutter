import 'dart:async';

import 'package:confetti/confetti.dart';
import 'package:flutter/widgets.dart';

import '../scenario.dart';

const _package = 'confetti';

/// `--dart-define=CONFETTI_PROBE=true` prints the package's own count of
/// active pieces once a second, to check that the scene holds its count.
const _probe = bool.fromEnvironment('CONFETTI_PROBE');

/// Keeps [count] pieces in the air.
///
/// The package has no lifetime and no particle count: a piece is active
/// until it falls out of the screen (particle.dart, _isOutsideOfBorder: 10%
/// past the bottom or the sides), and the only control is how often the
/// emitter fires. How many pieces are in the air therefore depends on the
/// window height and on the frame rate, not on a setting.
///
/// To hold a known count the scene reads the package's own
/// `particleStatsCallback` every frame and switches emission off with
/// `controller.stop()` when [count] pieces are active and back on with
/// `controller.play()` when fewer are. While it is on, the emitter adds
/// `count / 50` pieces a frame, so the count stays within 2% of [count]
/// (measured in the app with CONFETTI_PROBE: 488-509, 1971-2039 and
/// 4926-5099 for 500, 2000 and 5000).
///
/// The switching is not free: each `play()` makes the package run one more
/// simulation step in that frame. Against free-running emission at a similar
/// count (2300 pieces), the mean build time per piece was within run-to-run
/// noise (-5% and +3% in two runs) and raster time was the same, but the p99
/// build time per piece was 17% and 60% higher.
///
/// About 12% of the active pieces are just outside the window at any moment
/// (test/particle_count_test.dart); the other confetti scenes keep all of
/// theirs inside it.
class _HeldConfetti extends StatefulWidget {
  const _HeldConfetti(this.count);

  final int count;

  @override
  State<_HeldConfetti> createState() => _HeldConfettiState();
}

class _HeldConfettiState extends State<_HeldConfetti> {
  late final ConfettiController _controller =
      ConfettiController(particleStatsCallback: _onStats);
  bool _emitting = true;
  bool _disposed = false;

  // Probe only.
  final Stopwatch _clock = Stopwatch();
  int _nextReport = 1;
  int _frames = 0, _sum = 0, _min = 1 << 30, _max = 0;

  @override
  void initState() {
    super.initState();
    _controller.play();
    if (_probe) _clock.start();
  }

  void _onStats(ParticleStats stats) {
    final active = stats.activeNumberOfParticles;
    if (_probe) _report(active);
    final shouldEmit = active < widget.count;
    if (shouldEmit == _emitting) return;
    _emitting = shouldEmit;
    // This runs inside the package's animation listener; change its state
    // once the listener has returned.
    scheduleMicrotask(() {
      if (_disposed) return;
      if (_emitting) {
        _controller.play();
      } else {
        _controller.stop();
      }
    });
  }

  void _report(int active) {
    _frames++;
    _sum += active;
    if (active < _min) _min = active;
    if (active > _max) _max = active;
    if (_clock.elapsedMilliseconds < _nextReport * 1000) return;
    // ignore: avoid_print
    print('CONFETTI_PROBE ${widget.count} t=${_nextReport}s frames=$_frames '
        'active min=$_min mean=${(_sum / _frames).round()} max=$_max');
    _nextReport++;
    _frames = 0;
    _sum = 0;
    _min = 1 << 30;
    _max = 0;
  }

  @override
  void dispose() {
    _disposed = true;
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      // The reference fires from the same point.
      alignment: const Alignment(0, -0.4),
      child: ConfettiWidget(
        confettiController: _controller,
        blastDirectionality: BlastDirectionality.explosive,
        shouldLoop: true,
        // Fire on every frame while emission is on...
        emissionFrequency: 1,
        numberOfParticles: (widget.count / 50).ceil(),
        // ...including slow ones: by default the package stops emitting
        // whenever a frame takes longer than 1/60 s.
        pauseEmissionOnLowFrameRate: false,
        minimumSize: const Size(6, 9),
        maximumSize: const Size(10, 15),
        colors: const [
          Color(0xFFFF4D6D),
          Color(0xFFFFB703),
          Color(0xFF06D6A0),
          Color(0xFF3A86FF),
          Color(0xFF8338EC),
        ],
      ),
    );
  }
}

Scenario _confetti(int count) => Scenario(
      package: _package,
      scene: 'confetti',
      count: count,
      note: 'no lifetime or count setting in the package: a piece stays until '
          'it leaves the screen, so the scene holds the count by pausing and '
          'resuming emission from the particleStatsCallback; about 88% of the '
          'counted pieces are inside the window (all of them are in the '
          'other confetti scenes)',
      build: () => _HeldConfetti(count),
    );

final confettiScenarios = <Scenario>[
  for (final n in const [500, 2000, 5000]) _confetti(n),
];
