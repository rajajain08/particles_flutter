## [3.5.0] - 30/12/2026.

Code written for 3.2 compiles unchanged. Versions 3.3.0 and 3.4.0 were never published to pub.dev, so this release also carries everything listed under them below; the "Changed" section here collects every difference from 3.2.0 that an existing app may notice.

**New**

- `ParticleEffect`: sixteen ready-made effects in one line — `snow`, `rain`, `confetti`, `fireworks`, `fire`, `hearts`, `sparkles`, `petals`, `starfield`, `shootingStars`, `fireflies`, `bubbles`, `embers`, `network`, `emoji` and `images` (your own image assets). Each draws only the particles and takes `count`, `colors`, `speed`, `scale`, `paused` and `seed`.
- Wrap any widget: `ParticleEffect.snow(child: page)` draws the effect over the child, at its size, without blocking its taps; `behind: true` draws it underneath. Without a child an effect fills its parent.
- `showConfetti(context)` fires confetti over the whole screen from anywhere — no widget, no controller — and removes itself when the last piece has gone. `showParticleEffect(context, effect, duration: ...)` does the same for any effect. Both return a `ParticleOverlayHandle` (`dismiss()`, `done`, `isActive`).
- Options can change while an effect runs: a new `count`, `colors`, `wind` or `scale` is applied in place — drifting particles keep their positions, confetti in flight keeps flying, a fireworks show keeps its beat — instead of restarting the scene. An auto-playing confetti fires once, not again when an option changes.
- Confetti, fireworks, hearts and emoji fire on demand through a `BurstEmitterController` (with a controller they wait for `trigger()`; without one they play by themselves) and report the end of a volley through `onComplete`. `popCount` sets how many hearts or emoji a trigger pops. Confetti has three styles — `ConfettiStyle.cannons`, `.burst` and `.rain` — and `shapes:` cuts the paper into stars, hearts or any `Path`.
- `Particles.onBurstsComplete`, `BurstEmitter.isIdle`, and `BurstEmitterController.clear()` / `BurstEmitter.clear()` to remove what is on screen at once.
- `Particles.blendMode`: `BlendMode.plus` blends particles additively, so overlapping ones add up toward white — fire, sparks, neon. `CircularParticle.soft` is a disc with its edge blurred away, the building block of fire, smoke and fog.
- `BurstEmitter.area`: spawn every particle of a burst at its own random point of a rectangle computed from the canvas size (a shower from above, sparks along an edge).
- Burst emitters can be constructed inline in `build`: when a rebuild hands `Particles` a new list of the same length, each new emitter takes over from the one in its place — particles in flight, pending triggers and the automatic schedule carry on. Previously any parent rebuild threw the burst away and restarted the schedule.
- Hot reload restarts a `Particles` scene, so edited particle code shows up without a hot restart.
- `ImageParticle.loadImage(provider)` turns an `AssetImage`, `NetworkImage` or any other `ImageProvider` into the image an `ImageParticle` draws.
- One import for everything: `package:particles_flutter/particles_flutter.dart`. The separate `engine.dart`, `shapes.dart`, `physics.dart` and `interactions.dart` libraries remain.
- `Particles` fills its parent when `width`/`height` are omitted (both are now optional).
- `Particles.paused` (schedules no frames while paused), `Particles.timeScale`, `Particles.clipBehavior` and `Particles.random` (a seeded `Random` makes a scene reproducible).
- New shapes: `PathParticle` for any `Path` with ready-made `ParticlePaths.star/heart/petal/polygon/sparkle/snowflake`, `TextParticle` for emoji and text, and `ConfettiParticle`, a paper piece that flips as it tumbles (`ConfettiParticle.shape` tumbles any path).
- `CircularParticle.strokeWidth` draws a ring instead of a disc. `Particle.trailWidth` sets the trail thickness.
- `ParticlePhysics` gained `wind`, `drag`, `turbulence` (+ `turbulenceScale`) and `steering` (pulls each particle back toward its own initial velocity), plus `integrate()`, which applies every force in one step.
- `Emitter.area`: emit from a rectangle computed from the canvas size (an edge, a band, anywhere). `Emitter.respawn` is what the engine now calls to recycle a particle; it knows the canvas size.
- `BurstEmitterController.trigger(at: offset)` fires a burst at a specific point. `BurstEmitter.position` now defaults to the canvas center and `pattern` to `RadialBurst()`. `BurstEmitter.trigger()` queues a burst on one emitter without a controller, `fire()` fires immediately, and `seed()` makes an emitter reproducible.
- `ImageParticle.filterQuality` (default `FilterQuality.low`; pass `FilterQuality.none` for crisp pixel art — images used to be drawn unfiltered).
- `ParticleShapeSampler.fromIcon`, `ParticleShapeSampler.centered` and a `random` argument for reproducible thinning.
- `BoundType.none`, `.wrapAround` and `.bounce`: lowerCamelCase aliases of the existing values.
- Particles expose `position`, `currentVelocity`, `rotation` and `age` as ordinary read/write properties (the `update*` setters still work), and `currentColor`, `currentScale`, `currentOpacity` as getters.

