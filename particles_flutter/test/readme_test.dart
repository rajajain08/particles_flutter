// The code samples from README.md, kept here as real code so that a sample
// that stops compiling or throws fails the build. When you change a sample
// in the README, change it here too.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

final rng = Random(1);

Future<void> _run(WidgetTester tester, Widget child,
    {double seconds = 2}) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  for (var i = 0; i < (seconds * 30).round(); i++) {
    await tester.pump(const Duration(microseconds: 33333));
  }
  expect(tester.takeException(), isNull);
}

// --- "Confetti in your own layout" ---------------------------------------------------

class PayButton extends StatefulWidget {
  const PayButton({super.key});

  @override
  State<PayButton> createState() => _PayButtonState();
}

class _PayButtonState extends State<PayButton> {
  final _confetti = BurstEmitterController();

  @override
  Widget build(BuildContext context) {
    // Drawn over the button, and the button still gets its taps.
    return ParticleEffect.confetti(
      controller: _confetti, // with a controller it waits for trigger()
      child: Center(
        child: FilledButton(
          onPressed: _confetti.trigger, // fire!
          child: const Text('Pay'),
        ),
      ),
    );
  }
}

// --- "Build your own" -------------------------------------------------------

class Starfield extends StatelessWidget {
  const Starfield({super.key});

  @override
  Widget build(BuildContext context) {
    final rng = Random();
    return ColoredBox(
      color: Colors.black,
      child: Particles(
        // No width/height: fills the space its parent gives it.
        boundType: BoundType.wrapAround,
        particles: List.generate(
          120,
          (_) => CircularParticle(
            radius: rng.nextDouble() * 2 + 0.5,
            color: Colors.white70,
            velocity: Offset(
              (rng.nextDouble() - 0.5) * 40, // pixels per second
              (rng.nextDouble() - 0.5) * 40,
            ),
          ),
        ),
      ),
    );
  }
}

// --- "Custom shapes" --------------------------------------------------------

class PlusParticle extends Particle {
  PlusParticle({required super.color, required super.velocity, super.lifetime});

  @override
  void drawParticle(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = paintColor // includes lifetime color + opacity
      ..strokeWidth = 2;
    canvas.drawLine(const Offset(-5, 0), const Offset(5, 0), paint);
    canvas.drawLine(const Offset(0, -5), const Offset(0, 5), paint);
  }
}

int _burstParticles(WidgetTester tester) => tester
    .widget<Particles>(find.byType(Particles))
    .burstEmitters
    .expand((emitter) => emitter.particles)
    .where((p) => !p.isExpired)
    .length;

