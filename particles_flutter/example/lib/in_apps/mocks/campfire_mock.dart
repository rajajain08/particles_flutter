import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../../app/theme.dart';

/// How big the fire burns: label to flame scale.
const _flames = {'Low': 0.75, 'Steady': 1.0, 'Roaring': 1.35};

/// An ambient-sound screen with a campfire: a small box of fire, embers
/// drifting up the whole screen.
class CampfireMock extends StatefulWidget {
  const CampfireMock({super.key});

  static const code = '''
Stack(
  alignment: Alignment.bottomCenter,
  children: [
    // Sparks over the whole screen.
    const Positioned.fill(
      child: ParticleEffect.embers(
        count: 30,
      ),
    ),
    // A narrow box makes a campfire.
    SizedBox(
      width: 180,
      height: 300,
      child: ParticleEffect.fire(
        scale: flame,
      ),
    ),
  ],
)''';

  @override
  State<CampfireMock> createState() => _CampfireMockState();
}

class _CampfireMockState extends State<CampfireMock> {
  String _flame = 'Steady';

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF080504), Color(0xFF24100A)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ParticleEffect.embers(count: 30),
          // The ground glows where the fire sits.
          const Positioned(
            left: 10,
            bottom: 30,
            width: 300,
            height: 300,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Color(0x59FF7A1A), Color(0x00FF7A1A)],
                ),
              ),
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 158,
            height: 44,
            child: CustomPaint(painter: _Logs()),
          ),
          Positioned(
            left: 70,
            bottom: 184,
            width: 180,
            height: 300,
            child: ParticleEffect.fire(scale: _flames[_flame]!),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 64, 22, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Campfire', style: Pg.display(size: 26)),
                const SizedBox(height: 4),
                Text(
                  'Crackling fire · 45 min left',
                  style: Pg.ui(size: 13, color: Colors.white60),
                ),
                const Spacer(),
                Container(
                  height: 44,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0x1FFFFFFF),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      for (final flame in _flames.keys)
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => _flame = flame),
                            child: AnimatedContainer(
                              duration: Pg.fast,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: flame == _flame
                                    ? const Color(0xFFFFB347)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                flame,
                                style: Pg.ui(
                                  size: 13.5,
                                  weight: FontWeight.w600,
                                  color: flame == _flame
                                      ? const Color(0xFF2A1203)
                                      : Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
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

/// Two crossed logs.
class _Logs extends CustomPainter {
  const _Logs();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    void log(double angle, Color color) {
      canvas
        ..save()
        ..translate(center.dx, center.dy)
        ..rotate(angle)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 150, height: 18),
            const Radius.circular(9),
          ),
          Paint()..color = color,
        )
        ..restore();
    }

    log(0.16, const Color(0xFF4A2A18));
    log(-0.16, const Color(0xFF63391F));
  }

  @override
  bool shouldRepaint(_Logs oldDelegate) => false;
}