**Faster**

The repository now has a benchmark app (`benchmarks/`) that measures UI-thread and GPU-thread time per frame, for this package and for nine other particle packages; the README has the table.

- Big scenes are drawn in one GPU batch. 32 or more plain `CircularParticle`s (with or without `glowSigma`), `RectangularParticle`s and `ConfettiParticle`s in a row are stamped from a pre-rendered sprite sheet in a single draw call instead of one draw call (and one blur, or one canvas transform) each. 5,000 pieces of tumbling confetti went from 2.2 ms + 2.5 ms per frame to 0.6 ms + 0.3 ms. Measured in profile mode on an Apple M4 Pro (macOS, 1280×800 @2x, `benchmarks/` in the repository): 20,000 circles went from 4.0 ms UI + 11.0 ms GPU per frame (90 fps) to 1.2 ms + 0.6 ms (120 fps), and a glow is now practically free (2,000 glowing particles: from 0.9 ms + 5.4 ms to 0.2 ms + 0.3 ms). `Particles(batched: false)` restores per-particle drawing for one widget, `Particles.batchingEnabled = false` for the whole app.
- The turbulence field reads its sines from a table: scenes that use it (snow, petals, fireflies, hearts, …) spend about a third less time simulating.
- `TextParticle` draws from a cached image of its glyph, shared by every particle with the same text and style, instead of laying out and painting text (through a `saveLayer` when fading) per particle per frame.

Measured with `tool/benchmark.dart` (simulation tick + paint recording per frame):

- Scenes with color/scale/opacity over lifetime: about 2x faster (0.6 ms → 0.3 ms for 1,000 particles). The default easing is now a true linear curve instead of a cubic that was solved numerically three times per particle per frame.
- Circles: about 1.3x faster (0.65 ms → 0.47 ms for 2,000), by skipping the per-particle canvas save/transform/restore.
- `connectDots`: about 6x faster in dense scenes (11 ms → 1.8 ms for 1,500 particles), 4x at 500 and 2x at 150. Pairs are found with a spatial grid instead of comparing every particle with every other, and lines that share a color are drawn in a handful of batched calls.
- Shapes share paints instead of allocating one per particle per frame, and the canvas repaints inside its own `RepaintBoundary`.

**Fixed**

- One `BurstEmitterController` now fires every emitter it is given to. Previously the first emitter consumed the trigger and the rest never fired.
- Opacity over lifetime multiplies the color's own alpha instead of replacing it. A translucent color no longer jumps to full strength during a fade.
- A long frame (a dropped frame, returning from a covered route or a background tab) can no longer fling particles across the screen: one frame advances time by at most 0.1 s.
- `Emitter` and automatic `BurstEmitter` schedules run on the engine clock instead of wall-clock timers: they pause and resume with the animation and leave no pending timers behind in tests.
- A `BurstEmitter` keeps working when its `Particles` widget is re-keyed or rebuilt around it, and can be reused after its engine is disposed.
- Burst particles get the emitter's full physics (attractors, speed cap, …), not only gravity.
- Particles put into a running list start moving at their `velocity`; they used to sit still until their velocity was set by hand.
- A `Particles` widget that first lays out with zero size no longer piles every particle up in the corner; it waits for a real size.
- Lifetime-animated particles show the right color, scale and opacity on the very first frame.
- Connection lines fade with their particles (a line is never more opaque than the fainter of its two ends) instead of staying at full strength, and they disappear when `connectDots` is switched off.
- With `BoundType.none` and no recycling emitter, particles really leave the canvas. They used to freeze a few pixels past the edge.
- The particle canvas explicitly lets pointer events through, so it can overlay tappable UI.
- A controller trigger sent in the same frame in which the emitter list is replaced is no longer lost.
- A `BurstEmitter` listed in two live `Particles` widgets (both children of an `AnimatedSwitcher`, say) advances once per frame, not once per widget.
- A paused scene repaints when a font finishes loading (emoji on the web) and when a controller is cleared.
- Trails: a particle that respawns or is recycled no longer drags its old trail across the canvas, fast particles (more than 40 px per frame) no longer get gaps in their trail, and the trail now reaches the particle instead of stopping one step short.

