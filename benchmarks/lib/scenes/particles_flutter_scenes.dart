import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../scenario.dart';

const _package = 'particles_flutter';

/// `--dart-define=PF_BATCHED=false` draws every circle individually, to
/// measure what batching buys.
const _batched = bool.fromEnvironment('PF_BATCHED', defaultValue: true);

Scenario _circles(int count) => Scenario(
      package: _package,
      scene: 'circles',
      count: count,
      build: () {
        final rng = Random(1);
        return Particles(
          batched: _batched,
          boundType: BoundType.wrapAround,
          particles: List.generate(
            count,
            (_) => CircularParticle(
              radius: 1 + rng.nextDouble() * 3,
              color:
                  Color.fromRGBO(255, 255, 255, 0.4 + rng.nextDouble() * 0.6),
              velocity: Offset(
                (rng.nextDouble() - 0.5) * 80,
                (rng.nextDouble() - 0.5) * 80,
              ),
            ),
          ),
        );
      },
    );

Scenario _snow(int count) => Scenario(
      package: _package,
      scene: 'snow',
      count: count,
      build: () => ParticleEffect.snow(count: count, seed: 1),
    );

Scenario _lifetime(int count) => Scenario(
      package: _package,
      scene: 'fading',
      count: count,
      note: 'color, scale and opacity animated over each lifetime',
      build: () {
        final rng = Random(2);
        return Particles(
          batched: _batched,
          boundType: BoundType.wrapAround,
          particles: List.generate(
            count,
            (_) => CircularParticle(
              radius: 2 + rng.nextDouble() * 3,
              color: Colors.amber,
              endColor: Colors.deepOrange,
              velocity: Offset(
                (rng.nextDouble() - 0.5) * 60,
                (rng.nextDouble() - 0.5) * 60,
              ),
              lifetime: 1 + rng.nextDouble() * 3,
              endScale: 0.2,
              endOpacity: 0,
            ),
          ),
        );
      },
    );

Scenario _glow(int count) => Scenario(
      package: _package,
      scene: 'glow',
      count: count,
      note: 'every particle has a blurred halo',
      build: () {
        final rng = Random(3);
        return Particles(
          batched: _batched,
          boundType: BoundType.wrapAround,
          particles: List.generate(
            count,
            (_) => CircularParticle(
              radius: 1.5 + rng.nextDouble() * 1.5,
              glowSigma: 4 + rng.nextDouble() * 3,
              color: const Color(0xFFE9FF8A),
              velocity: Offset(
                (rng.nextDouble() - 0.5) * 40,
                (rng.nextDouble() - 0.5) * 40,
              ),
            ),
          ),
        );
      },
    );

Scenario _network(int count) => Scenario(
      package: _package,
      scene: 'network',
      count: count,
      note: 'dots joined by lines when closer than 110 px',
      build: () {
        final rng = Random(4);
        return Particles(
          batched: _batched,
          boundType: BoundType.bounce,
          connectDots: true,
          particles: List.generate(
            count,
            (_) => CircularParticle(
              radius: 2,
              color: Colors.white70,
              velocity: Offset(
                (rng.nextDouble() - 0.5) * 60,
                (rng.nextDouble() - 0.5) * 60,
              ),
            ),
          ),
        );
      },
    );

/// Confetti that keeps [count] pieces in the air, all of them inside the
/// window: a volley of a quarter of them every half second, each piece
/// living two seconds. (Faster, longer-lived pieces would spend a third of
/// their life off screen, where they cost less to draw.)
class _ConfettiLoop extends StatefulWidget {
  const _ConfettiLoop(this.count);

  final int count;

  @override
  State<_ConfettiLoop> createState() => _ConfettiLoopState();
}

