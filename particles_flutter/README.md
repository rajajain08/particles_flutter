<div align="center">

# particles_flutter

**Particle effects for Flutter.**
Confetti, snow, fireworks, fire, floating hearts, sparkles, rain, falling petals, starfields, shooting stars, fireflies, bubbles, embers and animated particle backgrounds in one line — with a fast, fully customisable particle system underneath for when you want to build your own.

[![pub package](https://img.shields.io/pub/v/particles_flutter.svg)](https://pub.dev/packages/particles_flutter)
[![pub points](https://img.shields.io/pub/points/particles_flutter)](https://pub.dev/packages/particles_flutter/score)
[![likes](https://img.shields.io/pub/likes/particles_flutter)](https://pub.dev/packages/particles_flutter)
[![License: BSD-2-Clause](https://img.shields.io/badge/license-BSD--2--Clause-blue.svg)](https://github.com/rajajain08/particles_flutter/blob/master/particles_flutter/LICENSE)
[![Live demo](https://img.shields.io/badge/live%20demo-particles--flutter.vercel.app-0B0C14)](https://particles-flutter.vercel.app)

[**Live demo**](https://particles-flutter.vercel.app) · [API reference](https://pub.dev/documentation/particles_flutter/latest/) · [Examples](https://pub.dev/packages/particles_flutter/example) · [Changelog](https://pub.dev/packages/particles_flutter/changelog)

<img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/hero.gif" alt="Confetti, snow, fireworks, a particle network, fireflies and rain made with particles_flutter" width="840"/>

</div>

```dart
import 'package:particles_flutter/particles_flutter.dart';

// Confetti over the whole screen, from anywhere in your app:
showConfetti(context);

// Snow over any widget:
ParticleEffect.snow(child: MyPage())
```

- **One line per effect.** Sixteen ready-made effects on `ParticleEffect`: snow, rain, confetti, fireworks, fire, hearts, sparkles, petals, starfield, shooting stars, fireflies, bubbles, embers, network, emoji and your own images.
- **Nothing to wire up.** `showConfetti(context)` fires over the whole screen and removes itself. `ParticleEffect.snow(child: ...)` wraps any widget. Effects draw no background and leave taps to the widgets around them.
- **A real engine underneath.** `Particles` animates any list of particles: nine built-in shapes, color/scale/opacity over lifetime, trails, glow, gravity, wind, drag, turbulence, attractors, emitters, bursts, tap and hover interaction, and particles arranged into text or images.
- **Fast.** 20,000 particles in under 2 ms a frame, and 5,000 pieces of confetti in 1 ms — ten times less than the `confetti` package needs: circles, glows, rectangles and confetti are drawn in one GPU batch. [Benchmarks against nine other packages](#compared-with-other-packages) are in the repo for you to run.
- **Runs everywhere Flutter does.** iOS, Android, web (WASM-ready), macOS, Windows, Linux. No dependencies besides Flutter.

**Use it for** a celebration when an order goes through (confetti, fireworks) · a snowfall or Christmas theme · an animated particle background for a login or landing page · floating hearts and emoji reactions on a like button · sparkles on a reward · rain, petals or autumn leaves on a weather or seasonal screen · any particle animation of your own.

## Contents

- [Install](#install)
- [Ready-made effects](#ready-made-effects)
  - [Confetti in one line](#confetti-in-one-line) · [Confetti in your own layout](#confetti-in-your-own-layout) · [Hearts and emoji reactions on tap](#hearts-and-emoji-reactions-on-tap) · [Fireworks where the user taps](#fireworks-where-the-user-taps)
- [Build your own](#build-your-own)
- [Recipes](#recipes)
- [Reference](#reference)
  - [Particles](#particles) · [Shapes](#shapes) · [Every particle](#every-particle) · [Bounds](#bounds) · [Physics](#physics) · [Emitter](#emitter) · [BurstEmitter](#burstemitter) · [Overlay functions](#overlay-functions) · [Interaction](#interaction) · [Shape sampler](#shape-sampler) · [Custom shapes](#custom-shapes)
- [Performance](#performance) · [Compared with other packages](#compared-with-other-packages)
- [Accessibility](#accessibility)
- [Testing](#testing)
- [FAQ](#faq)
- [Coming from the `confetti` package](#coming-from-the-confetti-package)
- [Upgrading](#upgrading)
- [For AI coding assistants](#for-ai-coding-assistants)

## Install

```sh
flutter pub add particles_flutter
```

```dart
import 'package:particles_flutter/particles_flutter.dart';
```

Requires Flutter 3.27 or newer (Dart 3.6+). The package imports neither Material nor Cupertino, so it behaves the same in an app built on `package:flutter/material.dart` and in one that has moved to the standalone `material_ui` package of Flutter 3.50. (The samples below use Material only for colors and buttons.)

## Ready-made effects

Every effect is a `const` constructor on `ParticleEffect`. Wrap a widget with it and the effect is drawn over that widget, at its size, and every tap still reaches the widget:

```dart
const ParticleEffect.snow(
  child: Scaffold(
    backgroundColor: Color(0xFF0B1026),
    body: Center(child: Text('Let it snow')),
  ),
)
```

`behind: true` draws the effect under the child instead — for backgrounds such as a starfield (the child must then leave its own background transparent). Without a `child` the effect fills its parent and paints only the particles, so it can be a layer in a `Stack`:

```dart
Stack(
  children: [
    const Positioned.fill(child: ColoredBox(color: Color(0xFF0B1026))),
    const Positioned.fill(child: ParticleEffect.starfield()),
    const Center(child: Text('Hello')),
  ],
)
```

| | Effect | Code |
|---|---|---|
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/snow.gif" width="180" alt="Snow"/> | **Snow** — flakes with depth; `wind` blows them sideways | `const ParticleEffect.snow()` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/confetti.gif" width="180" alt="Confetti"/> | **Confetti** — tumbling paper from two cannons, or a pop with `style: ConfettiStyle.burst` | `ParticleEffect.confetti(controller: c)` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/fireworks.gif" width="180" alt="Fireworks"/> | **Fireworks** — a show that runs itself; launch shells on tap | `const ParticleEffect.fireworks()` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/hearts.gif" width="180" alt="Floating hearts"/> | **Hearts** — a rising stream, or a pop of hearts on every like | `ParticleEffect.hearts(controller: c)` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/sparkles.gif" width="180" alt="Sparkles"/> | **Sparkles** — four-pointed glints that twinkle in and out | `const ParticleEffect.sparkles()` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/petals.gif" width="180" alt="Falling petals"/> | **Petals** — cherry blossom tumbling on the breeze; autumn leaves with other `colors` | `const ParticleEffect.petals()` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/rain.gif" width="180" alt="Rain"/> | **Rain** — streaks; `wind` slants them | `const ParticleEffect.rain(wind: -140)` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/starfield.gif" width="180" alt="Starfield"/> | **Starfield** — twinkling, slowly drifting stars | `const ParticleEffect.starfield()` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/shooting_stars.gif" width="180" alt="Shooting stars"/> | **Shooting stars** — every few seconds a streak crosses the sky; layer it over a starfield | `const ParticleEffect.shootingStars()` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/fireflies.gif" width="180" alt="Fireflies"/> | **Fireflies** — glowing wanderers that pulse in and out | `const ParticleEffect.fireflies()` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/bubbles.gif" width="180" alt="Bubbles"/> | **Bubbles** — outlined rings rising | `const ParticleEffect.bubbles()` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/fire.gif" width="180" alt="Fire"/> | **Fire** — flames licking up from the bottom edge, white-hot where they overlap | `const ParticleEffect.fire()` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/embers.gif" width="180" alt="Embers"/> | **Embers** — sparks rising off a fire, cooling as they fade | `const ParticleEffect.embers()` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/network.gif" width="180" alt="Particle network"/> | **Network** — drifting dots joined by lines (the particles.js look); the pointer pushes them | `const ParticleEffect.network()` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/emoji.gif" width="180" alt="Floating emoji"/> | **Emoji** — any glyphs, falling or `rising`; or popped on demand as reactions | `const ParticleEffect.emoji(emojis: ['❤️', '✨'], rising: true)` |
| | **Images** — your own PNGs drifting down or up: leaves, coins, a logo | `const ParticleEffect.images(images: [AssetImage('assets/leaf.png')])` |

Options shared by every effect:

| Option | Type | Default | What it does |
|---|---|---|---|
| `child` | `Widget?` | `null` | A widget to decorate. The effect takes its size and is drawn over it. |
| `behind` | `bool` | `false` | Draw the effect under the `child` instead of over it. |
| `count` | `int?` | by size | Number of particles. For confetti: pieces per volley. For fireworks: sparks per shell. |
| `colors` | `List<Color>?` | per effect | Palette to pick from. |
| `speed` | `double` | `1` | Time multiplier. `0.5` is half speed. |
| `scale` | `double` | `1` | Particle size multiplier. |
| `paused` | `bool` | `false` | Freezes the effect; it stops scheduling frames. |
| `seed` | `int?` | `null` | Makes the effect identical on every run (golden tests). |
| `width`, `height` | `double?` | fill parent | Fixed size instead of filling the parent (ignored with a `child`). |

Effect-specific options: `wind` (snow, rain, petals) · `controller`, `autoPlay`, `onComplete` (confetti, fireworks, hearts, emoji) · `popCount` (hearts, emoji) · `style`, `origin`, `shapes` (confetti) · `interactive`, `lineColor`, `connectDistance` (network) · `emojis`, `textStyle` (emoji) · `images`, `imageSize` (images) · `rising` (emoji, images). `emoji` and `images` have no `colors`.

Options can change while an effect runs. Give `snow` a new `count`, `colors` or `wind` — from a slider, a theme switch, the weather — and it adapts where it is: flakes keep their places, confetti in the air keeps flying, a fireworks show keeps its beat. Nothing replays; only the effects that stream from an edge (fire, embers, a stream of hearts) start their stream again.

### Confetti in one line

```dart
FilledButton(
  onPressed: () => showConfetti(context),
  child: const Text('Place order'),
)
```

`showConfetti` plays over the whole screen, above every route and dialog, never blocks a touch and removes itself when the last piece has gone. There is no widget to add and no controller to keep. It needs a `context` below your `MaterialApp` (any widget's own context will do) and can be called from anywhere, `initState` included.

```dart
// Pop from the point that was tapped instead of the corners:
GestureDetector(
  onTapDown: (details) => showConfetti(context, at: details.globalPosition),
  child: const Text('Tap me'),
)

// Options, and knowing when it is over:
final handle = showConfetti(
  context,
  count: 200,
  colors: const [Colors.amber, Colors.white],
  shapes: [ParticlePaths.star(radius: 7), ParticlePaths.heart(radius: 7)],
);
await handle.done;

// A shower from the top of the screen instead of cannons:
showConfetti(context, style: ConfettiStyle.rain);
```

<img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/confetti_shapes.gif" width="360" alt="Confetti cut into stars, hearts and triangles"/>

Any other effect can be played the same way with `showParticleEffect`, which fades it out after a `duration`:

```dart
showParticleEffect(
  context,
  const ParticleEffect.fireworks(),
  duration: const Duration(seconds: 6),
);
```

### Confetti in your own layout

When the confetti should stay inside one part of the screen, put the effect there and fire it with a controller:

```dart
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
```

Without a controller the confetti fires once as soon as the widget appears — handy on a success screen: `const ParticleEffect.confetti()`. With one it waits for `trigger()` (pass `autoPlay: true` as well to get both). `onComplete` is called when the last piece of a volley has gone, and `controller.clear()` removes whatever is on screen at once.

| `ConfettiStyle` | What it does |
|---|---|
| `cannons` (default) | Two cannons in the bottom corners fire up and across. |
| `burst` | One pop in every direction from `origin` (an `Alignment`), or from `controller.trigger(at: point)`. |
| `rain` | A shower drifting down from above the top edge for about three seconds. |

### Hearts and emoji reactions on tap

```dart
final likes = BurstEmitterController();

ParticleEffect.hearts(
  controller: likes, // pops on demand instead of a steady stream
  child: IconButton(
    icon: const Icon(Icons.favorite),
    onPressed: likes.trigger, // a few hearts float up and fade
  ),
)
```

`ParticleEffect.emoji(emojis: ['👍', '🔥'], controller: reactions)` does the same with any emoji. `trigger(at: point)` pops at a point of the effect's own area; `popCount` sets how many per pop.

### Fireworks where the user taps

```dart
final shells = BurstEmitterController();

GestureDetector(
  behavior: HitTestBehavior.opaque, // particles let taps through
  onTapDown: (details) => shells.trigger(at: details.localPosition),
  // autoPlay keeps the show running between taps.
  child: ParticleEffect.fireworks(controller: shells, autoPlay: true),
)
```

The particle canvas never claims pointer events itself, so a `GestureDetector` or `Listener` wrapped around it needs `behavior: HitTestBehavior.opaque` to receive taps on empty space.

## Build your own

`Particles` is the engine. Give it a list of particles; it moves, ages, fades and paints them.

```dart
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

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
```

Four things to know:

1. **Units are pixels and seconds.** `velocity` is px/s, `lifetime` is seconds, `rotationSpeed` is radians/s, gravity is px/s².
2. **The particle list is read once**, when the widget is first laid out. Building the list (and any burst emitters) inline in `build` is fine — a parent rebuild never restarts the scene. To show a *different* set of particles, give `Particles` a new `key`. Replacing elements of the same list in place is picked up on the next frame. Everything else (physics, bounds, emitter position, connection style, `paused`, `timeScale`) is read live.
3. **It fills its parent** unless you pass `width` and `height`. Give it bounded constraints (`Positioned.fill`, `SizedBox`, `Expanded`).
4. **Taps pass through it.** The canvas never takes pointer events, so it can sit on top of your UI. Only `interaction` listens to the pointer.

## Recipes

### Sparks where the user taps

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

### Particle network background

```dart
// Ready-made:
const ParticleEffect.network()

// By hand:
Particles(
  boundType: BoundType.bounce,
  connectDots: true,
  connectionStyle: const ConnectionStyle(
    maxDistance: 130,
    color: Colors.white24,
    strokeWidth: 1,
  ),
  interaction: const ParticleInteraction(
    awayRadius: 140,   // a tap pushes dots this far
    enableHover: true, // so does the mouse cursor
    hoverRadius: 90,
  ),
  particles: List.generate(
    80,
    (_) => CircularParticle(
      radius: 2,
      color: Colors.white70,
      velocity: Offset(rng.nextDouble() * 50 - 25, rng.nextDouble() * 50 - 25),
    ),
  ),
)
```

### Fading, shrinking, color-shifting particles

```dart
CircularParticle(
  radius: 4,
  color: Colors.white,
  velocity: const Offset(0, -60),
  lifetime: 2.5,                                 // seconds
  colorGradient: const [Colors.white, Colors.amber, Colors.deepOrange],
  endScale: 0.2,                                 // shrink to 20%
  startOpacity: 0,                               // both ends at 0 =
  endOpacity: 0,                                 // fade in, peak, fade out
  trailEnabled: true,
  trailLength: 8,
  glowSigma: 3,
)
```

### A fountain

```dart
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
      velocity: Offset(rng.nextDouble() * 120 - 60, -520 - rng.nextDouble() * 120),
    ),
  ),
)
```

### Particles that follow the finger

```dart
Offset pointer = Offset.zero;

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
          strength: 2400,          // negative repels
          radius: 260,
        ),
      ],
    ),
    particles: dots,
  ),
)
```

### Text made of particles

```dart
final points = await ParticleShapeSampler.fromText(
  'HELLO',
  style: const TextStyle(fontSize: 120, fontWeight: FontWeight.bold),
  step: 3,         // sample every 3rd pixel
  maxPoints: 900,
);

final particles = [
  for (final point in ParticleShapeSampler.centered(points, canvasSize))
    CircularParticle(
      radius: 1.4,
      color: Colors.white,
      velocity: Offset.zero,
      startPosition: point, // stays exactly here
    ),
];
```

`fromIcon(Icons.favorite)` and `fromImage(uiImage)` work the same way.

### Hearts, stars and other shapes

```dart
PathParticle(
  path: ParticlePaths.heart(radius: 9), // also star, polygon, sparkle, snowflake
  color: Colors.pinkAccent,
  velocity: const Offset(0, -50),
  rotationSpeed: 0.4,
)

TextParticle(text: '🎉', fontSize: 28, velocity: const Offset(0, 60))
```

The [live demo](https://particles-flutter.vercel.app) runs the effects in your browser, next to the code that makes them.

## Reference

Full API docs with examples: [pub.dev/documentation/particles_flutter](https://pub.dev/documentation/particles_flutter/latest/).

### Particles

| Parameter | Type | Default | What it does |
|---|---|---|---|
| `particles` | `List<Particle>` | required | The particles to animate. `const []` for burst-only scenes. |
| `width`, `height` | `double?` | fill parent | Canvas size in logical pixels. |
| `boundType` | `BoundType` | `none` | What happens at the edges. See [Bounds](#bounds). |
| `particlePhysics` | `ParticlePhysics?` | `null` | Gravity, wind, drag, turbulence, attractors. |
| `particleEmitter` | `Emitter?` | `null` | Release particles from a point/region over time. |
| `burstEmitters` | `List<BurstEmitter>` | `[]` | Explosions, alongside the main list. |
| `connectDots` | `bool` | `false` | Draw lines between nearby particles. |
| `connectionStyle` | `ConnectionStyle` | 110 px, 1.2 wide, fading | `maxDistance`, `color`, `strokeWidth`, `distanceFade`. |
| `interaction` | `ParticleInteraction?` | `null` | Tap and hover push particles away. |
| `onParticleExpired` | `void Function(Particle)?` | `null` | Called when a lifetime ends, before respawn. |
| `onBurstsComplete` | `VoidCallback?` | `null` | Called each time the burst emitters have finished: last particle gone, nothing queued. |
| `onTick` | `void Function(List<Particle>, double)?` | `null` | Called every frame after the particles have moved: your own forces and rules. |
| `simulateWhenHidden` | `bool` | `false` | Keep simulating while the widget is not painted (scrolled away, offstage). By default it stops and costs nothing. |
| `paused` | `bool` | `false` | Freeze; no frames are scheduled while paused. |
| `timeScale` | `double` | `1` | Speed multiplier for the whole simulation. |
| `clipBehavior` | `Clip` | `Clip.none` | Clip particles to the canvas. |
| `batched` | `bool` | `true` | Draw long runs of plain circles (and their glows), rectangles and confetti from a sprite sheet in one call. `Particles.batchingEnabled = false` turns it off app-wide, presets included. |
| `blendMode` | `BlendMode` | `srcOver` | How particles blend with each other. `BlendMode.plus` adds their light up: fire, sparks, neon. |
| `random` | `Random?` | `null` | Seeded source of randomness for reproducible scenes. |

### Shapes

| Class | Required | Extras |
|---|---|---|
| `CircularParticle` | `radius` | `glowSigma` (halo), `strokeWidth` (ring); `CircularParticle.soft(radius:, softness:)` is an edgeless puff for fire, smoke and fog |
| `RectangularParticle` | `width`, `height` | |
| `RoundRectangularParticle` | `width`, `height`, `cornerRadius` | |
| `TriangularParticle` | `width`, `height` | |
| `OvoidalParticle` | `width`, `height` | |
| `ImageParticle` | `particleImage` (`ui.Image`), `width`, `height` | `filterQuality`; `ImageParticle.ratio(sizeRatio:)`; `await ImageParticle.loadImage(AssetImage(...))` gets the image |
| `PathParticle` | `path` (centered on the origin) | `strokeWidth`; paths from `ParticlePaths.star/heart/petal/polygon/sparkle/snowflake` |
| `TextParticle` | `text` | `fontSize`, `style` — great for emoji |
| `ConfettiParticle` | `width`, `height` | `flipSpeed`, `flipPhase`, `cornerRadius`; `ConfettiParticle.shape(path:)` tumbles any path |

All of them also require `color` and `velocity` (`TextParticle`: only `velocity`).

### Every particle

| Parameter | Type | Default | What it does |
|---|---|---|---|
| `color` | `Color` | required | Base color. |
| `velocity` | `Offset` | required | Initial velocity, px/s. `+x` right, `+y` down. |
| `rotationSpeed` | `double` | `0` | Radians per second. |
| `alignToVelocity` | `bool` | `false` | Keep turning to face the direction of travel (rain, comets, arrows, birds). |
| `target` | `Offset?` | `null` | A point the particle is drawn to by `ParticlePhysics.spring`. Assignable at any time. |
| `startPosition` | `Offset?` | random | Exact spawn point. |
| `lifetime` | `double?` | `null` (forever) | Seconds until it expires and respawns. |
| `endColor` | `Color?` | — | Fade to this color over the lifetime. |
| `colorGradient` | `List<Color>?` | — | Move through these colors (wins over `endColor`). |
| `startScale`, `endScale` | `double`, `double?` | `1`, — | Scale over the lifetime. |
| `startOpacity`, `endOpacity` | `double`, `double?` | `1`, — | Opacity over the lifetime. Both `0` = fade in then out. |
| `colorCurve`, `scaleCurve`, `opacityCurve` | `Curve` | `Curves.linear` | Easing of each animation. |
| `trailEnabled` | `bool` | `false` | Draw a motion trail. |
| `trailLength` | `int` | `10` | Past positions in the trail. |
| `trailFade` | `bool` | `true` | Trail fades and tapers. |
| `trailWidth` | `double` | `3` | Trail width at the particle. |

Lifetime animations need a `lifetime`. Live state is readable and writable on every particle: `position`, `currentVelocity`, `rotation`, `age`.

### Bounds

| `BoundType` | Behaviour |
|---|---|
| `none` | Particles leave the canvas (default). A recycling emitter sends them back. |
| `wrapAround` | Leave one edge, re-enter from the opposite one. |
| `bounce` | Bounce off the edges. |

`BoundType.None`, `.WrapAround` and `.Bounce` are the same values under their original names.

### Physics

`ParticlePhysics` goes on `Particles.particlePhysics` or `BurstEmitter.physics`.

| Parameter | Type | Default | What it does |
|---|---|---|---|
| `gravityScale` | `double` | `9.8` | Downward acceleration, px/s². Negative rises. |
| `wind` | `Offset` | `Offset.zero` | Constant acceleration, px/s². |
| `drag` | `double` | `0` | Air resistance; `1`–`3` for confetti and sparks. |
| `turbulence` | `double` | `0` | Strength of a drifting swirl field, px/s². |
| `turbulenceScale` | `double` | `140` | Size of the swirls in px. |
| `steering` | `double` | `0` | Pull back toward each particle's own initial velocity. |
| `spring` | `double` | `0` | Stiffness of a spring that pulls each particle to its `target`: shapes made of particles, morphing. |
| `springDamping` | `double` | `1` | `1` arrives without overshooting; lower values wobble first. |
| `attractors` | `List<Attractor>` | `[]` | Points that pull (`strength > 0`) or push (`< 0`) within a `radius`. |
| `maxSpeed` | `double?` | `null` | Speed cap, px/s. |

`ParticlePhysics` is read every frame, so rebuilding `Particles` with new values animates the forces.

### Emitter

Releases the main `particles` list over time instead of scattering it.

| Parameter | Type | Default | What it does |
|---|---|---|---|
| `startPosition` | `Offset` | required | Emission point (`Emitter(...)`). |
| `startPositionRadius` | `double` | `0` | Scatter around the point. |
| `area` | `Rect Function(Size)` | required | Emission rectangle from the canvas size (`Emitter.area(...)`). |
| `clusterSize` | `int` | `1` | Particles released together. |
| `delay` | `Duration` | `0` | Time between clusters. |
| `recycles` | `bool` | `false` | Send expired / escaped particles back to the emitter. |

### BurstEmitter

Fires `particleCount` particles at once. Without a `controller` it fires on its own schedule; with one it fires only on `controller.trigger()`.

| Parameter | Type | Default | What it does |
|---|---|---|---|
| `particleCount` | `int` | required | Particles per burst. |
| `particleFactory` | `Particle Function(int index, int total)` | required | Builds each pooled particle. Give it a `lifetime`. |
| `position` | `Offset Function(Size)?` | canvas center | Origin, evaluated per burst. |
| `area` | `Rect Function(Size)?` | `null` | Spawn every particle at its own random point of this rectangle instead of at `position`. |
| `pattern` | `BurstPattern` | `RadialBurst()` | `RadialBurst`, `ConeBurst`, `DirectionalBurst`, `CustomBurst`. |
| `controller` | `BurstEmitterController?` | `null` | Manual firing: `trigger()`, `trigger(at: point)`, `clear()`, `stop()`, `reset()`. |
| `initialDelay` | `Duration` | `0` | Before the first automatic burst. |
| `repeatCount` | `int` | `1` | Automatic bursts in total. `0` = forever. |
| `repeatInterval` | `Duration` | `0` | Between automatic bursts. |
| `positionRadius` | `double` | `0` | Scatter around the origin. |
| `physics` | `ParticlePhysics?` | `null` | Forces for this emitter's particles. |
| `enableTrails` | `bool` | `false` | Allow trails on its particles. |
| `maxPoolSize` | `int` | `500` | Cap on pooled particles; oldest are reclaimed. |
| `onParticleExpired` | `void Function(Particle)?` | `null` | Called when one of its particles burns out: set off another burst there (a rocket that explodes). |

Angles are radians, clockwise from "right": `0` is right, `pi / 2` is down, `-pi / 2` is up.

```dart
const RadialBurst(minSpeed: 100, maxSpeed: 300)                       // every direction
const ConeBurst(angle: -pi / 2, spread: pi / 4, minSpeed: 300, maxSpeed: 600) // a cone
const DirectionalBurst(angle: 0, spreadVariance: 0.2)                 // a jet
CustomBurst((index, total) => Offset(index * 10.0, -200))             // anything
```

One controller can drive any number of emitters, and `Emitter.burst(...)` is a factory with the same arguments as `BurstEmitter(...)`. `emitter.isIdle` tells you whether an emitter has anything left to do.

### Overlay functions

| Function | What it does |
|---|---|
| `showConfetti(context, {at, style, count, colors, shapes, speed, scale, seed, rootOverlay})` | Confetti over the whole screen; removes itself when the volley is over. `at` is a global position. |
| `showParticleEffect(context, effect, {duration, fadeOutDuration, rootOverlay})` | Any `ParticleEffect` over the whole screen for `duration` (default 5 s), then a fade-out. A confetti volley stays until it has finished. |

Both return a `ParticleOverlayHandle`: `dismiss({fade})` ends the effect early, `done` is a future that completes when it is gone, `isActive` says whether it is still showing.

### Interaction

`ParticleInteraction` on `Particles.interaction` makes taps (and, with `enableHover`, the mouse cursor) push particles away.

| Parameter | Type | Default | What it does |
|---|---|---|---|
| `awayRadius` | `double` | `100` | Tap radius; particles inside are pushed to its edge. |
| `onTapAnimation` | `bool` | `true` | Glide away (true) or jump (false). |
| `awayAnimationDuration` | `Duration` | 600 ms | Length of the glide. |
| `awayAnimationCurve` | `Curve` | `Curves.easeIn` | Easing of the glide. |
| `enableHover` | `bool` | `false` | Mouse cursor pushes too. |
| `hoverRadius` | `double` | `awayRadius` | Cursor push radius. |

### Shape sampler

`ParticleShapeSampler.fromText`, `.fromIcon` and `.fromImage` return `Future<List<Offset>>`: points covering the opaque pixels. Options: `step` (sampling stride in px, default `4`), `maxPoints`, `alphaThreshold` (0–255, default `32`), `offset`, `random`. `ParticleShapeSampler.centered(points, size)` centers the points on a canvas.

### Custom shapes

Subclass `Particle` and draw around the origin — the canvas is already moved to the particle's position, rotated and scaled.

```dart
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
```

## Performance

A frame has 8.3 ms at 120 Hz and 16.7 ms at 60 Hz. This is what the engine takes of it, measured in profile mode with the [benchmark app](https://github.com/rajajain08/particles_flutter/tree/master/benchmarks) in this repository — Flutter 3.44, macOS, Apple M4 Pro, a 1280×800 window at 2x — from Flutter's own `FrameTiming`. **UI** is the Dart side (simulating the particles and recording the picture); **GPU** is rasterising it.

| Scene | Particles | UI ms | GPU ms | Frame rate |
|---|--:|--:|--:|--:|
| Drifting circles | 1,000 | 0.16 | 0.26 | 120 fps |
| | 5,000 | 0.36 | 0.30 | 120 fps |
| | 10,000 | 0.62 | 0.41 | 120 fps |
| | 20,000 | 1.22 | 0.63 | 120 fps |
| `ParticleEffect.snow` | 5,000 | 0.47 | 0.30 | 120 fps |
| Color, scale and fade over lifetime | 5,000 | 0.51 | 0.31 | 120 fps |
| Glowing particles (`glowSigma`) | 2,000 | 0.23 | 0.29 | 120 fps |
| Confetti (spinning, flipping paper) | 2,000 | 0.31 | 0.26 | 120 fps |
| | 5,000 | 0.62 | 0.34 | 120 fps |
| Connected network (`connectDots`) | 300 | 0.19 | 0.80 | 120 fps |
| | 1,000 | 0.76 | 6.72 | 120 fps |
| `ParticleEffect.fire` | 456 | 0.23 | 0.50 | 120 fps |

### Compared with other packages

The same scenes built with other particle packages from pub.dev, in the same run on the same machine. Total time per frame (UI + GPU) in milliseconds, lower is better; the fastest in each column is in bold. Everything kept up with the 120 Hz display except where a frame rate is given.

| Package | 20,000 circles | 5,000 snowflakes | 5,000 confetti | 1,000-dot network |
|---|--:|--:|--:|--:|
| **particles_flutter** 3.5.0 | **1.9** | 0.8 | 1.0 | **7.5** |
| flutter_floating_particles 2.0.0 | 3.3 | 1.0 | **0.9** | 27.0 (38 fps) |
| particle_field 1.0.0 | 3.0 | | | |
| simple_snowfall 2.0.0 | | **0.5** | | |
| atmospheric_particles 1.1.1 | 4.6 | 1.4 | | |
| particles_network 1.9.6 | 4.9 | | | 24.8 (41 fps) |
| snowfall_or_anythings 0.0.9 | | 4.1 | | |
| flutter_confetti 0.9.2 | | | 8.3 | |
| confetti 0.8.0 | | | 10.2 | |
| animated_background 2.0.0 | 13.1 (114 fps) | | | |

Read it with these in mind:

- A blank means the package is not made for that scene. Each package is set up the way its README recommends, and the number of particles on screen is checked by a test.
- The packages do not draw exactly the same thing. `flutter_floating_particles` confetti is squares that spin but do not flip; `simple_snowfall` flakes fall with a sway, where `ParticleEffect.snow` swirls every flake through a turbulence field; `particle_field` is a renderer, so the movement loop is the benchmark's own; `confetti` has no particle count, so the benchmark holds it by pausing and resuming emission.
- `particles_network` is measured at 1.9.6: its newer 1.9.7 needs Flutter 3.50 and says it draws lines much faster.
- Numbers depend on the machine and the Flutter version. Every setup, caveat and result is in [`benchmarks/`](https://github.com/rajajain08/particles_flutter/tree/master/benchmarks) ([all results](https://github.com/rajajain08/particles_flutter/blob/master/benchmarks/RESULTS.md)); run it yourself with `cd benchmarks && ./tool_run.sh` (macOS).

### Why it is fast

- **One draw call for thousands of particles.** A run of 32 or more plain circles (with or without a glow), rectangles and confetti pieces is stamped from a pre-rendered sprite sheet in a single call. With batching switched off (`batched: false`) the same 20,000 circles take 4.0 ms + 11.0 ms and drop to 90 fps, 2,000 glowing particles take 0.9 ms + 5.4 ms, and 5,000 pieces of confetti 2.2 ms + 2.5 ms.
- **No per-frame widget work.** The engine never rebuilds a widget per frame; it repaints inside its own `RepaintBoundary`, so the rest of your screen is not repainted either.
- **Nothing allocated per particle per frame** on the drawing side: shared paints, pooled burst particles, reused buffers. Connection lines are found with a spatial grid and drawn in a handful of batched calls.
- **It stops when it is not seen**: when its route is covered, when `TickerMode` is off, and while `paused`.

### Getting the most out of it

- Plain `CircularParticle`s, `RectangularParticle`s and `ConfettiParticle`s are the cheapest things to draw, by a wide margin: they are batched. Rings (`strokeWidth`), paths, text, images and subclasses are drawn one by one.
- A glow costs nothing extra inside a batch. Outside one (fewer than 32 batchable particles in a row) it is a blur per particle per frame.
- `connectDots` cost follows the number of *lines*, not particles. Keep `maxDistance` modest in dense scenes.
- Give burst particles a `lifetime` so their pool slots are reused.
- `flutter test tool/benchmark.dart` in the package measures the Dart side alone and needs no device.

## Accessibility

Particles are decorative and carry no semantics. To honour the platform's reduce-motion setting:

```dart
ParticleEffect.snow(paused: MediaQuery.disableAnimationsOf(context))

if (!MediaQuery.disableAnimationsOf(context)) showConfetti(context);
```

## Testing

Effects and `Particles` work under `flutter_test` with plain `tester.pump(duration)`; they leave no pending timers. For reproducible goldens pass `seed:` to a `ParticleEffect` or `random: Random(42)` to `Particles`. A single frame advances the simulation by at most 0.1 s, so pump several frames rather than one long one.

## FAQ

**How do I add confetti in Flutter?**
Call `showConfetti(context)` — for example in a button's `onPressed`. It plays over the whole screen and cleans up after itself. To keep the confetti inside one widget, use `ParticleEffect.confetti()` with a `BurstEmitterController`. See [Confetti in one line](#confetti-in-one-line).

**How do I add a snowfall effect in Flutter?**
Wrap your page: `ParticleEffect.snow(child: page)`. `wind` blows it sideways, `count` and `scale` make it heavier, `ParticleEffect.rain` and `ParticleEffect.petals` work the same way.

**How do I make an animated particle background in Flutter?**
`ParticleEffect.starfield(behind: true, child: content)` draws the effect under your content (which must not paint an opaque background of its own) — or put `const Positioned.fill(child: ParticleEffect.starfield())` first in a `Stack`. `network`, `fireflies`, `bubbles`, `sparkles` and `embers` make good backgrounds too.

**How do I show fireworks in Flutter?**
`const ParticleEffect.fireworks()` runs a show by itself; `showParticleEffect(context, const ParticleEffect.fireworks())` plays one over the whole screen for five seconds (or the `duration` you give it).

**How do I use my own image (a leaf, a coin, a logo) as the particle?**
`ParticleEffect.images(images: [AssetImage('assets/leaf.png')])` for a ready-made drift, or `await ImageParticle.loadImage(provider)` and build `ImageParticle`s yourself.

**How do I show floating hearts or emoji reactions when a button is tapped?**
`ParticleEffect.hearts(controller: likes, child: button)` and call `likes.trigger()` on each tap; `ParticleEffect.emoji(...)` takes the same arguments.

**How do I run code when the confetti has finished?**
`await showConfetti(context).done`, or pass `onComplete:` to `ParticleEffect.confetti`.

**Is there a particles.js-style network background for Flutter?**
`const ParticleEffect.network()`, or `Particles(connectDots: true, ...)` for full control.

**The particles don't show up.**
Check that the widget has a size: it fills its parent, so the parent must give it bounded constraints (wrap it in `Positioned.fill`, `SizedBox.expand` or `Expanded`). And check the colors against your background — the effects draw no background of their own.

**Will it block taps on my buttons?**
No. The canvas ignores pointer events. Only `interaction:` (and `ParticleEffect.network`, which uses it — pass `interactive: false`) listens for taps.

**How do I change the particles after the widget is built?**
The list is read once. Give `Particles` a new `key` to start over with a new list, or replace elements of the same list in place. Everything else — forces, bounds, the emitter's position, `paused`, `timeScale` — updates live on rebuild.

**Can I use emoji or text as particles?**
`ParticleEffect.emoji(emojis: ['🎉'])` for a ready-made effect; `TextParticle(text: '🎉')` in a scene of your own.

**How do I stop confetti that is already on screen?**
`controller.clear()` on the effect's `BurstEmitterController`, or `handle.dismiss()` on what `showConfetti` returned.

**Does it work on Flutter web?**
Yes. It is pure Dart on top of Flutter's canvas, and compiles to both JavaScript and WebAssembly. The [live demo](https://particles-flutter.vercel.app) is the example app built for the web.

## Coming from the `confetti` package

| `confetti` | `particles_flutter` |
|---|---|
| `ConfettiWidget` + `ConfettiController` + `controller.play()` | `showConfetti(context)` — or `ParticleEffect.confetti(controller: c)` + `c.trigger()` |
| `blastDirectionality: BlastDirectionality.explosive` | `style: ConfettiStyle.burst` |
| `blastDirection` | `ConfettiStyle.cannons` / `ConfettiStyle.rain`, or a `BurstEmitter` with `ConeBurst(angle: ...)` |
| `numberOfParticles`, `colors` | `count`, `colors` |
| `createParticlePath` | `shapes: [ParticlePaths.star(), ...]` or any `Path` |
| `controller.stop()` | `controller.clear()` |

## Upgrading

Code written for 3.2 compiles unchanged against 3.5: the separate `engine.dart`, `shapes.dart`, `physics.dart` and `interactions.dart` imports, `BoundType.WrapAround`, `updatePosition` and friends, and subclasses of `Particle`, `Emitter` and `ParticlePhysics` all keep working. (3.3 and 3.4 were never published, so this is the release that follows 3.2.) Some things look or behave differently on purpose — what you may notice:

- **Minimum Flutter is 3.27** (the code already needed it).
- **Fading translucent colors.** Opacity over lifetime now multiplies a color's own alpha instead of replacing it: a 30 % white at half opacity is 15 %, where it used to jump to 50 %.
- **Connection lines** (`connectDots`) are 1.2 px wide and fade with distance by default. For the old look: `connectionStyle: const ConnectionStyle(strokeWidth: 1, distanceFade: false)`.
- **`BoundType.none` really lets particles leave.** They used to freeze a few pixels past the edge. If your canvas is smaller than the screen, add `clipBehavior: Clip.hardEdge` (or use `wrapAround` / `bounce`) so they are not drawn over neighbouring widgets on their way out.
- **A `startPosition` is respected** for particles without an emitter (it used to be overwritten with a random position).
- **Bursts get the emitter's full physics**, so a `maxSpeed` or attractors in a `BurstEmitter`'s `physics` now apply to its particles.
- **One controller fires every emitter** it is given to, not just the first.
- **Time.** A frame advances the simulation by at most 0.1 s, emitters and bursts follow the engine clock, and everything stops while `TickerMode` is off or the route is covered.
- **Images** are drawn with bilinear filtering; pass `filterQuality: FilterQuality.none` to `ImageParticle` for the old look.
- **Big scenes are batched.** 32 or more plain circles in a row are drawn from a sprite sheet in one call. They look the same; `Particles(batched: false)` draws each one individually as before.
- **`ParticleInteraction`** is an immutable, `const` widget now; the `state` field it exposed by accident is gone. Hovering uses `hoverRadius`, which defaults to `awayRadius` (the reach it always had).

See the [changelog](https://pub.dev/packages/particles_flutter/changelog) for the full list.

## For AI coding assistants

A compact, complete description of the API for language models lives at [`llms.txt`](https://particles-flutter.vercel.app/llms.txt) and [`llms-full.txt`](https://particles-flutter.vercel.app/llms-full.txt). The short version:

- Import `package:particles_flutter/particles_flutter.dart`. Minimum Flutter 3.27.
- For a one-off celebration call `showConfetti(context)` (or `showParticleEffect(context, effect, duration: ...)`). No widget, no controller, no cleanup.
- Prefer a `ParticleEffect.<name>()` preset when one matches the request: `snow`, `rain`, `confetti`, `fireworks`, `fire`, `hearts`, `sparkles`, `petals`, `starfield`, `shootingStars`, `fireflies`, `bubbles`, `embers`, `network`, `emoji`, `images`.
- Give the effect a `child` to decorate a widget (`behind: true` for a background), or put it in a `Stack` inside `Positioned.fill`. Without a child it needs bounded constraints. It draws no background.
- Fire confetti, fireworks, hearts or emoji inside a layout with a `BurstEmitterController` kept in `State`: `controller.trigger()` or `controller.trigger(at: offset)`.
- For custom scenes use `Particles(particles: [...])`. Velocities are px/s, lifetimes are seconds. The list is captured once: change `key` to replace it.
- Burst particles need a `lifetime`. `BurstEmitter` without a controller auto-fires; with one it fires only on `trigger`.

## Contributing

Bug reports and pull requests are welcome: [issues](https://github.com/rajajain08/particles_flutter/issues) · [pull requests](https://github.com/rajajain08/particles_flutter/pulls) · [how to contribute](https://github.com/rajajain08/particles_flutter/blob/master/CONTRIBUTING.md).

```sh
flutter test                              # the test suite
flutter test tool/benchmark.dart          # engine micro-benchmark
flutter test tool/render_previews.dart    # frames for the README previews
```

Thanks to [@RealEeveahy](https://github.com/RealEeveahy) for contributions.

If the package saved you time, a 👍 on [pub.dev](https://pub.dev/packages/particles_flutter), a ⭐ on [GitHub](https://github.com/rajajain08/particles_flutter) or a [coffee](https://www.buymeacoffee.com/rajajain08) is appreciated.

## License

[BSD 2-Clause](https://github.com/rajajain08/particles_flutter/blob/master/particles_flutter/LICENSE) © Raja Jain
