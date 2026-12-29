import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../../app/theme.dart';

enum _Weather {
  rain('Rain', 7, 'Rain showers', Icons.water_drop_outlined, [
    Color(0xFF1C2431),
    Color(0xFF3F4D61),
  ]),
  snow('Snow', -3, 'Light snow', Icons.ac_unit_rounded, [
    Color(0xFF0B1026),
    Color(0xFF2B3D66),
  ]),
  clear('Clear', 2, 'Clear night', Icons.nightlight_outlined, [
    Color(0xFF05060F),
    Color(0xFF1B1A45),
  ]);

  const _Weather(this.label, this.degrees, this.summary, this.icon, this.sky);

  final String label;
  final int degrees;
  final String summary;
  final IconData icon;
  final List<Color> sky;
}

/// A weather card whose sky follows the forecast: rain, snow or stars.
class WeatherMock extends StatefulWidget {
  const WeatherMock({super.key});

  static const code = '''
// One effect for each kind of weather.
final sky = switch (weather) {
  Weather.rain =>
    const ParticleEffect.rain(wind: -140),
  Weather.snow =>
    const ParticleEffect.snow(),
  Weather.clear =>
    const ParticleEffect.starfield(),
};

Stack(
  children: [
    Positioned.fill(child: sky),
    const Forecast(),
  ],
)''';

  @override
  State<WeatherMock> createState() => _WeatherMockState();
}

class _WeatherMockState extends State<WeatherMock> {
  _Weather _weather = _Weather.snow;

  @override
  Widget build(BuildContext context) {
    final weather = _weather;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: weather.sky,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              child: KeyedSubtree(
                key: ValueKey(weather),
                child: switch (weather) {
                  _Weather.rain => const ParticleEffect.rain(wind: -140),
                  _Weather.snow => const ParticleEffect.snow(),
                  _Weather.clear => const ParticleEffect.starfield(),
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 64, 22, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Tromsø', style: Pg.display(size: 26)),
                const SizedBox(height: 2),
                Text(
                  'Tuesday, 21:40',
                  style: Pg.ui(size: 13, color: Colors.white70),
                ),
                const SizedBox(height: 40),
                Text(
                  '${weather.degrees}°',
                  style: Pg.display(
                    size: 92,
                    weight: FontWeight.w500,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(weather.icon, size: 18, color: Colors.white),
                    const SizedBox(width: 8),
                    Text(
                      weather.summary,
                      style: Pg.ui(size: 16, weight: FontWeight.w500),
                    ),
                  ],
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0x1AFFFFFF),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final (index, hour)
                          in const ['22', '23', '00', '01'].indexed)
                        Column(
                          children: [
                            Text(
                              hour,
                              style: Pg.ui(size: 12, color: Colors.white70),
                            ),
                            const SizedBox(height: 8),
                            Icon(weather.icon, size: 18, color: Colors.white),
                            const SizedBox(height: 8),
                            Text(
                              '${weather.degrees - index}°',
                              style: Pg.ui(size: 14, weight: FontWeight.w600),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  height: 44,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0x24FFFFFF),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      for (final option in _Weather.values)
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => _weather = option),
                            child: AnimatedContainer(
                              duration: Pg.fast,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: option == weather
                                    ? Colors.white
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                option.label,
                                style: Pg.ui(
                                  size: 13.5,
                                  weight: FontWeight.w600,
                                  color: option == weather
                                      ? const Color(0xFF15161A)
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
