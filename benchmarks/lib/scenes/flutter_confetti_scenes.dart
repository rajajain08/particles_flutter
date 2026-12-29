import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_confetti/flutter_confetti.dart';

import '../scenario.dart';

const _package = 'flutter_confetti';

/// The reference schedule: a volley of a quarter of [count] every half
/// second, each piece alive for two seconds, so [count] pieces are alive
/// from the fourth volley on (1.5 s after the scene starts).
///
/// A piece is alive for a fixed number of physics ticks whether or not it is
/// still on screen (confetti_physics.dart, `finished`), and every piece that
/// is not finished is painted (painter.dart). That is the same rule the
/// reference scene follows.
class _VolleyLoop extends StatefulWidget {
  const _VolleyLoop(this.count);

  final int count;

  @override
  State<_VolleyLoop> createState() => _VolleyLoopState();
}

class _VolleyLoopState extends State<_VolleyLoop> {
  final _controller = ConfettiController();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // The Confetti widget registers the controller in its initState, so the
    // first volley has to wait for the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.launch();
      _timer = Timer.periodic(
        const Duration(milliseconds: 500),
        (_) => _controller.launch(),
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Confetti(
      controller: _controller,
      particleBuilder: (_) => Square(),
      options: ConfettiOptions(
        particleCount: widget.count ~/ 4,
        x: 0.5,
        y: 0.30,
        spread: 360,
        // Speeds are per 60 Hz tick and lose 10% a tick (the default decay),
        // so a piece travels 10x its launch speed: up to 280 px here, like
        // the reference pieces (launched at 150-450 px/s against a drag of
        // 1.6).
        startVelocity: 18.75,
        // Gravity here is a steady fall (126 px/s at 0.7), where the
        // reference pieces accelerate to 187 px/s.
        gravity: 0.7,
        // A piece is painted for ticks + 1 physics steps of 1/60 s, so 119
        // is the two seconds of the reference.
        ticks: 119,
        // The reference pieces stay opaque for their whole life.
        fadeOut: false,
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
      note: 'Confetti widget with a controller, launched every half second; '
          'tilting quadrilaterals of about 10 px, physics at a fixed 60 Hz',
      build: () => _VolleyLoop(count),
    );

final flutterConfettiScenarios = <Scenario>[
  for (final n in const [500, 2000, 5000]) _confetti(n),
];