**Changed** (everything an app upgrading from 3.2.0 may notice)

- Minimum SDK is now Flutter 3.27 / Dart 3.6. The code already used APIs from that release, so earlier Flutter versions could resolve the package but not compile it.
- Fades look different for translucent colors: opacity over lifetime multiplies the color's own alpha instead of replacing it (see "Fixed").
- `connectDots` lines are 1.2 px wide and fade with distance by default (they were 1 px at full strength). `ConnectionStyle(strokeWidth: 1, distanceFade: false)` gives the old look.
- With `BoundType.none` particles leave the canvas instead of parking a few pixels past the edge. A canvas smaller than the screen may want `clipBehavior: Clip.hardEdge`, or `wrapAround` / `bounce`.
- A particle's `startPosition` is respected when there is no emitter (it used to be replaced by a random position).
- A `BurstEmitter`'s `physics` now applies in full to its particles (`maxSpeed`, attractors, …), not only its gravity.
- Animation stops while `TickerMode` is disabled or the route is covered, and a frame advances time by at most 0.1 s.
- `Particles` releases an `Emitter`'s particles on its own clock. An `Emitter` subclass that overrides `emit()` is still called and keeps full control; to customise only where particles appear, override `spawnPosition`.
- `ParticleInteraction` is an immutable widget with `const` constructors; the `state` field it exposed is gone. `hoverRadius` is now honoured and defaults to `awayRadius`, the reach hovering always had.
- `Particles.width` and `Particles.height` are now `double?`.
- `BurstEmitterController.trigger` takes an optional named `at`; a subclass that overrides `trigger` needs to add the parameter.
- `from_lifetime`, an internal helper that was exported by accident, is deprecated. The new single-import library does not export it, nor `getWrapPosition`, `checkForBounce`, `outOfBound` and `ParticleLine`; `engine.dart` still does.
- Large runs of plain circles, rectangles and confetti are drawn as tinted sprites (see "Faster"). They look the same; `batched: false` turns it off.
- Every public API has documentation with examples; the package lints with `flutter_lints`.

## [3.4.0] - 29/08/2026 (not published; shipped as part of 3.5.0).

