## [3.6.0] - 30/12/2026.

Nothing needs changing in code written for 3.5 (or 3.2). The "Changed" section lists what an existing app may notice.

**New effects**

- `ParticleEffect.text`: a word or short line written in particles. They fly in from all over the canvas, settle on the letters and shimmer; the pointer or a finger parts them and they flow back. Change `text` and the same particles rearrange into the new word. `colors` run through the text as a gradient, `fontSize: null` fits the text to the widget, and screen readers are told the text.
- `ParticleEffect.shape`: the same for an `IconData` or any `ImageProvider` — a logo that assembles itself. An image keeps its own colors, particle by particle; a new icon or image morphs the particles.
- `ParticleEffect.swarm`: a flock that forms groups, turns together, splits and rejoins, and parts around the pointer.
- `ParticleEffect.trail`: glints and a glowing line that follow the pointer or finger. It only watches the pointer — taps and scrolling reach what is underneath — and schedules no frames while the pointer rests. It can be played through `showParticleEffect` too.
- `ParticleEffect.warp`: stars streaking outward from a point; `speed` goes from drifting dots to hyperspace lines.
- `ParticleEffect.bokeh`: large, soft, out-of-focus lights that drift and breathe.
- `ParticleEffect.smoke`: puffs that swell and thin as they climb, from the whole bottom edge or as a plume from `origin`, leaning with `wind`. Normal blending, so it shows on light backgrounds as well as dark.
- `ParticleEffect.fireworks(rockets:)`: shells are carried up from the bottom edge by a rocket and burst where it burns out. The automatic show uses rockets by default.
- `ParticleEffect.network(pointerMode:, connectPointer:)`: the pointer can gather or stir the dots instead of pushing them, and be joined to the dots around it by lines (the particles.js "grab" look).

**New in the engine**

- Pointer modes. `ParticleInteraction(mode: PointerMode.attract)` gathers the particles within reach around a finger or the cursor and they follow it; `PointerMode.swirl` sweeps them into orbit; `PointerMode.repel` is the push it always was. `strength` sets the pull, and the forces run on the engine clock: the same at any frame rate, slowed by `timeScale`, still while `paused`.
- `ParticleInteraction.connectPointer` draws lines from the pointer to the particles near it, styled by `connectionStyle`. `const ParticleInteraction.none(enableHover: true, connectPointer: true)` draws the lines and moves nothing.
- `Flock`: the boids algorithm for any particle list — `Particles(onTick: flock.update, ...)`. Separation, alignment, cohesion, a perception radius, speed limits, wandering, a point to avoid and wrap-around worlds; neighbours are found through a uniform grid, so 2,000 birds take about a millisecond a frame. Every setting can change while it runs.
- Springs. Give a particle a `target` and `ParticlePhysics(spring: 40)` pulls it there, critically damped by default (`springDamping` below 1 wobbles first). Assign new targets and the particles morph: this is what `ParticleEffect.text` is built on.
- `Particles.restitution`: how much speed a particle keeps when it bounces off an edge. Below 1 a scene with gravity comes to rest — bounces get lower, sliding slows, and what has settled stops turning.
- `Particle.alignToVelocity` keeps a particle turned to face where it is going: rain, comets, arrows, birds.
- `Particles.onTick(particles, deltaTime)` runs every frame after the particles have moved, for forces and rules of your own.
- The list given to `Particles` is live, with or without an emitter: add, remove or replace entries while the scene runs. Added particles are scattered like the rest, or released by the emitter in their turn.
- `BurstEmitter.onParticleExpired` (also on `Emitter.burst`): set off another burst where a particle burns out.
- `Particles.simulateWhenHidden`. A `Particles` that is not being painted — scrolled out of a list, offstage — now stops simulating; pass `true` to keep it going.
- Trails are sampled on a clock of their own (64 times a second), so a trail is as long at 120 Hz as at 60 Hz.

**Faster**

Measured with the benchmark app in the repository (profile mode, Apple M4 Pro, macOS, 1280×800 at 2x, 120 Hz), UI + GPU time per frame, against the same scene drawn the way 3.5 drew it:

- Connection lines are drawn as textured quads, all of them in one call, each with its own color and exact fade. A network of 1,000 dots went from 7.8 ms to 1.3 ms (GPU time from 7.0 ms to 0.5 ms). Networks whose particles differ in color, which used to cost a draw call per line, are batched too.
- `ImageParticle`s and `TextParticle`s are batched: 32 or more in a row — any mix of images, emoji and sizes — are drawn in one call from a shared atlas. 1,000 image particles went from 4.7 ms to 0.2 ms; emoji gain about as much. An image joins the atlas when its outermost pixels are transparent (a sprite with a margin) and it is at most 512 px.
- Circles, rectangles and confetti: the painter finds its runs in one pass and writes straight into the batch, which takes about a fifth off 20,000 circles (now 1.2 ms).
- With a `clipBehavior`, particles and lines wholly outside the canvas are not drawn at all.
- A scene that is out of sight stops its clock: no simulation and no frames are scheduled until it is seen again.
- The images every scene shares (the sprite sheet, the pictures of text) are given back when the platform reports memory pressure, and a scene's image atlas goes with the scene.

**Fixed**

- The package did not compile on Flutter 3.27, the oldest version its pubspec allows: it took an annotation from a Flutter library that only newer versions export it from. The annotation now comes from `package:meta` (which Flutter itself depends on), and the minimum version is checked on every change.
- A recycling `Emitter` placed more than a few pixels outside the canvas never showed a particle: they were recycled before they came into view. A particle is now recycled only when it is outside and not on its way in.
- A scene that starts `paused` drew no connection lines (this hit `ParticleEffect.network(paused: MediaQuery.disableAnimationsOf(context))`), and a tap that moved particles in a paused scene left the old lines behind.
- A particle that starts over after its `lifetime` no longer pops into view: it used to begin up to 15 % into its life, skipping the start of a fade-in.
- A particle recycled at the edge showed the color, size and opacity of its old life for one frame.
- Burst particles lost the `rotation` their factory gave them (hearts and emoji popped by a controller were all upright).
- `RadialBurst` with `particleCount: 1` always fired to the right.
- Batched drawing, where it did not look like drawing one by one: long thin rectangles (rain streaks) had jagged sides, confetti with a large `cornerRadius` came out as barely rounded squares, a glow much tighter than its circle came out wide, and blend modes that act on transparent pixels (`src`, `srcIn`, `modulate`, …) darkened what lay under a sprite's corners. Such particles are now left out of the batch and drawn the ordinary way.
- A circle of radius 0 with a glow threw while painting — `ParticleEffect.fire(scale: 0)` did — and what a failed paint left behind was drawn by the next `Particles` widget.
- One particle at a position that is not a number emptied the batch it was in.
- More than 256 different pieces of text on screen (a color or size per particle) had every one of them laid out and drawn again on every frame.
- Colors outside sRGB (display P3) were batched without being converted.
- A running effect ignored some option changes: a `wind` turned round to the same strength (`62.5` to `-62.5`) left snow, rain and petals drifting the old way.
- `ParticleEffect.fire`, `.embers` and the stream of `.hearts` showed nothing when they were built `paused`. They now show a still scene, which is what `paused: MediaQuery.disableAnimationsOf(context)` is after.
- Particles put into a running list in the place of others — the list cleared and filled again, an entry replaced — were left in the top-left corner instead of being scattered like added ones.
- With `BoundType.bounce`, a particle that was outside an edge but already on its way back in (after a resize) was turned round and sent out again.
- Confetti `shapes` built inline in `build` are compared by outline, so a rebuild with the same shapes changes nothing and different shapes of the same count are noticed.

**Changed**

- With `BoundType.bounce` a particle turns around when its side, not its middle, reaches an edge, so it stays inside the canvas whole (the network preset's dots, bouncing balls). Shapes report their size through the new `Particle.bodySize`; a custom shape that does not override it bounces on its middle as before.
- `ParticleEffect.fireworks()` without a controller sends its shells up on rockets, so the first burst comes about half a second later than before. `rockets: false` restores the old show.
- A `Particles` widget that is not painted stops simulating (see `simulateWhenHidden`). Bursts asked for while it is out of sight do not pile up: the latest one fires when it is seen again.
- With an `Emitter`, the canvas follows edits made to the particle list after the scene has started; in 3.5 it kept showing the particles it had released.
- Connection lines fade exactly with distance where they used to fade in sixteen steps, so long, faint lines look a little smoother. `batched: false` draws lines as 3.5 did.
- `Particle` has new members — `target`, `alignToVelocity`, `bodySize` — and `ParticlePhysics` has `spring`, `springDamping` and `applySpring`. A subclass of your own that already declares a member with one of these names has to rename it.
- `ParticleEffect` asserts that `speed` and `scale` are finite and not negative. A negative `speed` used to fail further down, with a message about `timeScale`.
- Right after it starts over, a particle's `age` can be slightly negative: it waits that long at its start-of-life look, so that particles created together drift apart in time.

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