void main() {
  testWidgets('ready-made effects: wrapping a widget', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: ParticleEffect.snow(
        child: Scaffold(
          backgroundColor: Color(0xFF0B1026),
          body: Center(child: Text('Let it snow')),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Let it snow'), findsOneWidget);
    expect(tester.getSize(find.byType(Particles)), const Size(800, 600));
    expect(tester.takeException(), isNull);
  });

  testWidgets('ready-made effects in a Stack', (tester) async {
    await _run(
      tester,
      const Stack(
        children: [
          Positioned.fill(child: ColoredBox(color: Color(0xFF0B1026))),
          Positioned.fill(child: ParticleEffect.starfield()),
          Center(child: Text('Hello')),
        ],
      ),
    );
    expect(find.text('Hello'), findsOneWidget);
  });

  testWidgets('confetti in one line', (tester) async {
    await _run(
      tester,
      Builder(
        builder: (context) => FilledButton(
          onPressed: () => showConfetti(context),
          child: const Text('Place order'),
        ),
      ),
      seconds: 0.1,
    );
    await tester.tap(find.text('Place order'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(_burstParticles(tester), greaterThan(100));
    // It cleans up after itself.
    for (var i = 0; i < 180; i++) {
      await tester.pump(const Duration(microseconds: 33333));
    }
    expect(find.byType(ParticleEffect), findsNothing);
  });

  testWidgets('confetti in one line: at a point, and with options',
      (tester) async {
    var finished = false;
    await _run(
      tester,
      Builder(
        builder: (context) => Column(
          children: [
            // Pop from the point that was tapped instead of the corners:
            GestureDetector(
              onTapDown: (details) =>
                  showConfetti(context, at: details.globalPosition),
              child: const Text('Tap me'),
            ),
            TextButton(
              onPressed: () async {
                // Options, and knowing when it is over:
                final handle = showConfetti(
                  context,
                  count: 200,
                  colors: const [Colors.amber, Colors.white],
                  shapes: [
                    ParticlePaths.star(radius: 7),
                    ParticlePaths.heart(radius: 7),
                  ],
                );
                await handle.done;
                finished = true;
              },
              child: const Text('Options'),
            ),
          ],
        ),
      ),
      seconds: 0.1,
    );
    await tester.tap(find.text('Tap me'));
    await tester.tap(find.text('Options'));
    await tester.pump();
    expect(find.byType(ParticleEffect), findsNWidgets(2));
    for (var i = 0; i < 180; i++) {
      await tester.pump(const Duration(microseconds: 33333));
    }
    expect(find.byType(ParticleEffect), findsNothing);
    expect(finished, isTrue);
  });

  testWidgets('showParticleEffect plays any effect over the screen',
      (tester) async {
    await _run(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showParticleEffect(
            context,
            const ParticleEffect.fireworks(),
            duration: const Duration(seconds: 6),
          ),
          child: const Text('Show'),
        ),
      ),
      seconds: 0.1,
    );
    await tester.tap(find.text('Show'));
    await tester.pump();
    expect(find.byType(ParticleEffect), findsOneWidget);
    for (var i = 0; i < 200; i++) {
      await tester.pump(const Duration(microseconds: 33333));
    }
    expect(find.byType(ParticleEffect), findsNothing);
  });

  testWidgets('hearts and emoji reactions on tap', (tester) async {
    final likes = BurstEmitterController();
    await _run(
      tester,
      Center(
        child: ParticleEffect.hearts(
          controller: likes, // pops on demand instead of a steady stream
          child: IconButton(
            icon: const Icon(Icons.favorite),
            onPressed: likes.trigger, // a few hearts float up and fade
          ),
        ),
      ),
      seconds: 0.1,
    );
    expect(_burstParticles(tester), 0);
    await tester.tap(find.byIcon(Icons.favorite));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_burstParticles(tester), 6);

    final reactions = BurstEmitterController();
    await _run(
      tester,
      ParticleEffect.emoji(
        emojis: const ['👍', '🔥'],
        controller: reactions,
      ),
      seconds: 0.1,
    );
    reactions.trigger();
    await tester.pump(const Duration(milliseconds: 16));
    expect(_burstParticles(tester), 5);
  });

  testWidgets('the effect table constructors', (tester) async {
    final c = BurstEmitterController();
    for (final effect in <Widget>[
      const ParticleEffect.snow(),
      ParticleEffect.confetti(controller: c),
      const ParticleEffect.fireworks(),
      ParticleEffect.hearts(controller: c),
      const ParticleEffect.sparkles(),
      const ParticleEffect.petals(),
      const ParticleEffect.rain(wind: -140),
      const ParticleEffect.starfield(),
      const ParticleEffect.shootingStars(),
      const ParticleEffect.fireflies(),
      const ParticleEffect.bubbles(),
      const ParticleEffect.embers(),
      const ParticleEffect.fire(),
      const ParticleEffect.network(),
      const ParticleEffect.emoji(emojis: ['❤️', '✨'], rising: true),
    ]) {
      await _run(tester, KeyedSubtree(key: UniqueKey(), child: effect),
          seconds: 0.5);
    }
  });

  testWidgets('confetti in your own layout', (tester) async {
    await _run(tester, const PayButton(), seconds: 0.5);
    expect(_burstParticles(tester), 0);
    await tester.tap(find.text('Pay'));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_burstParticles(tester), greaterThan(100));
  });

  testWidgets('fireworks where the user taps', (tester) async {
    final shells = BurstEmitterController();
    await _run(
      tester,
      GestureDetector(
        behavior: HitTestBehavior.opaque, // particles let taps through
        onTapDown: (details) => shells.trigger(at: details.localPosition),
        child: ParticleEffect.fireworks(controller: shells, autoPlay: false),
      ),
      seconds: 0.2,
    );
    expect(_burstParticles(tester), 0);
    await tester.tapAt(const Offset(200, 200));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_burstParticles(tester), greaterThan(50));
  });

  testWidgets('build your own: Starfield', (tester) async {
    await _run(tester, const Starfield());
    expect(tester.widget<Particles>(find.byType(Particles)).particles,
        hasLength(120));
  });

  testWidgets('recipe: sparks where the user taps', (tester) async {
    final sparks = BurstEmitterController();
    await _run(
      tester,
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (details) => sparks.trigger(at: details.localPosition),
        child: Particles(
          particles: const [],
          burstEmitters: [
            BurstEmitter(
              controller: sparks,
              particleCount: 40,
              pattern: const RadialBurst(minSpeed: 80, maxSpeed: 260),
              physics: const ParticlePhysics(gravityScale: 300, drag: 1),
              particleFactory: (index, total) => CircularParticle(
                radius: 3,
                color: Colors.amber,
                velocity: Offset.zero, // the pattern sets it
                lifetime: 1.2, // burst particles need a lifetime
                endScale: 0,
                endOpacity: 0,
              ),
            ),
          ],
        ),
      ),
      seconds: 0.2,
    );
    await tester.tapAt(const Offset(120, 300));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_burstParticles(tester), 40);
  });

  testWidgets('recipe: particle network background', (tester) async {
    await _run(
      tester,
      Particles(
        boundType: BoundType.bounce,
        connectDots: true,
        connectionStyle: const ConnectionStyle(
          maxDistance: 130,
          color: Colors.white24,
          strokeWidth: 1,
        ),
        interaction: const ParticleInteraction(
          awayRadius: 140, // a tap pushes dots this far
          enableHover: true, // so does the mouse cursor
          hoverRadius: 90,
        ),
        particles: List.generate(
          80,
          (_) => CircularParticle(
            radius: 2,
            color: Colors.white70,
            velocity:
                Offset(rng.nextDouble() * 50 - 25, rng.nextDouble() * 50 - 25),
          ),
        ),
      ),
    );
  });

  testWidgets('recipe: fading, shrinking, color-shifting particles',
      (tester) async {
    await _run(
      tester,
      Particles(particles: [
        CircularParticle(
          radius: 4,
          color: Colors.white,
          velocity: const Offset(0, -60),
          lifetime: 2.5, // seconds
          colorGradient: const [Colors.white, Colors.amber, Colors.deepOrange],
          endScale: 0.2, // shrink to 20%
          startOpacity: 0, // both ends at 0 =
          endOpacity: 0, // fade in, peak, fade out
          trailEnabled: true,
          trailLength: 8,
          glowSigma: 3,
        ),
      ]),
    );
  });

  testWidgets('recipe: a fountain keeps flowing', (tester) async {
    await _run(
      tester,
      Particles(
        boundType: BoundType.none,
        particlePhysics: const ParticlePhysics(gravityScale: 500),
        particleEmitter: Emitter.area(
          // A short strip at the bottom center of the canvas.
          area: (size) => Rect.fromLTWH(size.width / 2 - 6, size.height, 12, 1),
          clusterSize: 3,
          delay: const Duration(milliseconds: 40),
          recycles: true, // drops that leave the canvas come back
        ),
        particles: List.generate(
          160,
          (_) => CircularParticle(
            radius: 2.5,
            color: Colors.lightBlueAccent,
            velocity: Offset(
                rng.nextDouble() * 120 - 60, -520 - rng.nextDouble() * 120),
          ),
        ),
      ),
      seconds: 8,
    );
    final size = tester.getSize(find.byType(Particles));
    final drops = tester.widget<Particles>(find.byType(Particles)).particles;
    // Long after the last drop was first released, drops are still in the air.
    final airborne =
        drops.where((p) => p.position.dy < size.height - 40).length;
    expect(airborne, greaterThan(60));
  });

  testWidgets('recipe: particles that follow the finger', (tester) async {
    Offset pointer = Offset.zero;
    final dots = List.generate(
      40,
      (_) => CircularParticle(
        radius: 2,
        color: Colors.white,
        velocity:
            Offset(rng.nextDouble() * 20 - 10, rng.nextDouble() * 20 - 10),
      ),
    );
    await _run(
      tester,
      Listener(
        behavior: HitTestBehavior.opaque, // particles let the pointer through
        onPointerMove: (event) => pointer = event.localPosition,
        onPointerHover: (event) => pointer = event.localPosition,
        child: Particles(
          boundType: BoundType.wrapAround,
          particlePhysics: ParticlePhysics(
            gravityScale: 0,
            maxSpeed: 320,
            steering: 0.6, // settle back to their own pace afterwards
            attractors: [
              Attractor(
                position: () => pointer, // read every frame
                strength: 2400, // negative repels
                radius: 260,
              ),
            ],
          ),
          particles: dots,
        ),
      ),
    );
    // The listener really hears the pointer (it would not without
    // `behavior: HitTestBehavior.opaque`), and the particles come to it.
    final gesture = await tester.startGesture(const Offset(300, 200));
    await gesture.moveTo(const Offset(320, 220));
    expect(pointer, isNot(Offset.zero));
    double spread() =>
        dots
            .map((p) => (p.position - pointer).distance)
            .reduce((a, b) => a + b) /
        dots.length;
    final before = spread();
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(microseconds: 33333));
    }
    expect(spread(), lessThan(before));
    await gesture.up();
  });

  testWidgets('recipe: text made of particles', (tester) async {
    const canvasSize = Size(800, 600);
    late List<Offset> points;
    await tester.runAsync(() async {
      points = await ParticleShapeSampler.fromText(
        'HELLO',
        style: const TextStyle(fontSize: 120, fontWeight: FontWeight.bold),
        step: 3, // sample every 3rd pixel
        maxPoints: 900,
      );
    });

    final particles = [
      for (final point in ParticleShapeSampler.centered(points, canvasSize))
        CircularParticle(
          radius: 1.4,
          color: Colors.white,
          velocity: Offset.zero,
          startPosition: point, // stays exactly here
        ),
    ];
    expect(particles, isNotEmpty);
    await _run(tester, Particles(particles: particles), seconds: 0.5);
  });

  testWidgets('recipe: hearts, stars and emoji', (tester) async {
    await _run(
      tester,
      Particles(particles: [
        PathParticle(
          path: ParticlePaths.heart(
              radius: 9), // also star, polygon, sparkle, snowflake
          color: Colors.pinkAccent,
          velocity: const Offset(0, -50),
          rotationSpeed: 0.4,
        ),
        TextParticle(text: '🎉', fontSize: 28, velocity: const Offset(0, 60)),
      ]),
    );
  });

  test('burst patterns', () {
    final patterns = <BurstPattern>[
      const RadialBurst(minSpeed: 100, maxSpeed: 300),
      const ConeBurst(
          angle: -pi / 2, spread: pi / 4, minSpeed: 300, maxSpeed: 600),
      const DirectionalBurst(angle: 0, spreadVariance: 0.2),
      CustomBurst((index, total) => Offset(index * 10.0, -200)),
    ];
    for (final pattern in patterns) {
      expect(pattern.resolveVelocity(1, 10, rng).isFinite, isTrue);
    }
  });

  testWidgets('custom shapes: PlusParticle', (tester) async {
    await _run(
      tester,
      Particles(particles: [
        PlusParticle(color: Colors.white, velocity: const Offset(10, 0)),
        PlusParticle(color: Colors.white, velocity: Offset.zero, lifetime: 1),
      ]),
    );
  });

  testWidgets('accessibility: paused from the reduce-motion setting',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Builder(
          builder: (context) => ParticleEffect.snow(
              paused: MediaQuery.disableAnimationsOf(context)),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  test('reference tables state the real defaults', () {
    const style = ConnectionStyle();
    expect(style.maxDistance, 110);
    expect(style.strokeWidth, 1.2);
    expect(style.distanceFade, isTrue);

    const physics = ParticlePhysics();
    expect(physics.gravityScale, 9.8);
    expect(physics.wind, Offset.zero);
    expect(physics.drag, 0);
    expect(physics.turbulence, 0);
    expect(physics.turbulenceScale, 140);
    expect(physics.steering, 0);
    expect(physics.attractors, isEmpty);
    expect(physics.maxSpeed, isNull);

    const interaction = ParticleInteraction();
    expect(interaction.awayRadius, 100);
    expect(interaction.onTapAnimation, isTrue);
    expect(
        interaction.awayAnimationDuration, const Duration(milliseconds: 600));
    expect(interaction.awayAnimationCurve, Curves.easeIn);
    expect(interaction.enableHover, isFalse);
    // The cursor reaches as far as a tap unless told otherwise.
    expect(interaction.hoverRadius, interaction.awayRadius);
    expect(const ParticleInteraction(hoverRadius: 40).hoverRadius, 40);

    final burst = BurstEmitter(
      particleCount: 1,
      particleFactory: (i, t) => CircularParticle(
          radius: 1, color: Colors.white, velocity: Offset.zero),
    );
    expect(burst.pattern, isA<RadialBurst>());
    expect(burst.initialDelay, Duration.zero);
    expect(burst.repeatCount, 1);
    expect(burst.repeatInterval, Duration.zero);
    expect(burst.positionRadius, 0);
    expect(burst.enableTrails, isFalse);
    expect(burst.maxPoolSize, 500);
    expect(burst.position(const Size(200, 100)), const Offset(100, 50));

    const emitter = Emitter(startPosition: Offset.zero);
    expect(emitter.startPositionRadius, 0);
    expect(emitter.clusterSize, 1);
    expect(emitter.delay, Duration.zero);
    expect(emitter.recycles, isFalse);

    final particle =
        CircularParticle(radius: 1, color: Colors.white, velocity: Offset.zero);
    expect(particle.rotationSpeed, 0);
    expect(particle.lifetime, isNull);
    expect(particle.startScale, 1);
    expect(particle.startOpacity, 1);
    expect(particle.colorCurve, Curves.linear);
    expect(particle.trailEnabled, isFalse);
    expect(particle.trailLength, 10);
    expect(particle.trailFade, isTrue);
    expect(particle.trailWidth, 3);

    const particles = Particles(particles: []);
    expect(particles.boundType, BoundType.none);
    expect(particles.connectDots, isFalse);
    expect(particles.paused, isFalse);
    expect(particles.timeScale, 1);
    expect(particles.clipBehavior, Clip.none);

    const effect = ParticleEffect.confetti();
    expect(effect.speed, 1);
    expect(effect.scale, 1);
    expect(effect.autoPlay, isTrue);
    expect(effect.style, ConfettiStyle.cannons);
  });
}