- CircularParticle.glowSigma: soft blurred glow halo behind the particle (fireflies, stars, embers). 0 = off (default).
- ConnectionStyle for `connectDots`: configurable connect distance, line color, stroke width, and distance fade via `Particles.connectionStyle`. Fixes the old hardcoded style whose stroke width went negative for lines longer than 100px.
- Engine ticker is now created through the widget's `TickerProvider`, so animation is properly muted when the route is covered or `TickerMode` disables it (previously a raw `Ticker` kept scheduling frames forever).
- The engine no longer calls `setState` every frame; the painter repaints via a `Listenable`, eliminating a full widget rebuild per tick.
- `ParticleInteraction` is now immutable (`const` constructors) and receives the particle list through an inherited scope instead of a mutable back-reference — interaction no longer silently breaks when the widget is rebuilt with a new instance.
- `ParticleInteraction.hoverRadius` is now actually used for hover interaction (hover previously used `awayRadius`). (3.5.0: it defaults to `awayRadius`, so nothing changes unless you set it.)
- The engine cancels in-flight emission on dispose or reconfiguration (previously the delayed loop ran forever). (3.5.0: emission runs on the engine clock; `Emitter.emit` keeps its 3.2.0 signature.)
- `Particles` keeps its cached size in sync when `width`/`height` change. The particle set and emitter are still captured once at init (constructing them inline in build stays safe — parent rebuilds don't reset the scene); pass a new `Key` to re-initialize with a different set.
- Fixed the runner's time-correction factor: no more division by zero on the second frame, and the initial previous-delta is in seconds (the correction value is now safe to use).
- Fixed an `AnimationController` leak when `onTapAnimation` was false.
- Removed dead code and fixed typos.
- Added regression tests for the ticker, emitter cancellation, list swapping, and runner correction.

## [3.3.0] - 29/07/2026 (not published; shipped as part of 3.5.0).

- ParticleShapeSampler: sample pixel positions from rendered text (`fromText`) or any image (`fromImage`) into a list of points, for placing particles into the shape of a word or logo. Density and point count are configurable via `step`, `maxPoints`, and `alphaThreshold`.
- Particle.hasExplicitStartPosition: the engine now respects a particle's `startPosition` when no emitter is set, instead of overwriting it with a random position on init.
- Fixed a NaN particle position in ParticleInteraction when a tap/hover landed exactly on a particle's center (division by zero).
- New example scene: Text — particles sampled from rendered text, assembling into the word with a glowing painter, cursor repel + spring-back, and an intro fly-in.

## [3.2.0] - 08/07/2026.

- Attractor: attraction/repulsion point for ParticlePhysics — pulls or pushes particles with force falling off linearly to zero at a radius.
- ParticlePhysics.attractors: list of Attractors applied alongside gravity every frame.
- New example scene: Vortex — drag to pull the particle swarm, tap to flip attract/repel.

## [3.1.0] - 08/07/2026.

- Particle.startPosition: place a particle exactly where you want at construction, instead of a random spawn.
- Particles.onParticleExpired: callback fired the instant a particle's lifetime ends, before recycle/respawn.
- New example scene: Pool Cycle — cycling a small visible set of particles from a much larger pool.

## [3.0.2] - 17/06/2026.

- Synced both READMEs; fixed mobile screenshot sizing on pub.dev.

## [3.0.1] - 17/06/2026.

- Fixed mobile screenshot sizing in README.

## [3.0.0] - 17/06/2026.

- **Breaking:** Minimum Dart SDK bumped to `>=3.0.0` (was `>=2.13.0`). Requires Flutter 3.10+.

- BurstEmitter: fire fixed particle counts in radial, cone, directional, or custom spread patterns.
- BurstEmitterController: trigger bursts manually from gestures, game events, or any code.
- Tap-to-burst: wire BurstEmitterController.trigger() to onPointerDown for per-tap explosions.
- Overlap-safe pooling: multiple bursts in flight simultaneously, memory hard-capped at maxPoolSize (default 500).
- Four spread patterns: RadialBurst, ConeBurst, DirectionalBurst, CustomBurst.
- Emitter.burst(...) shorthand factory added.

## [2.1.0] - 12/06/2026.

- Color over lifetime: smooth two-color or gradient transitions with curve support.
- Scale over lifetime: grow/shrink particles with configurable curve.
- Fade over lifetime: fade in, fade out, or triangle fade (startOpacity=0 + endOpacity=0 auto mid-peak).
- Particle trails: motion trails via ring buffer with configurable length and fade.
- Object pooling for ParticleLine: reduced GC pressure on line-connected particle scenes.
- Performance improvements to touch interaction, physics, and emitter update loops.
- Four new example scenes: Comet, Pulse, Ghosts, Rockets.

## [2.0.2] - 07/01/2026.

- Updated doc.

## [2.0.1] - 07/01/2026.

- Updated doc.

## [2.0.0] - 07/01/2026.

- Major update with new features and improvements.
- Added new particle shapes and effects.
- Particle can now rotate.
- Added boundary types.
- Particles emitters added to decide the position of particle generation.

## [1.0.1] - 03/08/2024.

- Bugfix.

## [1.0.0] - 22/07/2021.

- Added engine and other enhancements

## [0.1.3.1] - 22/07/2021.

- Updated doc.

## [0.1.3] - 22/07/2021.

- Null safety migration and Bug fixes.

## [0.1.2] - 24/06/2019.

- Updated Description.

## [0.1.1] - 24/06/2019.

- Bug fixing.

## [0.1.0] - 23/06/2019.

- Initial release.
