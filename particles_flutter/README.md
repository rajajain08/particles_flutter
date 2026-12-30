<div align="center">

# particles_flutter

**Particle effects for Flutter.**
Confetti, snow, fireworks, fire, smoke, floating hearts, sparkles, rain, falling petals, starfields, warp speed, bokeh, fireflies, bubbles, text and logos made of particles, flocks, cursor trails and animated particle backgrounds in one line — with a fast, fully customisable particle system underneath for when you want to build your own.

[![pub package](https://img.shields.io/pub/v/particles_flutter.svg)](https://pub.dev/packages/particles_flutter)
[![pub points](https://img.shields.io/pub/points/particles_flutter)](https://pub.dev/packages/particles_flutter/score)
[![likes](https://img.shields.io/pub/likes/particles_flutter)](https://pub.dev/packages/particles_flutter)
[![License: BSD-2-Clause](https://img.shields.io/badge/license-BSD--2--Clause-blue.svg)](https://github.com/rajajain08/particles_flutter/blob/master/particles_flutter/LICENSE)
[![Live demo](https://img.shields.io/badge/live%20demo-particles--flutter.vercel.app-0B0C14)](https://particles-flutter.vercel.app)

[**Live demo**](https://particles-flutter.vercel.app) · [API reference](https://pub.dev/documentation/particles_flutter/latest/) · [Examples](https://pub.dev/packages/particles_flutter/example) · [Changelog](https://pub.dev/packages/particles_flutter/changelog)

<img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/hero.gif" alt="Confetti, text made of particles, fireworks, a flock, snow and a particle network made with particles_flutter" width="840"/>

</div>

```dart
import 'package:particles_flutter/particles_flutter.dart';

// Confetti over the whole screen, from anywhere in your app:
showConfetti(context);

// Snow over any widget:
ParticleEffect.snow(child: MyPage())
```

- **One line per effect.** Twenty-three ready-made effects on `ParticleEffect`: snow, rain, confetti, fireworks, fire, smoke, hearts, sparkles, petals, starfield, shooting stars, warp, bokeh, fireflies, bubbles, embers, network, swarm, text, shape, trail, emoji and your own images.
- **Nothing to wire up.** `showConfetti(context)` fires over the whole screen and removes itself. `ParticleEffect.snow(child: ...)` wraps any widget. Effects draw no background and leave taps to the widgets around them.
- **A real engine underneath.** `Particles` animates any list of particles: nine built-in shapes, color/scale/opacity over lifetime, trails, glow, gravity, wind, drag, turbulence, springs, attractors, flocking, emitters, bursts, bounces that settle, a pointer that repels, attracts or swirls, and particles that arrange themselves into text or images.
- **Fast.** 20,000 particles in 1.2 ms a frame, 5,000 pieces of confetti in 0.7 ms — a thirteenth of what the `confetti` package needs — and a network of 1,000 connected dots in 1.3 ms where other packages take over 20: circles, glows, rectangles, confetti, images, emoji and connection lines are each drawn in one GPU batch. [Benchmarks against nine other packages](#compared-with-other-packages) are in the repo for you to run.
- **Runs everywhere Flutter does.** iOS, Android, web (WASM-ready), macOS, Windows, Linux. No dependencies besides Flutter (and `meta`, the annotations package Flutter itself brings).

**Use it for** a celebration when an order goes through (confetti, fireworks) · a snowfall or Christmas theme · an animated particle background for a login or landing page · floating hearts and emoji reactions on a like button · sparkles on a reward · rain, petals or autumn leaves on a weather or seasonal screen · a headline or logo that assembles itself from particles · a sparkling cursor trail · any particle animation of your own.

## Contents

- [Install](#install)
- [Ready-made effects](#ready-made-effects)
  - [Confetti in one line](#confetti-in-one-line) · [Confetti in your own layout](#confetti-in-your-own-layout) · [Hearts and emoji reactions on tap](#hearts-and-emoji-reactions-on-tap) · [Fireworks where the user taps](#fireworks-where-the-user-taps) · [Text and logos made of particles](#text-and-logos-made-of-particles) · [A trail behind the pointer](#a-trail-behind-the-pointer)
- [Build your own](#build-your-own)
- [Recipes](#recipes)
- [Reference](#reference)
  - [Particles](#particles) · [Shapes](#shapes) · [Every particle](#every-particle) · [Bounds](#bounds) · [Physics](#physics) · [Flock](#flock) · [Emitter](#emitter) · [BurstEmitter](#burstemitter) · [Overlay functions](#overlay-functions) · [Interaction](#interaction) · [Shape sampler](#shape-sampler) · [Custom shapes](#custom-shapes)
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
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/fireworks.gif" width="180" alt="Fireworks"/> | **Fireworks** — a show that runs itself, every shell carried up by a rocket; launch your own on tap | `const ParticleEffect.fireworks()` |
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
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/text.gif" width="180" alt="Text made of particles"/> | **Text** — a word written in particles: they fly in, settle on the letters and part around the pointer; change `text` and they rearrange | `const ParticleEffect.text(text: 'HELLO')` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/shape.gif" width="180" alt="An icon made of particles"/> | **Shape** — the same for an icon or an image: a logo that assembles itself, in its own colors | `const ParticleEffect.shape(icon: Icons.favorite)` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/swarm.gif" width="180" alt="A flock of particles"/> | **Swarm** — a flock that turns together, splits, rejoins and parts around the pointer | `const ParticleEffect.swarm()` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/trail.gif" width="180" alt="Sparkling pointer trail"/> | **Trail** — glints and a glowing line that follow the pointer or finger | `const ParticleEffect.trail(child: page)` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/warp.gif" width="180" alt="Warp speed star streaks"/> | **Warp** — stars streaking past; `speed` goes from drifting dots to hyperspace | `const ParticleEffect.warp()` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/bokeh.gif" width="180" alt="Bokeh lights"/> | **Bokeh** — large, soft, out-of-focus lights breathing on a dark background | `const ParticleEffect.bokeh()` |
| <img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/smoke.gif" width="180" alt="Smoke"/> | **Smoke** — puffs that swell and thin as they climb; a plume from one spot with `origin` | `const ParticleEffect.smoke()` |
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

Effect-specific options: `wind` (snow, rain, petals, smoke) · `controller`, `autoPlay`, `onComplete` (confetti, fireworks, hearts, emoji) · `rockets` (fireworks) · `popCount` (hearts, emoji) · `style`, `shapes` (confetti) · `origin` (confetti, smoke, warp) · `spread` (smoke) · `interactive` (network, text, shape, swarm) · `pointerMode`, `connectPointer`, `lineColor`, `connectDistance` (network) · `text`, `fontSize`, `fontWeight`, `fontFamily`, `textStyle` (text) · `icon`, `image`, `size` (shape) · `alignment` (text, shape) · `emojis`, `textStyle` (emoji) · `images`, `imageSize` (images) · `rising` (emoji, images). `emoji` and `images` have no `colors`.

Options can change while an effect runs. Give `snow` a new `count`, `colors` or `wind` — from a slider, a theme switch, the weather — and it adapts where it is: flakes keep their places, confetti in the air keeps flying, a fireworks show keeps its beat. Nothing replays; only the effects that stream from an edge (fire, smoke, embers, a stream of hearts) start their stream again.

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

### Text and logos made of particles

<img src="https://raw.githubusercontent.com/rajajain08/particles_flutter/master/particles_flutter/doc/previews/text_morph.gif" width="360" alt="A word made of particles morphing into another word"/>

```dart
ParticleEffect.text(
  text: word, // setState a new word: the same particles rearrange into it
  colors: const [Color(0xFF7CF7FF), Color(0xFFB69CFF)], // a gradient, left to right
)

const ParticleEffect.shape(icon: Icons.favorite)
const ParticleEffect.shape(image: AssetImage('assets/logo.png')) // keeps the image's colors
```

The particles fly in from all over the canvas, settle and shimmer; the pointer or a finger parts them and they flow back. The text is as large as fits the widget unless you give a `fontSize` (`size` for a shape), `alignment` places it, and `count` sets the number of particles — by default it follows the size of the letters. Transparent parts of an image stay empty. Screen readers are told the text, and a `paused` text or shape is simply shown assembled.

### A trail behind the pointer

```dart
ParticleEffect.trail(child: page)

// Or over the whole app for a while:
showParticleEffect(context, const ParticleEffect.trail(), duration: const Duration(minutes: 1));
```

It only watches the pointer: taps, drags and scrolling reach the page as before, and while the pointer rests nothing is drawn and no frames are scheduled (played through `showParticleEffect`, the overlay's own clock keeps running until its `duration` is up). `ParticleEffect.swarm`, `text` and `shape` follow the pointer the same way. They see it where hit testing reaches them, so wrap the page with `child:` rather than laying the effect under an opaque widget.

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
Particles(
  boundType: BoundType.wrapAround,
  interaction: const ParticleInteraction(
    mode: PointerMode.attract, // or PointerMode.swirl; the default repels
    enableHover: true,         // the mouse cursor too, not only a finger held down
    awayRadius: 220,           // reach, in pixels
    strength: 900,             // pull, px/s²
    connectPointer: true,      // lines from the pointer to the particles near it
  ),
  particles: dots,
)
```

For a pull that belongs to the scene and not to the pointer — a planet, a drain — give `ParticlePhysics` an `Attractor(position: () => point, strength: 2400, radius: 260)`; a negative strength pushes.

### A flock

```dart
final flock = Flock(worldSize: canvasSize); // set worldSize with wrapAround

Particles(
  boundType: BoundType.wrapAround,
  onTick: flock.update, // steers the particles every frame
  particles: [
    for (var i = 0; i < 200; i++)
      TriangularParticle(
        width: 7,
        height: 11,
        color: Colors.white,
        velocity: Offset.fromDirection(rng.nextDouble() * 2 * pi, 100),
        alignToVelocity: true, // nose first
      ),
  ],
)
```

`Flock` is the boids algorithm — keep apart, head the same way, stay together — with neighbours found through a grid, so a couple of thousand birds fit in a frame. `ParticleEffect.swarm()` is this, ready-made.

### Balls that bounce and come to rest

```dart
Particles(
  boundType: BoundType.bounce,
  restitution: 0.7, // speed kept on each bounce; 1 bounces for ever
  particlePhysics: const ParticlePhysics(gravityScale: 900),
  particles: balls,
)
```

### Text made of particles

`ParticleEffect.text` does this in one line. In a scene of your own, sample the points and give each particle one as its `target`; a spring pulls it there:

```dart
final points = await ParticleShapeSampler.fromText(
  'HELLO',
  style: const TextStyle(fontSize: 120, fontWeight: FontWeight.bold),
  step: 3,         // sample every 3rd pixel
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
        target: point, // flies here from wherever it starts, and stays
      ),
  ],
)
```

Assign new `target`s later and the particles morph into the next shape. `fromIcon(Icons.favorite)` and `fromImage(uiImage)` work the same way.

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
| `restitution` | `double` | `1` | Speed kept on a bounce, `0`–`1`. Below 1, a scene with gravity comes to rest. |
| `particlePhysics` | `ParticlePhysics?` | `null` | Gravity, wind, drag, turbulence, attractors. |
| `particleEmitter` | `Emitter?` | `null` | Release particles from a point/region over time. |
| `burstEmitters` | `List<BurstEmitter>` | `[]` | Explosions, alongside the main list. |
| `connectDots` | `bool` | `false` | Draw lines between nearby particles. |
| `connectionStyle` | `ConnectionStyle` | 110 px, 1.2 wide, fading | `maxDistance`, `color`, `strokeWidth`, `distanceFade`. |
| `interaction` | `ParticleInteraction?` | `null` | The pointer pushes, gathers or stirs particles. See [Interaction](#interaction). |
| `onParticleExpired` | `void Function(Particle)?` | `null` | Called when a lifetime ends, before respawn. |
| `onBurstsComplete` | `VoidCallback?` | `null` | Called each time the burst emitters have finished: last particle gone, nothing queued. |
| `onTick` | `void Function(List<Particle>, double)?` | `null` | Called every frame after the particles have moved: your own forces and rules. |
| `simulateWhenHidden` | `bool` | `false` | Keep simulating while the widget is not painted (scrolled away, offstage). By default it stops and costs nothing. |
| `paused` | `bool` | `false` | Freeze; no frames are scheduled while paused. |
| `timeScale` | `double` | `1` | Speed multiplier for the whole simulation. |
| `clipBehavior` | `Clip` | `Clip.none` | Clip particles to the canvas. |
| `batched` | `bool` | `true` | Draw long runs of plain circles (and their glows), rectangles and confetti, of images and text, and the connection lines, in one call each. `Particles.batchingEnabled = false` turns it off app-wide, presets included. |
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
| `bounce` | Bounce off the edges, where the particle's side (not its middle) touches them. `Particles.restitution` below 1 takes speed at every bounce (about `0.8` a rubber ball, `0.5` wood, `0.2` paper) and lets particles settle. |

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

### Flock

Flocking (boids) for any particle list: `Particles(onTick: flock.update, ...)`. Every setting is a plain field, so sliders can change them while the scene runs.

| Parameter | Type | Default | What it does |
|---|---|---|---|
| `separation`, `alignment`, `cohesion` | `double` | `2`, `1`, `1` | Weight of the three rules: keep apart, head the same way, stay together. |
| `perceptionRadius` | `double` | `60` | How far a bird sees its neighbours, px. |
| `separationDistance` | `double?` | half the radius | Closer than this, birds steer apart. |
| `minSpeed`, `maxSpeed` | `double` | `70`, `150` | Speed range, px/s. |
| `maxForce` | `double` | `240` | Hardest turn a rule can ask for, px/s². |
| `wander` | `double` | `0` | Restlessness of each bird, px/s². |
| `worldSize` | `Size?` | `null` | Canvas size, for flocks that wrap around the edges (`BoundType.wrapAround`). |
| `avoid`, `avoidRadius` | `Offset?`, `double` | `null`, `120` | A point the flock flees from: the pointer, a predator. |

`flock.neighborCount(index)` tells how many neighbours a bird had on the last update.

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

The list stays yours while the scene runs: an entry you add is released when its turn comes, one you remove is gone, and one you replace is shown from the next frame on.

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

`ParticleInteraction` on `Particles.interaction` lets the pointer act on the particles. `mode` says how:

| `PointerMode` | What the pointer does |
|---|---|
| `repel` | A tap pushes the particles around it away, the cursor parts them (the default). |
| `attract` | Gathers the particles within reach; they follow the pointer as it moves. |
| `swirl` | Sweeps them into orbit around the pointer. |

`attract` and `swirl` work while a finger or mouse button is down and, with `enableHover`, wherever the cursor is.

| Parameter | Type | Default | What it does |
|---|---|---|---|
| `mode` | `PointerMode` | `repel` | See above. |
| `strength` | `double` | `600` | Strongest pull of `attract` / `swirl`, px/s². Negative swirls counter-clockwise. |
| `awayRadius` | `double` | `100` | Reach of a touch. With `repel`: the tap radius; particles inside are pushed to its edge. |
| `enableHover` | `bool` | `false` | The mouse cursor acts too, without a button held. |
| `hoverRadius` | `double` | `awayRadius` | Reach of the hovering cursor. |
| `connectPointer` | `bool` | `false` | Draw lines from the pointer to the particles within `connectionStyle.maxDistance`. |
| `onTapAnimation` | `bool` | `true` | `repel`: glide away (true) or jump (false). |
| `awayAnimationDuration` | `Duration` | 600 ms | `repel`: length of the glide. |
| `awayAnimationCurve` | `Curve` | `Curves.easeIn` | `repel`: easing of the glide. |

`const ParticleInteraction.none(enableHover: true, connectPointer: true)` draws the lines and moves nothing.

### Shape sampler

`ParticleShapeSampler.fromText`, `.fromIcon` and `.fromImage` return `Future<List<Offset>>`: points covering the opaque pixels. Options: `step` (sampling stride in px, default `4`), `maxPoints`, `alphaThreshold` (0–255, default `32`), `offset`, `random`. `ParticleShapeSampler.centered(points, size)` centers the points on a canvas.

### Custom shapes

Subclass `Particle` and draw around the origin — the canvas is already moved to the particle's position, rotated and scaled. Override `bodySize` (the width and height of what you draw) if the shape should bounce off the edges on its side; without it, it bounces on its middle.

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

A frame has 8.3 ms at 120 Hz and 16.7 ms at 60 Hz. This is what the engine takes of it, measured in profile mode with the [benchmark app](https://github.com/rajajain08/particles_flutter/tree/master/benchmarks) in this repository — Flutter 3.44, macOS, Apple M4 Pro, a 1280×800 window at 2x, the processor held at full clock speed — from Flutter's own `FrameTiming`. **UI** is the Dart side (simulating the particles and recording the picture); **GPU** is rasterising it.

| Scene | Particles | UI ms | GPU ms | Frame rate |
|---|--:|--:|--:|--:|
| Drifting circles | 1,000 | 0.06 | 0.12 | 120 fps |
| | 5,000 | 0.20 | 0.19 | 120 fps |
| | 10,000 | 0.38 | 0.29 | 120 fps |
| | 20,000 | 0.74 | 0.47 | 120 fps |
| `ParticleEffect.snow` | 5,000 | 0.29 | 0.20 | 120 fps |
| Color, scale and fade over lifetime | 5,000 | 0.38 | 0.19 | 120 fps |
| Glowing particles (`glowSigma`) | 2,000 | 0.14 | 0.19 | 120 fps |
| Confetti (spinning, flipping paper) | 2,000 | 0.21 | 0.15 | 120 fps |
| | 5,000 | 0.48 | 0.20 | 120 fps |
| Connected network (`connectDots`) | 300 | 0.11 | 0.17 | 120 fps |
| | 1,000 | 0.80 | 0.47 | 120 fps |
| Image particles (three images mixed) | 1,000 | 0.09 | 0.14 | 120 fps |
| `ParticleEffect.emoji` | 300 | 0.05 | 0.13 | 120 fps |
| `ParticleEffect.fire` | 456 | 0.14 | 0.40 | 120 fps |

### Compared with other packages

The same scenes built with other particle packages from pub.dev, in the same run on the same machine. Total time per frame (UI + GPU) in milliseconds, lower is better; the fastest in each column is in bold. Everything kept up with the 120 Hz display except where a frame rate is given.

| Package | 20,000 circles | 5,000 snowflakes | 5,000 confetti | 1,000-dot network |
|---|--:|--:|--:|--:|
| **particles_flutter** 3.6.0 | **1.2** | 0.5 | **0.7** | **1.3** |
| flutter_floating_particles 2.0.0 | 3.0 | 0.8 | **0.7** | 26.5 (40 fps) |
| particle_field 1.0.0 | 2.8 | | | |
| simple_snowfall 2.0.0 | | **0.4** | | |
| atmospheric_particles 1.1.1 | 4.4 | 1.2 | | |
| particles_network 1.9.6 | 4.7 | | | 24.0 (43 fps) |
| snowfall_or_anythings 0.0.9 | | 3.9 | | |
| flutter_confetti 0.9.2 | | | 7.6 | |
| confetti 0.8.0 | | | 9.3 | |
| animated_background 2.0.0 | 13.5 (109 fps) | | | |

Read it with these in mind:

- A blank means the package is not made for that scene. Each package is set up the way its README recommends, and the number of particles on screen is checked by a test.
- The packages do not draw exactly the same thing. `flutter_floating_particles` confetti is squares that spin but do not flip; `simple_snowfall` flakes fall with a sway, where `ParticleEffect.snow` swirls every flake through a turbulence field; `particle_field` is a renderer, so the movement loop is the benchmark's own; `confetti` has no particle count, so the benchmark holds it by pausing and resuming emission.
- `particles_network` is measured at 1.9.6: its newer 1.9.7 needs Flutter 3.50 and says it draws lines much faster.
- Numbers depend on the machine, its state and the Flutter version: an idle computer clocks its processor down and measures everything two to four times slower, so the run keeps the clock up for every package alike. Every setup, caveat and result is in [`benchmarks/`](https://github.com/rajajain08/particles_flutter/tree/master/benchmarks) ([all results](https://github.com/rajajain08/particles_flutter/blob/master/benchmarks/RESULTS.md)); run it yourself with `cd benchmarks && ./tool_run.sh` (macOS).

### Why it is fast

- **One draw call for thousands of particles.** A run of 32 or more plain circles (with or without a glow), rectangles and confetti pieces is stamped from a pre-rendered sprite sheet in a single call; images and emoji go the same way from an atlas, and connection lines as one batch of quads. With batching switched off (`batched: false`), on the same machine in the same hour, the 20,000 circles take 3.8 ms + 10.9 ms instead of 0.7 ms + 0.5 ms and drop to 91 fps; 2,000 glowing particles take 5.8 ms instead of 0.3 ms, 5,000 pieces of confetti 4.3 ms instead of 0.7 ms, 1,000 image particles 4.7 ms instead of 0.2 ms, and the lines of the 1,000-dot network 7.8 ms instead of 1.3 ms.
- **No per-frame widget work.** The engine never rebuilds a widget per frame; it repaints inside its own `RepaintBoundary`, so the rest of your screen is not repainted either.
- **Nothing allocated per particle per frame** on the drawing side: shared paints, pooled burst particles, reused buffers. Connection lines are found with a spatial grid.
- **Nothing drawn that cannot be seen.** With a `clipBehavior`, particles and lines wholly outside the canvas are skipped.
- **It stops when it is not seen**: when its route is covered, when `TickerMode` is off, while `paused`, and when the widget itself is scrolled away, offstage or fully transparent. It then schedules no frames at all.

### Getting the most out of it

- Plain `CircularParticle`s, `RectangularParticle`s and `ConfettiParticle`s are the cheapest things to draw, by a wide margin: 32 or more in a row are one draw call. So are 32 or more `ImageParticle`s and `TextParticle`s in a row, in any mix. Rings (`strokeWidth`), paths, rectangles more than 2.5 times as long as wide, confetti with very round corners and subclasses are drawn one by one, as is everything under a blend mode that acts on transparent pixels (`src`, `srcIn`, `modulate`, …).
- An image is batched when its outermost pixels are transparent — a sprite with a little margin, not a photo that fills its frame — and it is at most 512 px; it joins the batch a frame or two after it is first drawn.
- Keep batchable particles together in the list: every particle of another kind in between ends a run.
- A glow costs nothing extra inside a batch. Outside one (fewer than 32 batchable particles in a row, or a `glowSigma` under a fifth of the radius or over fifteen times it) it is a blur per particle per frame.
- `connectDots` cost follows the number of *lines*, not particles. Keep `maxDistance` modest in dense scenes.
- Give burst particles a `lifetime` so their pool slots are reused.
- `flutter test tool/benchmark.dart` in the package measures the Dart side alone and needs no device.

## Accessibility

Particles are decorative and carry no semantics; only `ParticleEffect.text` tells screen readers its text. To honour the platform's reduce-motion setting:

```dart
ParticleEffect.snow(paused: MediaQuery.disableAnimationsOf(context))

if (!MediaQuery.disableAnimationsOf(context)) showConfetti(context);
```

## Testing

Effects and `Particles` work under `flutter_test` with plain `tester.pump(duration)`; they leave no pending timers. For reproducible goldens pass `seed:` to a `ParticleEffect` or `random: Random(42)` to `Particles`. A single frame advances the simulation by at most 0.1 s, so pump several frames rather than one long one. Effects that decode or sample a picture — `images`, `text`, `shape` — need real time for it: let it pass inside `tester.runAsync` before you look for their particles.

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
`const ParticleEffect.network()`; `connectPointer: true` adds the lines to the cursor ("grab"), and `pointerMode` chooses between pushing, gathering and stirring the dots. `Particles(connectDots: true, ...)` gives full control.

**How do I write text or show a logo with particles?**
`ParticleEffect.text(text: 'HELLO')` and `ParticleEffect.shape(icon: ...)` or `shape(image: ...)`. Give them new text or a new image and the particles morph into it.

**How do I make particles follow the mouse or a finger?**
`ParticleEffect.trail(child: page)` for a sparkling trail. In a scene of your own: `interaction: const ParticleInteraction(mode: PointerMode.attract, enableHover: true)`.

**How do I make a flock of birds, a school of fish, a swarm?**
`const ParticleEffect.swarm()`, or the `Flock` class with any particles: `Particles(onTick: flock.update, ...)`.

**The particles don't show up.**
Check that the widget has a size: it fills its parent, so the parent must give it bounded constraints (wrap it in `Positioned.fill`, `SizedBox.expand` or `Expanded`). And check the colors against your background — the effects draw no background of their own.

**Will it block taps on my buttons?**
No. The canvas ignores pointer events. Only `interaction:` (and `ParticleEffect.network`, which uses it — pass `interactive: false`) takes taps. The effects that follow the pointer (`trail`, `swarm`, `text`, `shape`) only watch it go by.

**How do I change the particles after the widget is built?**
Edit the list you gave it: add, remove or replace entries and the scene follows on the next frame, with or without an emitter. To start over with a different list, give `Particles` a new `key`. Everything else — forces, bounds, the emitter's position, `paused`, `timeScale` — updates live on rebuild.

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

Code written for 3.2 compiles unchanged against 3.6: the separate `engine.dart`, `shapes.dart`, `physics.dart` and `interactions.dart` imports, `BoundType.WrapAround`, `updatePosition` and friends, and subclasses of `Particle`, `Emitter` and `ParticlePhysics` all keep working. (3.3 and 3.4 were never published, so this is the release that follows 3.2.) Some things look or behave differently on purpose — what you may notice:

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

From 3.5 to 3.6 nothing needs changing. What you may notice:

- **Fireworks rise on rockets.** The automatic show of `ParticleEffect.fireworks()` sends every shell up from the bottom edge, so the first burst comes about half a second later. `rockets: false` is the show as it was.
- **Off screen means off.** A `Particles` that is not being painted — scrolled out of a list, offstage, fully transparent — stops its clock: nothing is simulated and no frames are scheduled until it is seen again. Bursts asked for meanwhile do not pile up; the latest one fires when it returns. `simulateWhenHidden: true` keeps it going.
- **No more popping into view.** A particle that starts over after its `lifetime` waits a moment at its start-of-life look; it used to start up to 15 % into its life, which skipped the beginning of a fade-in. Its `age` is slightly negative during that wait.
- **Burst particles keep the `rotation` their factory gave them**; it used to be reset to 0. A `RadialBurst` of a single particle fires in a random direction, not always to the right.
- **Emitters outside the canvas work.** A recycling emitter placed beyond an edge used to recycle its particles before they were ever seen.
- **A scene that starts `paused` draws its connection lines.**
- **Bouncing particles turn around at their side.** With `BoundType.bounce` a particle used to travel until its middle reached the edge, half of it outside the canvas. It now stays inside whole, so it turns up to half its size earlier.
- **Connection lines, images and emoji are batched** like circles (see [Performance](#performance)). They look the same, lines a little smoother: their fade is exact where it used to go in sixteen steps. `batched: false` draws them as 3.5 did.

See the [changelog](https://pub.dev/packages/particles_flutter/changelog) for the full list.

## For AI coding assistants

A compact, complete description of the API for language models lives at [`llms.txt`](https://particles-flutter.vercel.app/llms.txt) and [`llms-full.txt`](https://particles-flutter.vercel.app/llms-full.txt). The short version:

- Import `package:particles_flutter/particles_flutter.dart`. Minimum Flutter 3.27.
- For a one-off celebration call `showConfetti(context)` (or `showParticleEffect(context, effect, duration: ...)`). No widget, no controller, no cleanup.
- Prefer a `ParticleEffect.<name>()` preset when one matches the request: `snow`, `rain`, `confetti`, `fireworks`, `fire`, `smoke`, `hearts`, `sparkles`, `petals`, `starfield`, `shootingStars`, `warp`, `bokeh`, `fireflies`, `bubbles`, `embers`, `network`, `swarm`, `text`, `shape`, `trail`, `emoji`, `images`.
- Give the effect a `child` to decorate a widget (`behind: true` for a background), or put it in a `Stack` inside `Positioned.fill`. Without a child it needs bounded constraints. It draws no background.
- Fire confetti, fireworks, hearts or emoji inside a layout with a `BurstEmitterController` kept in `State`: `controller.trigger()` or `controller.trigger(at: offset)`.
- For custom scenes use `Particles(particles: [...])`. Velocities are px/s, lifetimes are seconds. The list is live: add, remove or replace entries while it runs.
- Pointer effects: `ParticleInteraction(mode: PointerMode.repel | attract | swirl, enableHover: true)`. Flocking: `Particles(onTick: Flock().update, ...)`. Shapes that assemble: give particles a `target` and `ParticlePhysics(spring: 40)`.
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