class _ConfettiLoopState extends State<_ConfettiLoop> {
  @override
  Widget build(BuildContext context) {
    final rng = Random(5);
    const colors = [
      Color(0xFFFF4D6D),
      Color(0xFFFFB703),
      Color(0xFF06D6A0),
      Color(0xFF3A86FF),
      Color(0xFF8338EC),
    ];
    final perVolley = max(1, widget.count ~/ 4);
    return Particles(
      batched: _batched,
      particles: const [],
      burstEmitters: [
        BurstEmitter(
          position: (size) => Offset(size.width / 2, size.height * 0.30),
          particleCount: perVolley,
          maxPoolSize: widget.count * 2,
          repeatCount: 0,
          repeatInterval: const Duration(milliseconds: 500),
          pattern: const RadialBurst(minSpeed: 150, maxSpeed: 450),
          physics: const ParticlePhysics(gravityScale: 300, drag: 1.6),
          particleFactory: (_, __) => ConfettiParticle(
            width: 6 + rng.nextDouble() * 4,
            height: 9 + rng.nextDouble() * 6,
            color: colors[rng.nextInt(colors.length)],
            velocity: Offset.zero,
            rotationSpeed: (rng.nextDouble() - 0.5) * 10,
            flipSpeed: 6 + rng.nextDouble() * 8,
            lifetime: 2,
          ),
        ),
      ],
    );
  }
}

Scenario _confetti(int count) => Scenario(
      package: _package,
      scene: 'confetti',
      count: count,
      note: 'rotating, flipping rectangles kept in the air by repeated bursts',
      build: () => _ConfettiLoop(count),
    );

/// Three small pictures drawn once — a star, a leaf and a snowflake — for
/// the image scene to share, as an app would share its decoded assets.
List<ui.Image>? _sprites;
List<ui.Image> _spriteImages() => _sprites ??= [
      for (var kind = 0; kind < 3; kind++)
        () {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder)..translate(32, 32);
          switch (kind) {
            case 0:
              canvas.drawPath(
                ParticlePaths.star(radius: 26),
                Paint()..color = const Color(0xFFFFD54F),
              );
            case 1:
              canvas.drawOval(
                Rect.fromCenter(center: Offset.zero, width: 26, height: 52),
                Paint()..color = const Color(0xFF81C784),
              );
            default:
              final stroke = Paint()
                ..color = const Color(0xFFE3F2FD)
                ..strokeWidth = 4
                ..strokeCap = StrokeCap.round;
              for (var arm = 0; arm < 3; arm++) {
                final a = arm * pi / 3;
                canvas.drawLine(Offset(cos(a), sin(a)) * 26,
                    Offset(cos(a), sin(a)) * -26, stroke);
              }
          }
          final picture = recorder.endRecording();
          final image = picture.toImageSync(64, 64);
          picture.dispose();
          return image;
        }(),
    ];

Scenario _images(int count) => Scenario(
      package: _package,
      scene: 'images',
      count: count,
      note: 'three 64 px images, turning and drifting',
      build: () {
        final rng = Random(6);
        final images = _spriteImages();
        return Particles(
          batched: _batched,
          boundType: BoundType.wrapAround,
          particles: List.generate(count, (i) {
            final size = 12 + rng.nextDouble() * 16;
            return ImageParticle(
              particleImage: images[rng.nextInt(images.length)],
              width: size,
              height: size,
              color:
                  Color.fromRGBO(255, 255, 255, 0.5 + rng.nextDouble() * 0.5),
              velocity: Offset(
                (rng.nextDouble() - 0.5) * 60,
                (rng.nextDouble() - 0.5) * 60,
              ),
              rotationSpeed: (rng.nextDouble() - 0.5) * 3,
            );
          }),
        );
      },
    );

Scenario _preset(String scene, int count, Widget Function() build) =>
    Scenario(package: _package, scene: scene, count: count, build: build);

final particlesFlutterScenarios = <Scenario>[
  for (final n in const [1000, 5000, 10000, 20000]) _circles(n),
  for (final n in const [1000, 5000]) _snow(n),
  for (final n in const [1000, 5000]) _lifetime(n),
  for (final n in const [100, 500, 2000]) _glow(n),
  for (final n in const [300, 1000]) _network(n),
  for (final n in const [500, 2000, 5000]) _confetti(n),
  _preset('fire', 456, () => const ParticleEffect.fire(seed: 1)),
  _preset(
    'emoji',
    300,
    () => const ParticleEffect.emoji(
        emojis: ['❤️', '🎉', '✨', '🔥'], count: 300, seed: 1),
  ),
  _preset('fireworks', 70, () => const ParticleEffect.fireworks(seed: 1)),
  for (final n in const [300, 1000]) _images(n),
];
