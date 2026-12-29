# particles_flutter examples

Everything below uses one import:

```dart
import 'package:particles_flutter/particles_flutter.dart';
```

## A complete app: snow + a confetti button

Copy this into `lib/main.dart` of a new Flutter project (after `flutter pub add particles_flutter`).

```dart
import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

void main() => runApp(const MinimalApp());

class MinimalApp extends StatelessWidget {
  const MinimalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: CelebrationScreen(),
    );
  }
}

class CelebrationScreen extends StatelessWidget {
  const CelebrationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // 1. Wrap any widget in a ready-made effect. The snow is drawn over the
    //    whole screen and never blocks a tap.
    return ParticleEffect.snow(
      child: Scaffold(
        backgroundColor: const Color(0xFF0B1026),
        body: Center(
          child: FilledButton(
            // 2. Confetti over the whole screen in one call: no widget, no
            //    controller, and it removes itself when the paper has
            //    landed.
            onPressed: () => showConfetti(context),
            child: const Text('Celebrate'),
          ),
        ),
      ),
    );
  }
}
```

## Confetti from anywhere

```dart
// Over the whole screen; removes itself when the last piece has gone.
showConfetti(context);

// Pop from the point that was tapped:
showConfetti(context, at: details.globalPosition);

// A shower from the top, in your own colors, cut into stars and hearts:
showConfetti(
  context,
  style: ConfettiStyle.rain,
  colors: const [Colors.amber, Colors.white],
  shapes: [ParticlePaths.star(radius: 7), ParticlePaths.heart(radius: 7)],
);

// Any other effect, for a while:
showParticleEffect(
  context,
  const ParticleEffect.fireworks(),
  duration: const Duration(seconds: 6),
);
```

## Every ready-made effect

Give an effect a `child` and it is drawn over that widget (or under it with `behind: true`). Without a child it fills its parent and draws only the particles — put it in a `Stack` inside `Positioned.fill`, over whatever background you like.

```dart
const ParticleEffect.snow(child: MyPage())       // snow over a whole page
const ParticleEffect.snow(wind: 40)              // blown to the right
const ParticleEffect.rain(wind: -140)            // slanted to the left
const ParticleEffect.petals()                    // cherry blossom; other colors = autumn leaves
const ParticleEffect.starfield()
const ParticleEffect.shootingStars()             // layer it over a starfield
const ParticleEffect.fireflies()
const ParticleEffect.sparkles()
const ParticleEffect.bubbles()
const ParticleEffect.embers()
const ParticleEffect.fire()                      // flames along the bottom edge
const ParticleEffect.smoke()                     // rising from the bottom edge
const ParticleEffect.smoke(origin: Alignment(0, 0.8)) // ...or a plume from one spot
const ParticleEffect.bokeh()                     // soft out-of-focus lights
const ParticleEffect.warp()                      // stars streaking past
const ParticleEffect.warp(speed: 4)              // hyperspace
const ParticleEffect.hearts()                    // a rising stream of hearts
const ParticleEffect.network()                   // connected dots, reacts to the pointer
const ParticleEffect.network(interactive: false) // ...or purely decorative
const ParticleEffect.network(connectPointer: true) // lines from the cursor to the dots near it
const ParticleEffect.swarm()                     // a flock that parts around the pointer
const ParticleEffect.text(text: 'HELLO')         // a word written in particles
const ParticleEffect.shape(icon: Icons.favorite) // an icon...
const ParticleEffect.shape(image: AssetImage('assets/logo.png')) // ...or an image
const ParticleEffect.trail(child: MyPage())      // sparkles behind the pointer
const ParticleEffect.fireworks()                 // a show that runs itself, on rockets
const ParticleEffect.confetti()                  // fires once when it appears
const ParticleEffect.confetti(style: ConfettiStyle.burst)
const ParticleEffect.confetti(style: ConfettiStyle.rain)
const ParticleEffect.emoji(emojis: ['❤️', '💖', '✨'], rising: true)
const ParticleEffect.images(images: [AssetImage('assets/leaf.png')])

// Shared options:
const ParticleEffect.snow(
  count: 200,                        // how many particles
  colors: [Colors.white, Colors.cyan],
  speed: 0.5,                        // half speed
  scale: 1.5,                        // bigger particles
  paused: false,
  seed: 42,                          // same result every run (golden tests)
)
```

## Hearts when a button is tapped

