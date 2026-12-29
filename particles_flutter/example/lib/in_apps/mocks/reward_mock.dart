import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../../app/format.dart';
import '../../app/theme.dart';

const _gold = Color(0xFFFBBF24);
const _orange = Color(0xFFF97316);

/// A streak screen: sparkles around the badge, fireworks for the reward.
class RewardMock extends StatefulWidget {
  const RewardMock({super.key});

  static const code = '''
final shells = BurstEmitterController();

// Fireworks over the page, on demand.
ParticleEffect.fireworks(
  controller: shells,
  child: RewardPage(
    // Sparkles around the badge, always.
    badge: const ParticleEffect.sparkles(
      child: StreakBadge(days: 7),
    ),
    onClaim: shells.trigger,
  ),
)''';

  @override
  State<RewardMock> createState() => _RewardMockState();
}

class _RewardMockState extends State<RewardMock> {
  final _shells = BurstEmitterController();
  int _gems = 1200;

  void _claim() {
    _shells.trigger();
    setState(() => _gems += 50);
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF150F2E), Color(0xFF2A1650)],
        ),
      ),
      child: ParticleEffect.fireworks(
        controller: _shells,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 58, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                  decoration: BoxDecoration(
                    color: const Color(0x1FFFFFFF),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.diamond_rounded,
                          size: 15, color: Color(0xFF7DD3FC)),
                      const SizedBox(width: 6),
                      Text(
                        formatCount(_gems),
                        style: Pg.ui(size: 13, weight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              const Center(
                child: ParticleEffect.sparkles(
                  count: 26,
                  child: SizedBox(
                    width: 230,
                    height: 210,
                    child: Center(child: _Badge()),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '7 day streak',
                textAlign: TextAlign.center,
                style: Pg.display(size: 30),
              ),
              const SizedBox(height: 6),
              Text(
                'You practised every day this week.',
                textAlign: TextAlign.center,
                style: Pg.ui(size: 14, color: Colors.white70),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final day in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                    Column(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: const BoxDecoration(
                            color: _gold,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: Color(0xFF3B2300),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          day,
                          style: Pg.ui(size: 11.5, color: Colors.white60),
                        ),
                      ],
                    ),
                ],
              ),
              const Spacer(),
              Material(
                type: MaterialType.transparency,
                child: Ink(
                  height: 54,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [_gold, _orange]),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: InkWell(
                    onTap: _claim,
                    borderRadius: BorderRadius.circular(16),
                    child: Center(
                      child: Text(
                        'Claim 50 gems',
                        style: Pg.ui(
                          size: 15,
                          weight: FontWeight.w700,
                          color: const Color(0xFF3B2300),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 132,
      height: 132,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_gold, _orange],
        ),
      ),
      child: const Icon(
        Icons.local_fire_department_rounded,
        size: 72,
        color: Colors.white,
      ),
    );
  }
}
