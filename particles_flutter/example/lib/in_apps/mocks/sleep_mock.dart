import 'dart:math';

import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../../app/theme.dart';

const _session = Duration(minutes: 25);

/// A wind-down timer under a night sky with the odd shooting star.
class SleepMock extends StatefulWidget {
  const SleepMock({super.key});

  static const code = '''
const Stack(
  fit: StackFit.expand,
  children: [
    ParticleEffect.starfield(),
    ParticleEffect.shootingStars(),
    WindDownTimer(),
  ],
)''';

  @override
  State<SleepMock> createState() => _SleepMockState();
}

class _SleepMockState extends State<SleepMock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _timer = AnimationController(
    vsync: this,
    duration: _session,
  )..forward();

  @override
  void dispose() {
    _timer.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      if (_timer.isAnimating) {
        _timer.stop();
      } else if (_timer.isCompleted) {
        _timer.forward(from: 0);
      } else {
        _timer.forward();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF04050D), Color(0xFF141637)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ParticleEffect.starfield(),
          const ParticleEffect.shootingStars(),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 64, 24, 36),
            child: Column(
              children: [
                const Icon(Icons.nightlight_round,
                    size: 22, color: Color(0xFFCBD5FF)),
                const SizedBox(height: 10),
                Text('Wind down', style: Pg.display(size: 24)),
                const SizedBox(height: 4),
                Text(
                  'Lights out at 22:30',
                  style: Pg.ui(size: 13, color: Colors.white60),
                ),
                const Spacer(),
                SizedBox(
                  width: 216,
                  height: 216,
                  child: AnimatedBuilder(
                    animation: _timer,
                    builder: (context, _) {
                      final left = _session * (1 - _timer.value);
                      final minutes = left.inMinutes.toString().padLeft(2, '0');
                      final seconds =
                          (left.inSeconds % 60).toString().padLeft(2, '0');
                      return CustomPaint(
                        painter: _Ring(1 - _timer.value),
                        child: Center(
                          child: Text(
                            '$minutes:$seconds',
                            style: Pg.display(
                              size: 50,
                              weight: FontWeight.w500,
                            ).copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const Spacer(),
                Material(
                  color: const Color(0x24FFFFFF),
                  shape: const CircleBorder(
                    side: BorderSide(color: Color(0x33FFFFFF)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _toggle,
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: Icon(
                        _timer.isAnimating
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 30,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A thin ring showing how much of the session is left.
class _Ring extends CustomPainter {
  const _Ring(this.left);

  final double left;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(4);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      0,
      2 * pi,
      false,
      paint..color = const Color(0x24FFFFFF),
    );
    canvas.drawArc(
      rect,
      -pi / 2,
      2 * pi * left,
      false,
      paint..color = const Color(0xFFCBD5FF),
    );
  }

  @override
  bool shouldRepaint(_Ring oldDelegate) => oldDelegate.left != left;
}