```dart
final likes = BurstEmitterController(); // keep it in a State field

ParticleEffect.hearts(
  controller: likes, // pops on demand instead of a steady stream
  child: IconButton(
    icon: const Icon(Icons.favorite),
    onPressed: likes.trigger,
  ),
)
```

`ParticleEffect.emoji(emojis: ['👍', '🔥'], controller: reactions)` does the same with emoji.

## Fireworks where the user taps

```dart
final shells = BurstEmitterController();

GestureDetector(
  behavior: HitTestBehavior.opaque, // particles let taps through
  onTapDown: (details) => shells.trigger(at: details.localPosition),
  // autoPlay keeps the show running between taps.
  child: ParticleEffect.fireworks(controller: shells, autoPlay: true),
)
```

## Your own particles

`Particles` animates any list of particles. Velocities are pixels per second.

```dart
final rng = Random();

Particles(
  boundType: BoundType.wrapAround, // leave one edge, re-enter the other
  particles: List.generate(
    120,
    (_) => CircularParticle(
      radius: rng.nextDouble() * 2 + 0.5,
      color: Colors.white70,
      velocity: Offset(
        (rng.nextDouble() - 0.5) * 40,
        (rng.nextDouble() - 0.5) * 40,
      ),
    ),
  ),
)
```

## A burst of sparks at the tap point

```dart
final sparks = BurstEmitterController();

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
          lifetime: 1.2,         // burst particles need a lifetime
          endScale: 0,
          endOpacity: 0,
        ),
      ),
    ],
  ),
)
```

## Particles with a lifetime: color, scale, fade, trail, glow

```dart
CircularParticle(
  radius: 4,
  color: Colors.white,
  velocity: const Offset(0, -60),
  lifetime: 2.5,
  colorGradient: const [Colors.white, Colors.amber, Colors.deepOrange],
  endScale: 0.2,
  startOpacity: 0, // both ends at 0 = fade in, peak, fade out
  endOpacity: 0,
  trailEnabled: true,
  trailLength: 8,
  glowSigma: 3,
)
```

## Physics

```dart
Particles(
  particles: particles,
  particlePhysics: const ParticlePhysics(
    gravityScale: 30,       // px/s², down
    wind: Offset(12, 0),    // px/s², sideways
    drag: 0.5,              // air resistance
    turbulence: 25,         // swirl
    steering: 0.8,          // drift back to each particle's own velocity
    maxSpeed: 200,          // px/s
  ),
)
```

## Text made of particles

```dart
// Ready-made: flies in, parts around the pointer, morphs when `text` changes.
ParticleEffect.text(text: word)
```

In a scene of your own, sample the points and let a spring pull each particle to one:

```dart
final points = await ParticleShapeSampler.fromText(
  'HELLO',
  style: const TextStyle(fontSize: 120, fontWeight: FontWeight.bold),
  step: 3,
  maxPoints: 900,
);

Particles(
  particlePhysics: const ParticlePhysics(gravityScale: 0, spring: 40),
  particles: [
    for (final point in ParticleShapeSampler.centered(points, canvasSize))
      CircularParticle(
        radius: 1.4,
        color: Colors.white,
        velocity: Offset.zero,
        target: point, // assign another later and it morphs
      ),
  ],
)
```

## Particles that follow the pointer

```dart
Particles(
  boundType: BoundType.wrapAround,
  interaction: const ParticleInteraction(
    mode: PointerMode.attract, // or swirl; the default repels
    enableHover: true,
    connectPointer: true,      // lines from the pointer to the particles near it
  ),
  particles: particles,
)
```

## A flock

```dart
final flock = Flock(worldSize: canvasSize);

Particles(
  boundType: BoundType.wrapAround,
  onTick: flock.update,
  particles: [
    for (var i = 0; i < 200; i++)
      TriangularParticle(
        width: 7,
        height: 11,
        color: Colors.white,
        velocity: Offset.fromDirection(rng.nextDouble() * 2 * pi, 100),
        alignToVelocity: true,
      ),
  ],
)
```

## Balls that bounce and come to rest

```dart
Particles(
  boundType: BoundType.bounce,
  restitution: 0.7,
  particlePhysics: const ParticlePhysics(gravityScale: 900),
  particles: balls,
)
```

## More

- The [live demo](https://particles-flutter.vercel.app) and its source in [`example/lib`](https://github.com/rajajain08/particles_flutter/tree/master/particles_flutter/example/lib): the effects running in a browser, next to the code that makes them.
- The [README](https://pub.dev/packages/particles_flutter) has the full parameter reference.
