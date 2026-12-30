import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:particles_flutter/src/component/particle/circular_particle.dart';
import 'package:particles_flutter/src/component/particle/confetti_particle.dart';
import 'package:particles_flutter/src/component/particle/image_particle.dart';
import 'package:particles_flutter/src/component/particle/particle.dart';
import 'package:particles_flutter/src/component/particle/path_particle.dart';
import 'package:particles_flutter/src/component/particle/round_rectangular_particle.dart';
import 'package:particles_flutter/src/component/particle/text_particle.dart';
import 'package:particles_flutter/src/component/particle_line.dart';
import 'package:particles_flutter/src/particles_engine.dart';
import 'package:particles_flutter/src/utils/bound_type.dart';
import 'package:particles_flutter/src/utils/burst_emitter.dart';
import 'package:particles_flutter/src/utils/burst_pattern.dart';
import 'package:particles_flutter/src/utils/emitter.dart';
import 'package:particles_flutter/src/utils/flocking.dart';
import 'package:particles_flutter/src/utils/interactivity.dart';
import 'package:particles_flutter/src/utils/particle_lifetime.dart';
import 'package:particles_flutter/src/utils/particle_physics.dart';

part 'effect_ambient.dart';
part 'effect_fireworks.dart';
part 'effect_shape.dart';
part 'effect_trail.dart';
part 'particle_overlay.dart';

/// How [ParticleEffect.confetti] launches its paper.
enum ConfettiStyle {
  /// Two cannons in the bottom corners fire up and across the canvas — the
  /// classic "payment successful" celebration.
  cannons,

  /// One pop in all directions from [ParticleEffect.origin] (or from the
  /// point passed to `controller.trigger(at: ...)`).
  burst,

  /// A shower: paper drifts down from above the top edge for a few seconds.
  rain,
}

enum _EffectKind {
  snow,
  rain,
  starfield,
  shootingStars,
  fireflies,
  sparkles,
  bubbles,
  embers,
  fire,
  petals,
  hearts,
  confetti,
  fireworks,
  network,
  emoji,
  images,
  text,
  shape,
  swarm,
  bokeh,
  smoke,
  warp,
  trail,
}

/// Ready-made particle effects in one line: snow, rain, confetti, fireworks,
/// fire, smoke, a starfield, shooting stars, a warp-speed star tunnel,
/// fireflies, sparkles, bokeh lights, bubbles, embers, petals, hearts, a
/// connected particle network, a flock of birds, text and shapes made of
/// particles, a sparkling pointer trail, floating emoji and your own
/// images.
///
/// Wrap any widget to decorate it — the effect is drawn over the [child]
/// and never blocks its taps:
///
/// ```dart
/// import 'package:flutter/material.dart';
/// import 'package:particles_flutter/particles_flutter.dart';
///
/// ParticleEffect.snow(
///   child: Scaffold(body: Center(child: Text('Let it snow'))),
/// )
/// ```
///
/// Without a [child], an effect fills the space its parent gives it and
/// draws only the particles (no background), so it can be a layer in a
/// [Stack]:
///
/// ```dart
/// Stack(
///   children: [
///     const Positioned.fill(child: ColoredBox(color: Color(0xFF0B1026))),
///     const Positioned.fill(child: ParticleEffect.starfield()),
///     Center(child: Text('Hello')),
///   ],
/// )
/// ```
///
/// Effects never absorb pointer events (except a [ParticleEffect.network]
/// that is not wrapped around a child, which reacts to the pointer unless
/// `interactive: false`), so widgets underneath stay tappable. The effects
/// that follow the pointer — [ParticleEffect.text], [ParticleEffect.shape],
/// [ParticleEffect.swarm] and [ParticleEffect.trail] — only watch it go by.
///
/// ## Confetti and fireworks on demand
///
/// The shortest way to celebrate is [showConfetti], which plays confetti
/// over the whole screen and cleans up after itself:
///
/// ```dart
/// FilledButton(
///   onPressed: () => showConfetti(context), // 🎉
///   child: const Text('Pay'),
/// )
/// ```
///
/// To keep the effect in your own layout, give it a controller:
///
/// ```dart
/// final confetti = BurstEmitterController();
///
/// ParticleEffect.confetti(
///   controller: confetti,
///   autoPlay: false,
///   child: Center(
///     child: FilledButton(
///       onPressed: confetti.trigger,
///       child: const Text('Pay'),
///     ),
///   ),
/// )
/// ```
///
/// ## Common options
///
/// * [child] — a widget to decorate; [behind] draws the effect under it.
/// * [count] — how many particles. Defaults to a density that suits the
///   size of the widget.
/// * [colors] — the palette. Each effect has a sensible default.
/// * [speed] — time multiplier; `0.5` is half speed.
/// * [scale] — particle size multiplier.
/// * [paused] — freeze the effect (it stops scheduling frames).
/// * [seed] — make the effect reproducible, e.g. for golden tests.
///
/// Need something the presets don't cover? Use the [Particles] widget
/// directly — every effect here is built from the same public API.
class ParticleEffect extends StatefulWidget {
  /// Falling snow with depth: near flakes are bigger, brighter and faster.
  ///
  /// [wind] blows the flakes sideways (px/s; negative blows left).
  ///
  /// ```dart
  /// const ParticleEffect.snow()
  /// ```
  const ParticleEffect.snow({
    Key? key,
    double wind = 0,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.snow,
          key: key,
          wind: wind,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// Rain streaks. [wind] slants the rain (px/s; negative slants left).
  ///
  /// ```dart
  /// const ParticleEffect.rain(wind: -120)
  /// ```
  const ParticleEffect.rain({
    Key? key,
    double wind = 0,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.rain,
          key: key,
          wind: wind,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// A night sky of softly twinkling, slowly drifting stars.
  ///
  /// ```dart
  /// const ParticleEffect.starfield()
  /// ```
  const ParticleEffect.starfield({
    Key? key,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.starfield,
          key: key,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// Shooting stars: every few seconds a bright streak crosses the sky and
  /// burns out. Layer it over [ParticleEffect.starfield] for a full night
  /// sky.
  ///
  /// [count] is how many streaks can be in the sky at the same time.
  ///
  /// ```dart
  /// const ParticleEffect.shootingStars()
  /// ```
  const ParticleEffect.shootingStars({
    Key? key,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.shootingStars,
          key: key,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// Glowing fireflies that wander, pulse in and fade away.
  ///
  /// ```dart
  /// const ParticleEffect.fireflies()
  /// ```
  const ParticleEffect.fireflies({
    Key? key,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.fireflies,
          key: key,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// Four-pointed sparkles that twinkle in and out all over the canvas —
  /// magic dust on a reward, a premium badge, a "new" highlight.
  ///
  /// ```dart
  /// const ParticleEffect.sparkles()
  /// ```
  const ParticleEffect.sparkles({
    Key? key,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.sparkles,
          key: key,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// Outlined bubbles drifting upward.
  ///
  /// ```dart
  /// const ParticleEffect.bubbles()
  /// ```
  const ParticleEffect.bubbles({
    Key? key,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.bubbles,
          key: key,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// Glowing embers rising from the bottom edge, cooling from yellow to
  /// deep red as they fade.
  ///
  /// ```dart
  /// const ParticleEffect.embers()
  /// ```
  const ParticleEffect.embers({
    Key? key,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.embers,
          key: key,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// Flames licking up from the bottom edge: soft, glowing puffs that add
  /// up to white-hot where they overlap and cool through orange to red as
  /// they rise. Size the widget to the fire you want — a narrow box is a
  /// campfire, the full width of a screen a wall of flame. Made for dark
  /// backgrounds.
  ///
  /// [colors], when given, is the gradient a flame cools through, hottest
  /// first.
  ///
  /// ```dart
  /// const ParticleEffect.fire()
  /// ```
  const ParticleEffect.fire({
    Key? key,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.fire,
          key: key,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// Petals tumbling down on the breeze: cherry blossom by default, autumn
  /// leaves with a palette of oranges and browns.
  ///
  /// [wind] carries the petals sideways (px/s; negative blows left).
  ///
  /// ```dart
  /// const ParticleEffect.petals()
  ///
  /// // Autumn leaves.
  /// const ParticleEffect.petals(
  ///   colors: [Color(0xFFD9772B), Color(0xFFB5541C), Color(0xFFE0A93B)],
  ///   scale: 1.4,
  /// )
  /// ```
  const ParticleEffect.petals({
    Key? key,
    double wind = 0,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.petals,
          key: key,
          wind: wind,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// Hearts floating up and fading — a like button, a live-stream reaction,
  /// a Valentine's screen.
  ///
  /// On its own it is a steady stream of hearts rising from the bottom
  /// edge. Pass a [controller] to pop a small cluster of hearts on demand
  /// instead: `controller.trigger()` pops at the bottom center,
  /// `controller.trigger(at: point)` pops at that point (e.g. the button
  /// that was tapped). To have both the stream and the pops, pass a
  /// controller and `autoPlay: true`.
  ///
  /// [count] is the number of hearts in the stream; [popCount] is how many
  /// each trigger pops.
  ///
  /// ```dart
  /// final likes = BurstEmitterController();
  ///
  /// ParticleEffect.hearts(controller: likes)
  ///
  /// // on every like:
  /// likes.trigger();
  /// ```
  const ParticleEffect.hearts({
    Key? key,
    BurstEmitterController? controller,
    bool? autoPlay,
    int popCount = 6,
    VoidCallback? onComplete,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.hearts,
          key: key,
          controller: controller,
          autoPlay: autoPlay ?? controller == null,
          popCount: popCount,
          onComplete: onComplete,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// A confetti celebration: tumbling paper that launches fast, slows in the
  /// air and flutters down.
  ///
  /// On its own it fires once as soon as it appears — put it on a success
  /// screen. Pass a [controller] to fire it when you say so instead:
  /// `controller.trigger()` on a button press, a completed purchase, a new
  /// high score. With [ConfettiStyle.burst], `controller.trigger(at: point)`
  /// pops at that point. (`autoPlay: true` with a controller does both.)
  ///
  /// [count] is the number of pieces per volley. [shapes] cuts the paper
  /// into stars, hearts or any other path. [onComplete] is called when the
  /// last piece of a volley has gone.
  ///
  /// ```dart
  /// final confetti = BurstEmitterController();
  ///
  /// ParticleEffect.confetti(controller: confetti)
  ///
  /// // later, whenever there is something to celebrate:
  /// confetti.trigger();
  /// ```
  ///
  /// To fire confetti over the whole screen without adding a widget to your
  /// layout, call [showConfetti].
  const ParticleEffect.confetti({
    Key? key,
    BurstEmitterController? controller,
    bool? autoPlay,
    ConfettiStyle style = ConfettiStyle.cannons,
    Alignment origin = const Alignment(0, -0.2),
    List<Path>? shapes,
    VoidCallback? onComplete,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.confetti,
          key: key,
          controller: controller,
          autoPlay: autoPlay ?? controller == null,
          style: style,
          origin: origin,
          shapes: shapes,
          onComplete: onComplete,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// A fireworks show: rockets climb from the bottom edge and burst at
  /// random points in the upper part of the canvas, in a different color
  /// each time.
  ///
  /// On its own the show runs by itself. Pass a [controller] to launch
  /// shells yourself instead: `controller.trigger()` fires one at a random
  /// spot, `controller.trigger(at: point)` fires one exactly there (e.g.
  /// where the user tapped). For a running show *and* shells on demand,
  /// pass a controller and `autoPlay: true`.
  ///
  /// [rockets] says whether a shell is carried up by a rocket with a short
  /// trail, bursting where the rocket burns out. Left alone, the show
  /// launches rockets and a shell fired through the [controller] bursts at
  /// once, so that a tap is answered straight away. `rockets: true` sends a
  /// rocket for those too: it flies to the point given to `trigger(at:)`
  /// and bursts exactly there, a little under a second later.
  /// `rockets: false` has every shell simply appear in the sky.
  ///
  /// [count] is the number of sparks per shell. Without the automatic show,
  /// [onComplete] is called when the last spark of a shell has gone.
  ///
  /// ```dart
  /// const ParticleEffect.fireworks()
  /// ```
  const ParticleEffect.fireworks({
    Key? key,
    BurstEmitterController? controller,
    bool? autoPlay,
    bool? rockets,
    VoidCallback? onComplete,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.fireworks,
          key: key,
          controller: controller,
          autoPlay: autoPlay ?? controller == null,
          rockets: rockets,
          onComplete: onComplete,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// Drifting dots joined by lines when they come close — the classic
  /// "particle network" / constellation background.
  ///
  /// With [interactive] (the default) taps and the mouse cursor push the
  /// dots away; the effect then takes tap gestures on its area, so set
  /// `interactive: false` when it sits *above* tappable widgets. Wrapped
  /// around a `child`, the dots only react when they are `behind` it (and
  /// only where the child lets the pointer through): painted over the
  /// child they leave every tap to it.
  ///
  /// [pointerMode] chooses what the pointer does instead of pushing —
  /// gather the dots or stir them — and [connectPointer] joins the pointer
  /// to the dots around it with lines of its own, the "grab" look:
  ///
  /// ```dart
  /// const ParticleEffect.network()
  /// const ParticleEffect.network(connectPointer: true)
  /// const ParticleEffect.network(pointerMode: PointerMode.attract)
  /// ```
  const ParticleEffect.network({
    Key? key,
    bool interactive = true,
    PointerMode pointerMode = PointerMode.repel,
    bool connectPointer = false,
    Color? lineColor,
    double connectDistance = 130,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.network,
          key: key,
          interactive: interactive,
          pointerMode: pointerMode,
          connectPointer: connectPointer,
          lineColor: lineColor,
          connectDistance: connectDistance,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// Emoji (or any short strings) drifting down the canvas, or floating up
  /// with [rising] — hearts on a like button, 🎉 on a win, 🍂 in autumn.
  ///
  /// Pass a [controller] for reactions on demand instead:
  /// `controller.trigger()` pops a few emoji from the bottom center and
  /// `controller.trigger(at: point)` from that point; they float up and
  /// fade. (`autoPlay: true` with a controller keeps the drifting emoji as
  /// well.) [count] is the number of drifting emoji; [popCount] is how many
  /// each trigger pops.
  ///
  /// ```dart
  /// const ParticleEffect.emoji(emojis: ['❤️', '💖', '✨'], rising: true)
  /// ```
  const ParticleEffect.emoji({
    Key? key,
    required List<String> emojis,
    bool rising = false,
    TextStyle? textStyle,
    BurstEmitterController? controller,
    bool? autoPlay,
    int popCount = 5,
    VoidCallback? onComplete,
    int? count,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.emoji,
          key: key,
          emojis: emojis,
          rising: rising,
          textStyle: textStyle,
          controller: controller,
          autoPlay: autoPlay ?? controller == null,
          popCount: popCount,
          onComplete: onComplete,
          count: count,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// Your own images drifting down the canvas, or floating up with
  /// [rising] — leaves, snowflakes, coins, a logo.
  ///
  /// [images] takes any [ImageProvider] (`AssetImage`, `NetworkImage`, …);
  /// the effect loads them and appears once they are ready. Each particle
  /// picks one at random. [imageSize] is the length of an image's longer
  /// side in logical pixels (nearer particles are drawn a little bigger,
  /// farther ones smaller).
  ///
  /// ```dart
  /// const ParticleEffect.images(
  ///   images: [AssetImage('assets/leaf.png'), AssetImage('assets/acorn.png')],
  /// )
  /// ```
  const ParticleEffect.images({
    Key? key,
    required List<ImageProvider> images,
    bool rising = false,
    double imageSize = 28,
    int? count,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.images,
          key: key,
          images: images,
          rising: rising,
          imageSize: imageSize,
          count: count,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// A word or a short line written in particles. They fly in from all
  /// over the canvas, settle on the letters and hold them, shimmering very
  /// slightly; the pointer or a finger scatters the ones it comes near, and
  /// they flow back when it has gone. Use it for a hero title, a splash
  /// screen, a countdown, a "thank you".
  ///
  /// When [text] changes, the same particles rearrange themselves into the
  /// new word — nothing restarts, so a counter or a rotating headline
  /// morphs from one value to the next.
  ///
  /// The letters are as large as fits the widget unless [fontSize] sets
  /// their size. [fontWeight] (bold by default: heavy letters hold more
  /// particles), [fontFamily] and [textStyle] choose the typeface, which is
  /// the platform's default font otherwise, and [alignment] places the word
  /// in the widget. [colors] run through the word from left to right as a
  /// gradient. `interactive: false` makes the particles ignore the pointer.
  ///
  /// [count] is the number of particles the word is made of; by default it
  /// follows the size of the letters. Nothing is drawn for the instant it
  /// takes to turn the text into points.
  ///
  /// ```dart
  /// const ParticleEffect.text(text: 'HELLO')
  /// ```
  const ParticleEffect.text({
    Key? key,
    required String text,
    double? fontSize,
    FontWeight? fontWeight,
    String? fontFamily,
    TextStyle? textStyle,
    Alignment alignment = Alignment.center,
    bool interactive = true,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.text,
          key: key,
          text: text,
          fontSize: fontSize,
          fontWeight: fontWeight,
          fontFamily: fontFamily,
          textStyle: textStyle,
          alignment: alignment,
          interactive: interactive,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// An icon or an image drawn in particles, which behave as in
  /// [ParticleEffect.text]: they fly in, hold the shape, scatter from the
  /// pointer and flow back, and rearrange themselves when the [icon] or
  /// [image] changes. Use it for a logo reveal, a mascot, a big status
  /// icon.
  ///
  /// Give either an [icon] (any `IconData`) or an [image] (any
  /// [ImageProvider]; its transparent parts stay empty). An image keeps
  /// its own colors unless [colors] is given; an icon takes [colors], as a
  /// gradient from left to right.
  ///
  /// [size] is the height of the icon, or the longer side of the image, in
  /// logical pixels; left out, the shape is as large as fits the widget
  /// comfortably. [alignment] places it. [count] is the number of
  /// particles; by default it follows the size of the shape.
  ///
  /// ```dart
  /// const ParticleEffect.shape(icon: Icons.favorite)
  ///
  /// const ParticleEffect.shape(image: AssetImage('assets/logo.png'))
  /// ```
  const ParticleEffect.shape({
    Key? key,
    IconData? icon,
    ImageProvider? image,
    double? size,
    Alignment alignment = Alignment.center,
    bool interactive = true,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.shape,
          key: key,
          icon: icon,
          image: image,
          shapeSize: size,
          alignment: alignment,
          interactive: interactive,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// A flock: small darts that fly in groups, turn together, split up and
  /// find each other again — starlings at dusk, a shoal of fish. They leave
  /// by one edge and come back by the opposite one, and part around the
  /// pointer (unless `interactive: false`). A lively background that never
  /// repeats.
  ///
  /// The flocking itself is the public [Flock] class; use it with
  /// [Particles] for a flock of your own shapes and rules.
  ///
  /// ```dart
  /// const ParticleEffect.swarm()
  /// ```
  const ParticleEffect.swarm({
    Key? key,
    bool interactive = true,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.swarm,
          key: key,
          interactive: interactive,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// Bokeh: large, soft, out-of-focus lights that drift slowly and glow
  /// brighter and dimmer, adding up where they overlap. A calm, premium
  /// background for a login page, a paywall, a music player. Made for dark
  /// backgrounds.
  ///
  /// ```dart
  /// const ParticleEffect.bokeh()
  /// ```
  const ParticleEffect.bokeh({
    Key? key,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.bokeh,
          key: key,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// Smoke: soft grey puffs that rise, spread out and fade as they climb,
  /// leaning a little to one side. It is painted normally, not as light,
  /// so it shows on dark and on light backgrounds alike.
  ///
  /// Left alone, the smoke rises from the whole bottom edge. Give an
  /// [origin] for a plume from one spot instead — a chimney, a candle that
  /// has just been blown out, a cup of coffee — and [spread] for how wide
  /// that spot is, as a fraction of the widget's width. [wind] is the
  /// sideways drift in px/s (negative drifts left).
  ///
  /// ```dart
  /// const ParticleEffect.smoke()
  ///
  /// // A plume from a point a third of the way up.
  /// const ParticleEffect.smoke(origin: Alignment(0, 0.3))
  /// ```
  const ParticleEffect.smoke({
    Key? key,
    Alignment? origin,
    double? spread,
    double wind = 12,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.smoke,
          key: key,
          origin: origin ?? Alignment.bottomCenter,
          spread: spread ?? (origin == null ? 1 : 0.12),
          wind: wind,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// The jump to light speed: stars streak outward from a point, slow and
  /// faint near it, fast and bright toward the edges, each drawing a trail.
  /// A loading screen, a launch, a "here we go".
  ///
  /// [speed] is how fast the ship flies: around `0.3` the stars drift by as
  /// dots, at `1` they are short streaks and from `3` up they are the long
  /// lines of hyperspace. A change of [speed] is eased in, so raising it
  /// feels like accelerating. [origin] is the point the stars come from.
  ///
  /// ```dart
  /// const ParticleEffect.warp()
  /// ```
  const ParticleEffect.warp({
    Key? key,
    Alignment origin = Alignment.center,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.warp,
          key: key,
          origin: origin,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  /// A sparkling trail behind the pointer or a finger: glints and glowing
  /// dust appear where it moves and fade behind it — a magic cursor, a
  /// wand, drawing with light. Nothing is drawn (and no frame is scheduled)
  /// while the pointer rests.
  ///
  /// The effect only watches the pointer: every tap, drag and scroll still
  /// reaches the widgets under it, so it can cover a whole page. Wrap the
  /// page with it, or lay it over the page in a [Stack].
  ///
  /// [count] is how many glints can be on screen at once.
  ///
  /// ```dart
  /// ParticleEffect.trail(child: MyPage())
  /// ```
  const ParticleEffect.trail({
    Key? key,
    int? count,
    List<Color>? colors,
    double speed = 1,
    double scale = 1,
    bool paused = false,
    int? seed,
    double? width,
    double? height,
    Widget? child,
    bool behind = false,
  }) : this._(
          _EffectKind.trail,
          key: key,
          count: count,
          colors: colors,
          speed: speed,
          scale: scale,
          paused: paused,
          seed: seed,
          width: width,
          height: height,
          child: child,
          behind: behind,
        );

  const ParticleEffect._(
    this._kind, {
    super.key,
    this.count,
    this.colors,
    this.wind = 0,
    this.speed = 1,
    this.scale = 1,
    this.paused = false,
    this.seed,
    this.width,
    this.height,
    this.child,
    this.behind = false,
    this.controller,
    this.autoPlay = false,
    this.popCount = 6,
    this.onComplete,
    this.style = ConfettiStyle.cannons,
    this.origin = Alignment.center,
    this.shapes,
    this.interactive = false,
    this.pointerMode = PointerMode.repel,
    this.connectPointer = false,
    this.lineColor,
    this.connectDistance = 130,
    this.emojis = const [],
    this.rising = false,
    this.textStyle,
    this.images = const [],
    this.imageSize = 28,
    this.rockets,
    this.text = '',
    this.fontSize,
    this.fontWeight,
    this.fontFamily,
    this.alignment = Alignment.center,
    this.icon,
    this.image,
    this.shapeSize,
    this.spread = 1,
  })  : assert(count == null || count >= 0, 'count cannot be negative'),
        // Checked here, under the names the caller wrote: left to the
        // engine they fail as a `timeScale`, or in the middle of a frame.
        // (Written as comparisons, which a const constructor can evaluate
        // and which a NaN never passes.)
        assert(
          speed >= 0 && speed < double.infinity,
          'speed must be finite and cannot be negative',
        ),
        assert(
          scale >= 0 && scale < double.infinity,
          'scale must be finite and cannot be negative',
        ),
        assert(popCount >= 0, 'popCount cannot be negative'),
        assert(fontSize == null || fontSize > 0, 'fontSize must be positive'),
        assert(shapeSize == null || shapeSize > 0, 'size must be positive'),
        assert(spread >= 0, 'spread cannot be negative'),
        assert(
          _kind != _EffectKind.shape || (icon == null) != (image == null),
          'ParticleEffect.shape needs either an icon or an image',
        );

  final _EffectKind _kind;

  /// Whether the effect watches the pointer go by (without taking any of
  /// its events).
  bool get _followsPointer => switch (_kind) {
        _EffectKind.trail => true,
        _EffectKind.text ||
        _EffectKind.shape ||
        _EffectKind.swarm =>
          interactive,
        _ => false,
      };

  /// Number of particles. For [ParticleEffect.confetti] it is the number of
  /// pieces per volley, for [ParticleEffect.fireworks] the sparks per shell,
  /// for [ParticleEffect.trail] the glints that can be on screen at once.
  /// `null` picks a count that suits the size of the widget (or, for
  /// [ParticleEffect.text] and [ParticleEffect.shape], of the shape).
  final int? count;

  /// Colors to pick from. `null` uses the effect's default palette.
  final List<Color>? colors;

  /// Sideways push in px/s for [ParticleEffect.snow], [ParticleEffect.rain],
  /// [ParticleEffect.petals] and [ParticleEffect.smoke]. Negative blows to
  /// the left.
  final double wind;

  /// Time multiplier: `0.5` plays at half speed, `2` at double speed. For
  /// [ParticleEffect.warp] it is how fast the stars fly.
  final double speed;

  /// Particle size multiplier.
  final double scale;

  /// Freezes the effect. While paused it schedules no frames.
  ///
  /// A paused [ParticleEffect.text] or [ParticleEffect.shape] is shown
  /// assembled and at rest. A stream that starts out paused —
  /// [ParticleEffect.smoke], [ParticleEffect.fire], [ParticleEffect.embers],
  /// drifting [ParticleEffect.hearts] — shows a still of itself as it would
  /// look after running for a while, not an empty canvas.
  final bool paused;

  /// Seed for the random number generator. Set it to get the exact same
  /// effect every run (useful for golden tests); leave `null` for variety.
  final int? seed;

  /// Width in logical pixels. `null` (or `double.infinity`) fills the width
  /// offered by the parent. Ignored when a [child] is given.
  final double? width;

  /// Height in logical pixels. `null` (or `double.infinity`) fills the
  /// height offered by the parent. Ignored when a [child] is given.
  final double? height;

  /// A widget to decorate with the effect.
  ///
  /// The effect takes the size of the child and is drawn over it without
  /// blocking its taps — or under it with [behind]. Without a child the
  /// effect fills its parent.
  final Widget? child;

  /// Whether the effect is drawn under the [child] instead of over it.
  ///
  /// Use it for backgrounds such as [ParticleEffect.starfield] or
  /// [ParticleEffect.network]. The child must then leave its own background
  /// transparent, or it will cover the particles.
  final bool behind;

  /// Fires [ParticleEffect.confetti], [ParticleEffect.fireworks],
  /// [ParticleEffect.hearts] and [ParticleEffect.emoji] on demand: call
  /// `controller.trigger()` (or `trigger(at: point)`).
  final BurstEmitterController? controller;

  /// Whether the effect plays by itself: [ParticleEffect.confetti] fires
  /// once when it first appears, the [ParticleEffect.fireworks] show runs,
  /// [ParticleEffect.hearts] and [ParticleEffect.emoji] keep drifting.
  ///
  /// Defaults to `true` without a [controller] and to `false` with one: a
  /// controller means "I will say when". Pass it explicitly to have both.
  final bool autoPlay;

  /// How many hearts ([ParticleEffect.hearts]) or emoji
  /// ([ParticleEffect.emoji]) each `controller.trigger()` pops.
  final int popCount;

  /// Called when an on-demand effect has finished: the last particle fired
  /// by a volley, shell or pop has disappeared and nothing else is queued.
  ///
  /// Use it to move on once a celebration is over. It is never called
  /// while a [ParticleEffect.fireworks] show is running by itself.
  final VoidCallback? onComplete;

  /// How [ParticleEffect.confetti] launches. See [ConfettiStyle].
  final ConfettiStyle style;

  /// Where a [ConfettiStyle.burst] pops, where [ParticleEffect.smoke] rises
  /// from and where the stars of [ParticleEffect.warp] come from, as an
  /// alignment within the widget.
  final Alignment origin;

  /// Shapes for [ParticleEffect.confetti] to cut its paper into instead of
  /// rectangles; every piece picks one at random. The paths must be
  /// centered on the origin — `ParticlePaths` has stars, hearts and more.
  /// The list can be built inline in `build`: the next volley is cut into
  /// other shapes only when the shapes themselves are different.
  ///
  /// ```dart
  /// ParticleEffect.confetti(
  ///   shapes: [ParticlePaths.star(radius: 7), ParticlePaths.heart(radius: 7)],
  /// )
  /// ```
  final List<Path>? shapes;

  /// Whether the pointer moves the particles: taps and the mouse cursor
  /// push the dots of [ParticleEffect.network] around, scatter the
  /// particles of [ParticleEffect.text] and [ParticleEffect.shape], and
  /// part the flock of [ParticleEffect.swarm].
  final bool interactive;

  /// What the pointer does to the dots of [ParticleEffect.network] while
  /// it is [interactive]: push them away (the default), gather them, or
  /// stir them.
  final PointerMode pointerMode;

  /// Whether [ParticleEffect.network] draws lines from the pointer to the
  /// dots within [connectDistance] of it, while it is [interactive].
  final bool connectPointer;

  /// Line color for [ParticleEffect.network]. `null` derives a translucent
  /// color from the first of [colors].
  final Color? lineColor;

  /// Dots of [ParticleEffect.network] closer than this many pixels are
  /// joined by a line.
  final double connectDistance;

  /// The strings [ParticleEffect.emoji] draws, picked at random.
  final List<String> emojis;

  /// Whether [ParticleEffect.emoji] and [ParticleEffect.images] float up
  /// instead of falling.
  final bool rising;

  /// Text style merged into every [ParticleEffect.emoji] glyph — use it to
  /// pick a font family or weight. For [ParticleEffect.text] it supplies
  /// whatever [fontSize], [fontWeight] and [fontFamily] leave open: letter
  /// spacing, italics, a font from a package. (Its color is not used.)
  final TextStyle? textStyle;

  /// The images [ParticleEffect.images] draws, picked at random.
  final List<ImageProvider> images;

  /// Length in logical pixels of the longer side of a
  /// [ParticleEffect.images] particle, before [scale].
  final double imageSize;

  /// Whether a shell of [ParticleEffect.fireworks] is carried up from the
  /// bottom edge by a rocket and bursts where the rocket burns out.
  ///
  /// `null` (the default) launches rockets in the automatic show and lets
  /// shells fired through the [controller] burst at once. `true` sends a
  /// rocket for every shell, `false` for none.
  final bool? rockets;

  /// The word or short line [ParticleEffect.text] writes in particles. A
  /// `\n` starts a new line.
  ///
  /// Particles suit a word or a few: a line of hundreds of characters is
  /// no longer legible, and one of thousands draws nothing at all.
  final String text;

  /// Font size of [ParticleEffect.text] in logical pixels. `null` makes
  /// the text as large as fits the widget.
  final double? fontSize;

  /// Font weight of [ParticleEffect.text]. `null` uses the weight of
  /// [textStyle], or a heavy bold.
  final FontWeight? fontWeight;

  /// Font family of [ParticleEffect.text]. `null` uses the family of
  /// [textStyle], or the platform's default font.
  final String? fontFamily;

  /// Where the text of [ParticleEffect.text] or the shape of
  /// [ParticleEffect.shape] sits in the widget.
  final Alignment alignment;

  /// The icon [ParticleEffect.shape] draws in particles.
  final IconData? icon;

  /// The image [ParticleEffect.shape] draws in particles.
  final ImageProvider? image;

  /// Size of [ParticleEffect.shape] in logical pixels: the height of the
  /// icon, or the longer side of the image. `null` makes the shape as
  /// large as fits the widget comfortably.
  final double? shapeSize;

  /// How wide the source of [ParticleEffect.smoke] is, as a fraction of
  /// the widget's width: `1` is a bed of smoke along a whole edge, `0.1` a
  /// chimney.
  final double spread;

  @override
  State<ParticleEffect> createState() => _ParticleEffectState();
}

/// Everything a preset hands to the [Particles] engine.
class _Scene {
  _Scene({
    this.particles = const [],
    this.boundType = BoundType.None,
    this.physics,
    this.emitter,
    this.bursts = const [],
    this.connectDots = false,
    this.connectionStyle = const ConnectionStyle(),
    this.interaction,
    this.clipBehavior = Clip.none,
    this.blendMode = BlendMode.srcOver,
    this.onTick,
    this.onPointer,
    this.adapt,
    this.ownsSpeed = false,
    this.restsWhenIdle = false,
  });

  final List<Particle> particles;
  final BoundType boundType;
  final ParticlePhysics? physics;
  final Emitter? emitter;
  final List<BurstEmitter> bursts;
  final bool connectDots;
  final ConnectionStyle connectionStyle;
  final ParticleInteraction? interaction;
  final Clip clipBehavior;
  final BlendMode blendMode;

  /// Runs once a frame, after the engine has moved the particles.
  final void Function(List<Particle> particles, double deltaTime)? onTick;

  /// Told when the pointer moves over the effect: where it was (`null`
  /// when it has only just arrived) and where it is now.
  final void Function(Offset? from, Offset to)? onPointer;

  /// How the scene takes a changed option or canvas, when it knows better
  /// than the general way of [_ParticleEffectState._adapt].
  final _Scene Function(Size size)? adapt;

  /// Whether the scene applies [ParticleEffect.speed] itself. The engine
  /// then keeps running at its own pace.
  final bool ownsSpeed;

  /// Whether the engine may stop altogether while the scene has nothing
  /// to show (and is woken by the pointer).
  final bool restsWhenIdle;

  /// This scene, drawing [list] instead of its own particles.
  _Scene withParticles(List<Particle> list) => _Scene(
        particles: list,
        boundType: boundType,
        physics: physics,
        bursts: bursts,
        connectDots: connectDots,
        connectionStyle: connectionStyle,
        interaction: interaction,
        clipBehavior: clipBehavior,
        blendMode: blendMode,
        onTick: onTick,
        onPointer: onPointer,
        adapt: adapt,
        ownsSpeed: ownsSpeed,
        restsWhenIdle: restsWhenIdle,
      );
}

class _ParticleEffectState extends State<ParticleEffect> {
  _Scene? _scene;

  /// The canvas size and configuration [_scene] was built for.
  Size _sceneSize = Size.zero;
  List<Object?> _sceneConfig = const [];

  /// Whether the opening volley of an auto-playing confetti has been fired.
  /// It fires once per effect, not again when an option changes.
  bool _autoPlayed = false;
  int _generation = 0;
  Random _rng = Random();
  BurstEmitterController? _ownController;

  BurstEmitterController get _controller =>
      widget.controller ?? (_ownController ??= BurstEmitterController());

  /// Decoded [ParticleEffect.images], or `null` while they are loading.
  /// Owned by this state.
  List<ui.Image>? _images;
  int _imageRequest = 0;
  bool _imagesRequested = false;

  /// The size of the canvas right now, for the scenes that steer their
  /// particles every frame.
  Size _canvas = Size.zero;

  /// Where the pointer is on the screen while it is over the effect (or
  /// went down on it and is still down), or `null` when it is not. Only
  /// followed by the effects that react to it.
  Offset? _pointerGlobal;

  /// The same place in the effect's own coordinates, as of the last time
  /// it was worked out: see [_locatePointer].
  Offset? _pointer;

  /// Where the pointer has been pressed since the last frame.
  final List<Offset> _presses = [];

  /// The finger (or pressed mouse button) the effect is following. A
  /// second finger is left alone, or the effect would jump between them.
  int? _contact;

  /// The points of a [ParticleEffect.text] or [ParticleEffect.shape] and
  /// the particles sitting on them.
  _ShapeAssembly? _assembly;

  /// Where each rocket of [ParticleEffect.fireworks] took off and where it
  /// is going.
  final Expando<_Flight> _flights = Expando<_Flight>();

  /// How fast the stars of [ParticleEffect.warp] fly at the moment; it
  /// eases toward [ParticleEffect.speed].
  double _warpSpeed = 0;

  /// Whether a scene that rests when idle has nothing to show.
  bool _resting = true;

  bool get _isFormed =>
      widget._kind == _EffectKind.text || widget._kind == _EffectKind.shape;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Needs the ambient image configuration, so it cannot happen in
    // initState.
    if (!_imagesRequested) _loadImages();
  }

  @override
  void didUpdateWidget(ParticleEffect oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget._kind != widget._kind) {
      _assembly?.dispose();
      _assembly = null;
      _warpSpeed = 0;
      _resting = true;
    }
    if (oldWidget._kind != widget._kind || oldWidget.seed != widget.seed) {
      // A different effect, or a different roll of the dice: start over.
      _restart();
    }
    if (!widget._followsPointer) {
      _pointerGone();
      _contact = null;
      _presses.clear();
    }
    if (widget.paused && !oldWidget.paused) {
      // A text or shape that is paused is shown assembled and at rest,
      // wherever its particles were when the pause came.
      _assembly?.settle();
    }
    // Any other option that changed is picked up in build, where the scene
    // is adapted in place instead of being restarted.
    if (oldWidget._kind != widget._kind ||
        !listEquals(oldWidget.images, widget.images)) {
      _loadImages();
    }
  }

  @override
  void reassemble() {
    super.reassemble();
    _restart();
  }

  /// Throws the scene away; the next build makes a new one from scratch.
  void _restart() {
    _scene = null;
    _autoPlayed = false;
    _resting = true;
    _generation++;
  }

  @override
  void dispose() {
    _imageRequest++;
    _disposeImages();
    _assembly?.dispose();
    _assembly = null;
    super.dispose();
  }

  // --- The pointer ---------------------------------------------------------

  /// Lets the effect see the pointer over [child] without taking anything
  /// from it: every event still reaches whatever is under the effect.
  Widget _watchPointer(Widget child) {
    return MouseRegion(
      hitTestBehavior: HitTestBehavior.translucent,
      onExit: (_) => _pointerGone(),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerHover: (event) {
          if (_contact == null) _pointerMoved(event.position);
        },
        onPointerDown: (event) {
          _contact ??= event.pointer;
          if (event.pointer == _contact) _pointerPressed(event.position);
        },
        onPointerMove: (event) {
          if (event.pointer == _contact) _pointerMoved(event.position);
        },
        onPointerUp: (event) {
          if (event.pointer != _contact) return;
          _contact = null;
          // A mouse is still there after a click; a finger is not.
          if (event.kind != ui.PointerDeviceKind.mouse) _pointerGone();
        },
        onPointerCancel: (event) {
          if (event.pointer != _contact) return;
          _contact = null;
          _pointerGone();
        },
        child: child,
      ),
    );
  }

  /// Works out where the pointer is over the effect from where it is on
  /// the screen, and returns it: `null` when it is not over the effect.
  ///
  /// The one does not follow from the other for long. A page scrolled with
  /// the mouse wheel moves the effect under a pointer that stays where it
  /// is, and no pointer event says so; the scenes that are steered by the
  /// pointer therefore ask on every frame.
  Offset? _locatePointer() {
    final global = _pointerGlobal;
    if (global == null || !mounted) return _pointer = null;
    // The box as it was last laid out, which is the one the pointer was
    // tested against. (`context.size` would not do: it may not be asked
    // while a new layout is pending, and a child that scrolls can ask for
    // one between any two pointer events.)
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) {
      return _pointer = null;
    }
    final local = box.globalToLocal(global);
    return _pointer = (Offset.zero & box.size).contains(local) ? local : null;
  }

  /// The pointer is at [position] on the screen.
  void _pointerMoved(Offset position) {
    // Where it was, in the coordinates of this moment.
    final from = _locatePointer();
    _pointerGlobal = position;
    final to = _locatePointer();
    // A pointer that went down on the effect is followed wherever it is
    // dragged; once it is outside, it has left.
    if (to == null) {
      _pointerGone();
      return;
    }
    final scene = _scene;
    // A paused effect takes no notice (and must not save up what the
    // pointer did for later).
    if (scene == null || widget.paused) return;
    scene.onPointer?.call(from, to);
    _wake(scene);
  }

  void _pointerPressed(Offset position) {
    _pointerMoved(position);
    final at = _pointer;
    if (at != null && _isFormed && !widget.paused && _presses.length < 8) {
      _presses.add(at);
    }
  }

  void _pointerGone() {
    _pointerGlobal = null;
    _pointer = null;
  }

  /// Starts the engine of a scene that was resting — if the pointer has
  /// given it something to do. (Woken for nothing, it would never be told
  /// that it had finished, and would go on asking for frames.)
  void _wake(_Scene scene) {
    if (!scene.restsWhenIdle || !_resting || !mounted) return;
    if (scene.bursts.every((burst) => burst.isIdle)) return;
    setState(() => _resting = false);
  }

  /// A word or a shape has been turned into points (or has changed):
  /// build with it.
  void _formChanged() {
    if (mounted) setState(() {});
  }

  void _disposeImages() {
    final images = _images;
    _images = null;
    if (images == null) return;
    for (final image in images) {
      image.dispose();
    }
  }

  /// Loads [ParticleEffect.images]; the scene is built once they are in.
  Future<void> _loadImages() async {
    _imagesRequested = true;
    final request = ++_imageRequest;
    if (_images != null) {
      // The particles drawing the old images go with them.
      _restart();
      _disposeImages();
    }
    if (widget._kind != _EffectKind.images) return;
    final configuration = createLocalImageConfiguration(context);
    final loaded = <ui.Image>[];
    for (final provider in widget.images) {
      try {
        loaded.add(
          await ImageParticle.loadImage(provider, configuration: configuration),
        );
      } catch (error, stackTrace) {
        // One broken image should not take the whole effect down.
        FlutterError.reportError(FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'particles_flutter',
          context: ErrorDescription('while loading $provider for '
              'ParticleEffect.images'),
        ));
      }
      if (request != _imageRequest) {
        // Superseded (new images, or the widget is gone): hand back what
        // was loaded for this request.
        for (final image in loaded) {
          image.dispose();
        }
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      _images = loaded;
      _restart();
    });
  }

  /// The parts of the configuration that are baked into the scene.
  /// [ParticleEffect.speed] and [ParticleEffect.paused] are applied live.
  ///
  /// They are kept as the values they are and compared one by one
  /// ([_sameConfig]). A hash of them would be shorter, and is not enough
  /// to go by: on the Dart VM `Object.hash` does not see the sign of a
  /// number such as `62.5`, so a wind that has turned round, or a plume
  /// moved to the mirror image of its place, would pass for no change at
  /// all.
  ///
  /// The lists are copied, so that one changed in place counts as changed;
  /// paths, which have no value of their own, are stood in for by their
  /// outlines.
  static List<Object?> _configOf(ParticleEffect w) => [
        w._kind,
        w.count,
        w.colors?.toList(growable: false),
        w.wind,
        w.scale,
        w.seed,
        w.controller,
        w.autoPlay,
        w.style,
        w.origin,
        w.shapes?.map(_outlineOf).toList(growable: false),
        w.popCount,
        w.interactive,
        w.lineColor,
        w.connectDistance,
        w.emojis.toList(growable: false),
        w.rising,
        w.textStyle,
        w.images.toList(growable: false),
        w.imageSize,
        w.rockets,
        w.pointerMode,
        w.connectPointer,
        w.text,
        w.fontSize,
        w.fontWeight,
        w.fontFamily,
        w.alignment,
        w.icon,
        w.image,
        w.shapeSize,
        w.spread,
      ];

  /// Whether [a] and [b], both from [_configOf], hold the same values.
  static bool _sameConfig(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final one = a[i], other = b[i];
      final same = one is List<Object?> && other is List<Object?>
          ? listEquals(one, other)
          : one == other;
      if (!same) return false;
    }
    return true;
  }

  /// What was measured of [path], which is the same for two paths that
  /// draw the same outline and (as good as always) different for two that
  /// do not.
  ///
  /// Paths have no value equality, and a list of them built inline in
  /// `build` holds new ones every time, so this is what says whether
  /// [ParticleEffect.shapes] really changed: the box around the path, and
  /// for every contour its length, whether it is closed and where a few
  /// points along it are.
  static _Outline _outlineOf(Path path) {
    final known = _outlines[path];
    if (known != null) return known;
    final bounds = path.getBounds();
    final measures = <Object?>[
      bounds.left,
      bounds.top,
      bounds.right,
      bounds.bottom,
      path.fillType,
    ];
    for (final contour in path.computeMetrics()) {
      final length = contour.length;
      measures
        ..add(length)
        ..add(contour.isClosed);
      for (final fraction in const [0.0, 0.19, 0.43, 0.71]) {
        final at = contour.getTangentForOffset(length * fraction)?.position;
        measures
          ..add(at?.dx)
          ..add(at?.dy);
      }
    }
    return _outlines[path] = _Outline(measures);
  }

  /// Outlines already measured, so that a path which is kept around is
  /// measured once.
  static final Expando<_Outline> _outlines = Expando<_Outline>();

  _Scene _build(Size size) {
    _rng = widget.seed == null ? Random() : Random(widget.seed);
    switch (widget._kind) {
      case _EffectKind.snow:
        return _snow(size);
      case _EffectKind.rain:
        return _rain(size);
      case _EffectKind.starfield:
        return _starfield(size);
      case _EffectKind.fireflies:
        return _fireflies(size);
      case _EffectKind.bubbles:
        return _bubbles(size);
      case _EffectKind.embers:
        return _embers(size);
      case _EffectKind.fire:
        return _fire(size);
      case _EffectKind.confetti:
        return _confetti(size);
      case _EffectKind.fireworks:
        return _fireworks(size);
      case _EffectKind.network:
        return _network(size);
      case _EffectKind.emoji:
        return _emoji(size);
      case _EffectKind.hearts:
        return _hearts(size);
      case _EffectKind.sparkles:
        return _sparkles(size);
      case _EffectKind.petals:
        return _petals(size);
      case _EffectKind.shootingStars:
        return _shootingStars(size);
      case _EffectKind.images:
        return _imageDrift(size);
      case _EffectKind.text:
      case _EffectKind.shape:
        return _formed(size, flyIn: true);
      case _EffectKind.swarm:
        return _swarm(size);
      case _EffectKind.bokeh:
        return _bokeh(size);
      case _EffectKind.smoke:
        return _smoke(size);
      case _EffectKind.warp:
        return _warp(size);
      case _EffectKind.trail:
        return _trail(size);
    }
  }

  /// Whether the canvas has become so much bigger or smaller than the one
  /// [_scene] was made for that its particle count and aim no longer fit
  /// (an effect first laid out a few pixels tall, inside an opening panel).
  bool _outgrown(Size size, _Scene scene) {
    final was = _sceneSize;
    // Drifting particles are happy in any box. Bursts are aimed and timed
    // for the canvas they were built for, and rebuilding them is free of
    // side effects, so they follow the size closely.
    final factor = scene.particles.isEmpty && scene.emitter == null ? 1.1 : 2.0;
    return size.width > was.width * factor ||
        size.width < was.width / factor ||
        size.height > was.height * factor ||
        size.height < was.height / factor;
  }

  /// Builds the scene for the current options and [size] and swaps it in
  /// for [old] without a visible restart where that is possible: drifting
  /// particles keep their places, particles in flight keep flying, shows
  /// keep their beat.
  _Scene _adapt(_Scene old, Size size) {
    final own = old.adapt;
    if (own != null) return own(size);
    final fresh = _build(size);
    final live = old.particles;
    final next = fresh.particles;
    // Released particles live in a list inside the engine, and an empty
    // list may be a constant: neither can be edited from here.
    final inPlace = old.emitter == null &&
        fresh.emitter == null &&
        (live.isNotEmpty || next.isEmpty);
    if (!inPlace) {
      _generation++;
      return fresh;
    }
    for (var i = 0; i < next.length; i++) {
      final particle = next[i];
      if (i < live.length) {
        final was = live[i];
        particle
          ..position = was.position
          ..currentVelocity = was.currentVelocity
          ..rotation = was.rotation
          ..age = was.age;
      } else {
        // A newcomer: the engine has already scattered the others.
        particle.position = Offset(
          _rng.nextDouble() * size.width,
          _rng.nextDouble() * size.height,
        );
        final lifetime = particle.lifetime;
        if (lifetime != null) particle.age = _rng.nextDouble() * lifetime;
      }
    }
    // The engine keeps drawing the list it was given at the start; change
    // what is in it.
    if (live.isNotEmpty || next.isNotEmpty) {
      live
        ..clear()
        ..addAll(next);
    }
    return fresh.withParticles(live);
  }

  // --- Helpers -----------------------------------------------------------

  double _between(double min, double max) =>
      min + _rng.nextDouble() * (max - min);

  /// Default particle count: [per10k] particles per 100×100 px of canvas,
  /// kept within [min]..[max].
  int _count(Size size, double per10k, int min, int max) {
    final count = widget.count;
    if (count != null) return count < 0 ? 0 : count;
    return (size.width * size.height / 10000 * per10k).round().clamp(min, max);
  }

  Color _pick(List<Color> fallback) {
    final palette = widget.colors;
    final from = (palette == null || palette.isEmpty) ? fallback : palette;
    return from[_rng.nextInt(from.length)];
  }

  /// The emitter of a stream: particles released from [area], a cluster
  /// of [clusterSize] every [delay], and sent back there when they have
  /// burnt out or left.
  ///
  /// An effect that is paused from the start (for reduced motion, say)
  /// gets the stream as it would look had it been running, moved until
  /// then by [physics]: see [_Underway].
  Emitter _stream(
    Size size, {
    required Rect Function(Size size) area,
    required Duration delay,
    int clusterSize = 1,
    ParticlePhysics? physics,
  }) {
    if (widget.paused) {
      return _Underway(
        area: area,
        clusterSize: clusterSize,
        delay: delay,
        canvas: size,
        rng: _rng,
        physics: physics,
      );
    }
    return Emitter.area(
      area: area,
      clusterSize: clusterSize,
      delay: delay,
      recycles: true,
    );
  }

  // --- Ambient effects ---------------------------------------------------

  _Scene _snow(Size size) {
    final s = widget.scale;
    const palette = [Color(0xFFFFFFFF), Color(0xFFEAF4FF), Color(0xFFDCEBFA)];
    return _Scene(
      boundType: BoundType.WrapAround,
      // Swirl the flakes around while steering keeps each one falling at
      // its own pace.
      physics: const ParticlePhysics(
        gravityScale: 0,
        turbulence: 22,
        turbulenceScale: 190,
        steering: 0.9,
      ),
      particles: List.generate(_count(size, 3.2, 40, 420), (_) {
        // Depth 0 = far (small, dim, slow), 1 = near.
        final depth = pow(_rng.nextDouble(), 1.6).toDouble();
        final color = _pick(palette);
        return CircularParticle(
          radius: (1.0 + depth * 3.2) * s,
          color: color.withValues(alpha: color.a * (0.4 + depth * 0.55)),
          velocity: Offset(
            widget.wind * (0.5 + depth * 0.5) + _between(-6, 6),
            26 + depth * 62 + _between(0, 10),
          ),
        );
      }),
    );
  }

  _Scene _rain(Size size) {
    final s = widget.scale;
    const palette = [Color(0xFFCFE3F7), Color(0xFFAECBEB), Color(0xFFE8F2FC)];
    return _Scene(
      boundType: BoundType.WrapAround,
      particles: List.generate(_count(size, 3.4, 40, 480), (_) {
        final depth = _rng.nextDouble();
        final velocity = Offset(
          widget.wind * (0.7 + depth * 0.3),
          620 + depth * 520,
        );
        final color = _pick(palette);
        return RoundRectangularParticle(
          width: (1.0 + depth * 0.9) * s,
          height: (10 + depth * 18) * s,
          cornerRadius: 1,
          color: color.withValues(alpha: color.a * (0.22 + depth * 0.4)),
          velocity: velocity,
        )
          // Lean each streak along its direction of travel.
          ..rotation = atan2(velocity.dy, velocity.dx) - pi / 2;
      }),
    );
  }

  _Scene _starfield(Size size) {
    final s = widget.scale;
    const palette = [
      Color(0xFFFFFFFF),
      Color(0xFFFFFFFF),
      Color(0xFFCFE0FF),
      Color(0xFFFFF1D6),
    ];
    final count = _count(size, 3.0, 50, 420);
    // A shared slow drift, as if the sky were turning.
    final drift = Offset(_between(1.5, 4), _between(-1.5, 1.5));
    return _Scene(
      boundType: BoundType.WrapAround,
      particles: List.generate(count, (i) {
        // A handful of bright stars get a halo; blur is not free.
        final bright = i < min(count ~/ 12, 26);
        final depth = _rng.nextDouble();
        return CircularParticle(
          radius: (bright ? _between(1.3, 2.1) : _between(0.5, 1.3)) * s,
          color: _pick(palette),
          glowSigma: bright ? 3 * s : 0,
          velocity: drift * (0.4 + depth),
          // Twinkle: fade in, peak, fade out, reappear somewhere else.
          lifetime: _between(2.5, 7),
          startOpacity: 0,
          endOpacity: 0,
          opacityCurve: Curves.easeInOut,
        );
      }),
    );
  }

  _Scene _fireflies(Size size) {
    final s = widget.scale;
    const palette = [Color(0xFFE9FF8A), Color(0xFFF7F29A), Color(0xFFC8F560)];
    return _Scene(
      boundType: BoundType.WrapAround,
      physics: const ParticlePhysics(
        gravityScale: 0,
        turbulence: 34,
        turbulenceScale: 90,
        steering: 0.7,
        maxSpeed: 48,
      ),
      particles: List.generate(_count(size, 0.9, 12, 80), (_) {
        final angle = _between(0, 2 * pi);
        final pace = _between(8, 24);
        return CircularParticle(
          radius: _between(1.5, 2.8) * s,
          color: _pick(palette),
          glowSigma: _between(4.5, 7) * s,
          velocity: Offset(cos(angle) * pace, sin(angle) * pace),
          lifetime: _between(3.5, 8),
          startOpacity: 0,
          endOpacity: 0,
          opacityCurve: Curves.easeInOut,
        );
      }),
    );
  }

  _Scene _bubbles(Size size) {
    final s = widget.scale;
    const palette = [Color(0xFFFFFFFF), Color(0xFFD9F1FF), Color(0xFFBFE6FF)];
    return _Scene(
      boundType: BoundType.WrapAround,
      physics: const ParticlePhysics(
        gravityScale: 0,
        turbulence: 18,
        turbulenceScale: 160,
        steering: 1.1,
      ),
      particles: List.generate(_count(size, 0.9, 12, 90), (_) {
        final depth = _rng.nextDouble();
        final color = _pick(palette);
        return CircularParticle(
          radius: (5 + depth * 17) * s,
          strokeWidth: (1 + depth * 0.8) * s,
          color: color.withValues(alpha: color.a * (0.3 + depth * 0.4)),
          // Big bubbles rise faster.
          velocity: Offset(_between(-8, 8), -(18 + depth * 46)),
        );
      }),
    );
  }

  _Scene _embers(Size size) {
    final s = widget.scale;
    final palette = widget.colors;
    final gradient = (palette != null && palette.isNotEmpty)
        // One color still needs two stops to be a gradient.
        ? (palette.length == 1 ? [palette.first, palette.first] : palette)
        : const [
            Color(0xFFFFF1B8),
            Color(0xFFFFB347),
            Color(0xFFFF6A1F),
            Color(0xFF8A1F0A),
          ];
    final count = _count(size, 1.5, 20, 170);
    const physics = ParticlePhysics(
      gravityScale: 0,
      turbulence: 70,
      turbulenceScale: 130,
      steering: 0.8,
    );
    return _Scene(
      // Released from just below the bottom edge; an ember that burns out
      // or drifts off is sent back there.
      emitter: _stream(
        size,
        area: _bottomEdge,
        clusterSize: max(1, count ~/ 45),
        delay: const Duration(milliseconds: 70),
        physics: physics,
      ),
      physics: physics,
      particles: List.generate(count, (i) {
        return CircularParticle(
          radius: _between(1.2, 3.0) * s,
          color: gradient.first,
          // Halo on every other ember keeps the blur cost down.
          glowSigma: i.isEven ? 3.5 * s : 0,
          velocity: Offset(_between(-24, 24), -_between(55, 160)),
          lifetime: _between(2.6, 5.2),
          colorGradient: gradient,
          endScale: 0.35,
          endOpacity: 0,
          opacityCurve: Curves.easeIn,
        );
      }),
    );
  }

  static Rect _bottomEdge(Size size) =>
      Rect.fromLTWH(0, size.height + 2, size.width, 2);

  _Scene _fire(Size size) {
    final s = widget.scale;
    final palette = widget.colors;
    final gradient = (palette != null && palette.isNotEmpty)
        ? (palette.length == 1 ? [palette.first, palette.first] : palette)
        : const [
            Color(0xFFFFF1B8),
            Color(0xFFFFB627),
            Color(0xFFFF6A00),
            Color(0xFFD62B00),
            Color(0xFF4A0C00),
          ];
    // Each puff is faint; the fire is what they add up to.
    final flame = [
      for (final color in gradient) color.withValues(alpha: color.a * 0.46),
    ];
    // Flames reach a fixed share of the height, so the puffs they are made
    // of grow with it — and it then takes as many of them to fill a wide,
    // low canvas as a narrow, tall one of the same shape.
    final unit = size.height / 300;
    final count = widget.count ??
        (285 * size.width / size.height).round().clamp(60, 900).toInt();
    // Turbulence makes the flames flicker and lean; steering keeps them
    // climbing.
    final physics = ParticlePhysics(
      gravityScale: 0,
      turbulence: 300 * unit,
      turbulenceScale: 70 * unit,
      steering: 2.2,
    );
    return _Scene(
      blendMode: BlendMode.plus,
      // Born along the bottom edge; a puff that has burnt out starts again
      // there.
      emitter: _stream(
        size,
        area: _fireBed,
        clusterSize: max(1, count ~/ 50),
        delay: const Duration(milliseconds: 16),
        physics: physics,
      ),
      physics: physics,
      particles: List.generate(count, (_) {
        // A few tongues reach much higher than the rest.
        final reach = pow(_rng.nextDouble(), 1.5).toDouble();
        return CircularParticle.soft(
          radius: _between(9, 19) * unit * s,
          softness: 0.6,
          color: flame.first,
          velocity: Offset(
            _between(-14, 14) * unit,
            -(0.28 + reach * 0.8) * size.height,
          ),
          lifetime: _between(0.6, 1.25),
          colorGradient: flame,
          endScale: 0.18,
          startOpacity: 0,
          endOpacity: 0,
          opacityCurve: const _Hold(0.12, 0.3),
        );
      }),
    );
  }

  static Rect _fireBed(Size size) =>
      Rect.fromLTWH(size.width * 0.05, size.height - 4, size.width * 0.9, 8);

  _Scene _network(Size size) {
    final s = widget.scale;
    const palette = [Color(0xFFFFFFFF)];
    final base = (widget.colors == null || widget.colors!.isEmpty)
        ? palette.first
        : widget.colors!.first;
    return _Scene(
      // Bouncing keeps every dot (and its lines) on screen; wrapping would
      // make lines snap as dots teleport.
      boundType: BoundType.Bounce,
      connectDots: true,
      connectionStyle: ConnectionStyle(
        maxDistance: widget.connectDistance,
        color: widget.lineColor ?? base.withValues(alpha: base.a * 0.32),
        strokeWidth: 1,
      ),
      interaction: widget.interactive
          ? ParticleInteraction(
              awayRadius: 140,
              enableHover: true,
              // Pushing is felt close by; gathering and stirring reach as
              // far as a touch does.
              hoverRadius: widget.pointerMode == PointerMode.repel ? 90 : 140,
              mode: widget.pointerMode,
              connectPointer: widget.connectPointer,
            )
          : null,
      particles: List.generate(_count(size, 1.5, 24, 220), (_) {
        final angle = _between(0, 2 * pi);
        final pace = _between(10, 34);
        final color = _pick(palette);
        return CircularParticle(
          radius: _between(1.4, 3) * s,
          color: color.withValues(alpha: color.a * _between(0.55, 0.9)),
          velocity: Offset(cos(angle) * pace, sin(angle) * pace),
        );
      }),
    );
  }

  _Scene _emoji(Size size) {
    final s = widget.scale;
    final emojis = widget.emojis.isEmpty ? const ['✨'] : widget.emojis;
    final direction = widget.rising ? -1.0 : 1.0;
    final drifting = widget.autoPlay;
    return _Scene(
      boundType: BoundType.WrapAround,
      physics: const ParticlePhysics(
        gravityScale: 0,
        turbulence: 26,
        turbulenceScale: 170,
        steering: 1,
      ),
      particles: !drifting
          ? const []
          : List.generate(_count(size, 0.45, 8, 70), (_) {
              final depth = _rng.nextDouble();
              return TextParticle(
                text: emojis[_rng.nextInt(emojis.length)],
                // In steps of two, so emoji of a size share one image.
                fontSize: ((14 + depth * 20) * s / 2).roundToDouble() * 2,
                style: widget.textStyle,
                velocity: Offset(
                  _between(-10, 10),
                  direction * (30 + depth * 60),
                ),
                rotationSpeed: _between(-0.6, 0.6),
                startOpacity: 0.55 + depth * 0.45,
              )..rotation = _between(-0.4, 0.4);
            }),
      bursts: [
        if (widget.controller != null)
          _risingPop(
            size,
            perPop: widget.popCount,
            make: () => TextParticle(
              text: emojis[_rng.nextInt(emojis.length)],
              fontSize: (_between(20, 34) * s / 2).roundToDouble() * 2,
              style: widget.textStyle,
              velocity: Offset.zero,
              lifetime: _between(1.7, 2.7),
              startScale: 0.3,
              endScale: 1.1,
              scaleCurve: Curves.easeOutCubic,
              endOpacity: 0,
              opacityCurve: _lateFade,
            )..rotation = _between(-0.35, 0.35),
          ),
      ],
    );
  }

  _Scene _imageDrift(Size size) {
    final images = _images ?? const <ui.Image>[];
    if (images.isEmpty) return _Scene();
    final s = widget.scale;
    final direction = widget.rising ? -1.0 : 1.0;
    return _Scene(
      boundType: BoundType.WrapAround,
      physics: const ParticlePhysics(
        gravityScale: 0,
        turbulence: 26,
        turbulenceScale: 170,
        steering: 1,
      ),
      particles: List.generate(_count(size, 0.45, 8, 70), (_) {
        final depth = _rng.nextDouble();
        final image = images[_rng.nextInt(images.length)];
        // Fit the longer side to the requested size, keep the proportions.
        final longest = max(image.width, image.height);
        final fit = longest == 0
            ? 0.0
            : widget.imageSize * (0.6 + depth * 0.8) * s / longest;
        return ImageParticle(
          particleImage: image,
          width: image.width * fit,
          height: image.height * fit,
          color: Color.fromRGBO(255, 255, 255, 0.6 + depth * 0.4),
          velocity: Offset(
            _between(-10, 10),
            direction * (30 + depth * 60),
          ),
          rotationSpeed: _between(-0.6, 0.6),
        )..rotation = _between(-0.4, 0.4);
      }),
    );
  }

  // --- Hearts, sparkles, petals, shooting stars ---------------------------

  /// Full opacity for the first half of a life, then an eased fade.
  static const _lateFade = Interval(0.5, 1, curve: Curves.easeIn);

  /// A cluster that pops out of a point, floats up and fades: the shared
  /// "reaction" burst behind on-demand hearts and emoji.
  BurstEmitter _risingPop(
    Size size, {
    required int perPop,
    required Particle Function() make,
  }) {
    final count = max(0, perPop);
    final reach = (size.shortestSide / 600).clamp(0.6, 1.5).toDouble();
    return BurstEmitter(
      controller: widget.controller,
      position: (size) => Offset(size.width / 2, size.height - 28),
      particleCount: count,
      maxPoolSize: count * 12,
      positionRadius: 8,
      pattern: ConeBurst(
        spread: 0.85,
        minSpeed: 110 * reach,
        maxSpeed: 360 * reach,
      ),
      // Launches fast, drag brakes it, then it keeps drifting up on its own.
      physics: const ParticlePhysics(
        gravityScale: -48,
        drag: 1.7,
        turbulence: 75,
        turbulenceScale: 130,
      ),
      particleFactory: (_, __) => make(),
    );
  }

  static const _heartPalette = [
    Color(0xFFFF4D6D),
    Color(0xFFFF758F),
    Color(0xFFE63462),
    Color(0xFFFF8FA3),
    Color(0xFFFFB3C1),
  ];

  _Scene _hearts(Size size) {
    final s = widget.scale;
    // A few shared outlines; every heart picks one.
    final paths = [
      for (final px in const [11.0, 15.0, 19.0, 25.0])
        ParticlePaths.heart(radius: px * s / 2),
    ];
    Path path() => paths[_rng.nextInt(paths.length)];
    final stream = widget.autoPlay;
    final count = stream ? _count(size, 0.5, 8, 60) : 0;
    const physics = ParticlePhysics(
      gravityScale: 0,
      turbulence: 40,
      turbulenceScale: 150,
      steering: 0.9,
    );
    return _Scene(
      // Released from the bottom edge; a heart that has faded out or left
      // is sent back there.
      emitter: !stream
          ? null
          : _stream(
              size,
              area: _bottomEdge,
              delay: Duration(milliseconds: (4600 / max(1, count)).round()),
              physics: physics,
            ),
      physics: physics,
      particles: List.generate(count, (_) {
        return PathParticle(
          path: path(),
          color: _pick(_heartPalette),
          velocity: Offset(_between(-12, 12), -_between(45, 125)),
          lifetime: _between(3.2, 6),
          // Grows out of the bottom edge, holds, then fades on the way up.
          startScale: 0.35,
          endScale: 1.15,
          scaleCurve: Curves.easeOutCubic,
          startOpacity: 0,
          endOpacity: 0,
          opacityCurve: const _Hold(0.08, 0.55),
        )..rotation = _between(-0.35, 0.35);
      }),
      bursts: [
        if (widget.controller != null)
          _risingPop(
            size,
            perPop: widget.popCount,
            make: () => PathParticle(
              path: path(),
              color: _pick(_heartPalette),
              velocity: Offset.zero,
              lifetime: _between(1.6, 2.6),
              startScale: 0.3,
              endScale: 1.15,
              scaleCurve: Curves.easeOutCubic,
              endOpacity: 0,
              opacityCurve: _lateFade,
            )..rotation = _between(-0.35, 0.35),
          ),
      ],
    );
  }

  _Scene _sparkles(Size size) {
    final s = widget.scale;
    const palette = [
      Color(0xFFFFFFFF),
      Color(0xFFFFF4C2),
      Color(0xFFFFE08A),
      Color(0xFFFFD166),
    ];
    final paths = [
      for (final radius in const [4.5, 6.0, 8.5, 12.0])
        ParticlePaths.sparkle(radius: radius * s),
    ];
    return _Scene(
      boundType: BoundType.WrapAround,
      // No emitter: a sparkle that has twinkled out reappears somewhere
      // else.
      particles: List.generate(_count(size, 1.6, 16, 180), (_) {
        // Mostly small ones, with the odd big flash.
        final pick = (pow(_rng.nextDouble(), 1.8) * paths.length).floor();
        return PathParticle(
          path: paths[pick],
          color: _pick(palette),
          velocity: Offset(_between(-5, 5), _between(-5, 5)),
          rotationSpeed: _between(-0.6, 0.6),
          lifetime: _between(0.9, 2.4),
          // Swell and shrink while fading in and out.
          startScale: 0,
          endScale: 1,
          scaleCurve: const _Pulse(),
          startOpacity: 0,
          endOpacity: 0,
        )..rotation = _between(0, pi / 2);
      }),
    );
  }

  _Scene _petals(Size size) {
    final s = widget.scale;
    const palette = [
      Color(0xFFFFC2D1),
      Color(0xFFFFB3C6),
      Color(0xFFFF8FAB),
      Color(0xFFFFE5EC),
    ];
    final paths = [
      for (final px in const [10.0, 13.0, 17.0])
        ParticlePaths.petal(radius: px * s / 2),
    ];
    return _Scene(
      boundType: BoundType.WrapAround,
      // The breeze swirls the petals; steering keeps each one falling at
      // its own pace.
      physics: const ParticlePhysics(
        gravityScale: 0,
        turbulence: 48,
        turbulenceScale: 170,
        steering: 0.8,
      ),
      particles: List.generate(_count(size, 0.9, 12, 110), (_) {
        final depth = _rng.nextDouble();
        final spin = _between(0.3, 1.5);
        final color = _pick(palette);
        return ConfettiParticle.shape(
          path: paths[_rng.nextInt(paths.length)],
          color: color.withValues(alpha: color.a * (0.7 + depth * 0.3)),
          velocity: Offset(
            widget.wind * (0.5 + depth * 0.5) + _between(-14, 14),
            30 + depth * 55,
          ),
          rotationSpeed: _rng.nextBool() ? spin : -spin,
          // A slow tumble, so a petal shows its face and then its edge.
          flipSpeed: _between(1.2, 3.2),
          flipPhase: _between(0, 2 * pi),
        )..rotation = _between(0, 2 * pi);
      }),
    );
  }

  _Scene _shootingStars(Size size) {
    final s = widget.scale;
    const palette = [Color(0xFFFFFFFF), Color(0xFFDDEBFF), Color(0xFFFFF3D6)];
    final reach = (size.shortestSide / 500).clamp(0.7, 1.3).toDouble();
    // Every streak falls the same way, as in a real meteor shower: down
    // and to the left.
    final heading = pi - _between(0.42, 0.62);
    final launchers = max(0, widget.count ?? 3);
    return _Scene(
      bursts: [
        for (var i = 0; i < launchers; i++)
          BurstEmitter(
            // Anywhere along the top and right, so the streak crosses the
            // canvas before it burns out.
            position: (size) => Offset(
              size.width * _between(0.3, 1.05),
              size.height * _between(-0.05, 0.45),
            ),
            particleCount: 1,
            maxPoolSize: 2,
            repeatCount: 0,
            initialDelay: Duration(
              milliseconds: (500 + i * 1700 + _between(0, 900)).round(),
            ),
            // Each launcher on its own beat so the sky never falls into a
            // rhythm.
            repeatInterval: Duration(
              milliseconds: (_between(2600, 5200) + launchers * 450).round(),
            ),
            pattern: DirectionalBurst(
              angle: heading,
              spreadVariance: 0.05,
              minSpeed: 520 * reach,
              maxSpeed: 880 * reach,
            ),
            enableTrails: true,
            particleFactory: (_, __) => CircularParticle(
              radius: _between(1.1, 1.8) * s,
              color: _pick(palette),
              glowSigma: 2.5 * s,
              velocity: Offset.zero,
              lifetime: _between(0.9, 1.5),
              startOpacity: 0,
              endOpacity: 0,
              opacityCurve: const _Hold(0.1, 0.5),
              trailEnabled: true,
              trailLength: 22,
              trailWidth: 2.4 * s,
            ),
          ),
      ],
    );
  }

  // --- Celebrations ------------------------------------------------------

  static const _confettiPalette = [
    Color(0xFFFF4D6D),
    Color(0xFFFFB703),
    Color(0xFF06D6A0),
    Color(0xFF3A86FF),
    Color(0xFF8338EC),
    Color(0xFFFB5607),
  ];

  Particle _confettiPiece(int index, {double? life}) {
    final s = widget.scale;
    final color = _pick(_confettiPalette);
    final lifetime = life ?? _between(3.4, 5.0);
    // Hold full opacity for most of the flight, then fade.
    const fade = Interval(0.7, 1, curve: Curves.easeOut);
    if (index % 5 == 0) {
      return CircularParticle(
        radius: _between(2.6, 4.2) * s,
        color: color,
        velocity: Offset.zero,
        lifetime: lifetime,
        endOpacity: 0,
        opacityCurve: fade,
      );
    }
    final spin = _between(2, 7);
    return ConfettiParticle(
      width: _between(6, 10) * s,
      height: _between(9, 15) * s,
      // In proportion: small pieces keep the same, barely rounded corners
      // (and stay cheap to draw, as one batch).
      cornerRadius: s < 1 ? s : 1,
      color: color,
      velocity: Offset.zero,
      rotationSpeed: _rng.nextBool() ? spin : -spin,
      flipSpeed: _between(6, 14),
      flipPhase: _between(0, 2 * pi),
      lifetime: lifetime,
      endOpacity: 0,
      opacityCurve: fade,
    );
  }

  /// A piece of confetti cut to one of [ParticleEffect.shapes].
  Particle _shapedConfettiPiece(List<Path> shapes, {double? life}) {
    final spin = _between(2, 6);
    return ConfettiParticle.shape(
      path: shapes[_rng.nextInt(shapes.length)],
      color: _pick(_confettiPalette),
      velocity: Offset.zero,
      rotationSpeed: _rng.nextBool() ? spin : -spin,
      flipSpeed: _between(5, 11),
      flipPhase: _between(0, 2 * pi),
      lifetime: life ?? _between(3.4, 5.0),
      startScale: widget.scale,
      endOpacity: 0,
      opacityCurve: const Interval(0.7, 1, curve: Curves.easeOut),
    );
  }

  _Scene _confetti(Size size) {
    final controller = _controller;
    // Paper: launches hard, air drag stops it quickly, then it flutters
    // down at a gentle terminal speed.
    const physics = ParticlePhysics(
      gravityScale: 480,
      drag: 2.2,
      turbulence: 110,
      turbulenceScale: 170,
    );
    final total = max(0, widget.count ?? 140);
    final shapes = widget.shapes;
    final raining = widget.style == ConfettiStyle.rain;
    // A shower waits in a band above the top edge: the higher a piece
    // starts, the later it drifts into view, so one burst lasts about three
    // seconds whatever the size of the canvas (paper settles to roughly
    // 220 px/s). Every piece has to live long enough to fall through the
    // band and the canvas.
    const showerBand = 620.0;
    double? life() =>
        raining ? (showerBand + size.height) / 190 + _between(0.4, 1.4) : null;
    final Particle Function(int index) piece =
        (shapes == null || shapes.isEmpty)
            ? (index) => _confettiPiece(index, life: life())
            : (_) => _shapedConfettiPiece(shapes, life: life());
    final List<BurstEmitter> bursts;

    if (raining) {
      bursts = [
        BurstEmitter(
          controller: controller,
          area: (size) =>
              Rect.fromLTWH(0, -showerBand - 14, size.width, showerBand),
          particleCount: total,
          maxPoolSize: total * 4,
          pattern: const DirectionalBurst(
            angle: pi / 2,
            spreadVariance: 0.7,
            minSpeed: 40,
            maxSpeed: 190,
          ),
          physics: physics,
          particleFactory: (index, _) => piece(index),
        ),
      ];
    } else if (widget.style == ConfettiStyle.burst) {
      final reach = (size.shortestSide / 600).clamp(0.6, 1.6).toDouble();
      bursts = [
        BurstEmitter(
          controller: controller,
          position: (size) => widget.origin.alongSize(size),
          particleCount: total,
          maxPoolSize: total * 4,
          positionRadius: 6,
          pattern: RadialBurst(
            minSpeed: 320 * reach,
            maxSpeed: 1500 * reach,
          ),
          physics: physics,
          particleFactory: (index, _) => piece(index),
        ),
      ];
    } else {
      // Aim each cannon so its paper tops out high on the canvas and
      // reaches toward the middle, whatever the aspect ratio.
      final lean = atan2(size.width * 0.4, size.height * 0.75)
          .clamp(0.28, 0.95)
          .toDouble();
      // With the physics above, a launch at v px/s tops out near
      // (v - 240) / 2.5 px.
      double speedFor(double apex) => (apex * 2.5 + 240) / cos(lean);
      BurstEmitter cannon({required bool left}) => BurstEmitter(
            controller: controller,
            position: (size) =>
                Offset(left ? -8 : size.width + 8, size.height + 8),
            // An odd piece goes to the left cannon.
            particleCount: left ? (total + 1) ~/ 2 : total ~/ 2,
            maxPoolSize: ((total + 1) ~/ 2) * 4,
            pattern: ConeBurst(
              angle: -pi / 2 + (left ? lean : -lean),
              spread: 0.36,
              minSpeed: speedFor(size.height * 0.35),
              maxSpeed: speedFor(size.height * 0.95),
            ),
            physics: physics,
            particleFactory: (index, _) => piece(index),
          );
      bursts = [cannon(left: true), cannon(left: false)];
    }

    // The opening volley goes straight to this effect's own cannons. Going
    // through the controller would also fire anything else that shares it.
    // It fires once: changing an option later (a theme switch changing the
    // colors, say) must not set the confetti off again.
    if (widget.autoPlay && !_autoPlayed) {
      _autoPlayed = true;
      for (final burst in bursts) {
        burst.trigger();
      }
    }
    return _Scene(
      bursts: bursts,
      // The shower waits above the widget; keep it out of sight there.
      clipBehavior: raining ? Clip.hardEdge : Clip.none,
    );
  }

  // --- Build -------------------------------------------------------------

  void _handleBurstsComplete() {
    widget.onComplete?.call();
    if (!mounted) return;
    if ((_scene?.restsWhenIdle ?? false) && !_resting) {
      // Nothing left to draw: stop asking for frames until the pointer
      // moves again.
      setState(() => _resting = true);
    }
    // An effect playing in an overlay tells its host it is done.
    final host = context.getInheritedWidgetOfExactType<_OverlayHooks>();
    if (host != null && identical(host.effect, widget)) host.onComplete();
  }

  /// Whether this effect is the one [showParticleEffect] is playing over
  /// the screen.
  bool get _inOverlay {
    final host = context.getInheritedWidgetOfExactType<_OverlayHooks>();
    return host != null && identical(host.effect, widget);
  }

  /// Keeps the engine's state when the effect moves in the tree: a child
  /// appearing or going away, or [ParticleEffect.behind] flipping.
  final GlobalKey _effectKey = GlobalKey();

  /// Keeps the child's state through the same moves, and when the effect
  /// starts or stops following the pointer.
  final GlobalKey _childKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final layers = _buildLayers(context);
    return widget._followsPointer ? _watchPointer(layers) : layers;
  }

  Widget _buildLayers(BuildContext context) {
    final child = widget.child;
    if (child == null) {
      return KeyedSubtree(
        key: _effectKey,
        child: _buildEffect(context, sized: true),
      );
    }
    // Decorating a widget: take its size, and paint over (or under) it.
    final effect = Positioned.fill(
      // The layer measures its parent, which cannot answer a baseline
      // query; it has no baseline to offer anyway.
      child: IgnoreBaseline(
        child: KeyedSubtree(
          key: _effectKey,
          child: _buildEffect(context, sized: false),
        ),
      ),
    );
    final decorated = KeyedSubtree(
      key: _childKey,
      // Played over the screen, the effect must not take a touch from the
      // app under it, and its child is part of it. (The overlay cannot say
      // so for an effect that follows the pointer: that one has to see the
      // pointer go by.)
      child: _inOverlay ? IgnorePointer(child: child) : child,
    );
    return Stack(
      alignment: Alignment.topLeft,
      fit: StackFit.passthrough,
      children: widget.behind ? [effect, decorated] : [decorated, effect],
    );
  }

  Widget _buildEffect(BuildContext context, {required bool sized}) {
    // An infinite dimension means "as big as the parent allows".
    final width =
        (sized && (widget.width?.isFinite ?? false)) ? widget.width : null;
    final height =
        (sized && (widget.height?.isFinite ?? false)) ? widget.height : null;
    if (width != null && height != null) {
      return _buildParticles(Size(width, height));
    }
    return LayoutBuilder(
      builder: (context, constraints) => _buildParticles(Size(
        width ??
            (constraints.hasBoundedWidth
                ? constraints.maxWidth
                : MediaQuery.maybeSizeOf(context)?.width ?? 0),
        height ??
            (constraints.hasBoundedHeight
                ? constraints.maxHeight
                : MediaQuery.maybeSizeOf(context)?.height ?? 0),
      )),
    );
  }

  Widget _buildParticles(Size size) {
    if (size.isEmpty || !size.isFinite) {
      // No canvas, no engine — and what the engine was drawing has gone
      // with it. A scene that rests when idle is at rest from here on: the
      // engine that takes over when there is a canvas again starts with
      // nothing in the air, and so would never report that it had finished.
      _resting = true;
      return SizedBox.fromSize(size: size);
    }
    if (widget._kind == _EffectKind.images && _images == null) {
      // Still loading: hold the space, draw nothing.
      return SizedBox.fromSize(size: size);
    }
    _canvas = size;
    if (_isFormed) {
      // The word or shape has to be turned into points first, which takes
      // a moment; and again whenever it, or the room it has, changes.
      final assembly = _assembly ??= _ShapeAssembly(this);
      assembly.request(context, size);
      if (!assembly.isReady) return _labelled(SizedBox.fromSize(size: size));
    }
    // The scene is generated for the first real size. Ordinary resizing
    // keeps the same particles and just moves the walls; a changed option,
    // or a canvas that has doubled or halved, adapts the scene in place.
    final config = _configOf(widget);
    var scene = _scene;
    if (scene == null) {
      scene = _build(size);
    } else if (!_sameConfig(config, _sceneConfig) || _outgrown(size, scene)) {
      scene = _adapt(scene, size);
    }
    if (!identical(scene, _scene)) {
      // Remember what this scene was made for, so that a canvas growing a
      // little at a time is still noticed once it has grown a lot.
      _scene = scene;
      _sceneSize = size;
      _sceneConfig = config;
    }
    return _labelled(Particles(
      key: ValueKey(_generation),
      width: size.width,
      height: size.height,
      particles: scene.particles,
      boundType: scene.boundType,
      particlePhysics: scene.physics,
      particleEmitter: scene.emitter,
      burstEmitters: scene.bursts,
      connectDots: scene.connectDots,
      connectionStyle: scene.connectionStyle,
      // Painted over a child, the layer has to stay transparent to the
      // pointer, or the child could never be tapped.
      interaction:
          widget.child != null && !widget.behind ? null : scene.interaction,
      onBurstsComplete: _handleBurstsComplete,
      onTick: scene.onTick,
      clipBehavior: scene.clipBehavior,
      blendMode: scene.blendMode,
      paused: widget.paused || (scene.restsWhenIdle && _resting),
      timeScale: scene.ownsSpeed ? 1 : widget.speed,
      random: widget.seed == null ? null : _rng,
    ));
  }

  /// Particles are decoration and say nothing to a screen reader — except
  /// when they spell a word: that is content, and is read out.
  Widget _labelled(Widget canvas) {
    if (widget._kind != _EffectKind.text) return canvas;
    // Always there for a text, even an empty one, so that the engine
    // under it keeps its place in the tree as the text comes and goes.
    final text = widget.text.trim();
    return Semantics(
      label: text.isEmpty ? null : text,
      // A label has to say which way it reads. Like every other effect,
      // this one must not need a Directionality above it for that.
      textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
      child: canvas,
    );
  }
}

/// What [_ParticleEffectState._outlineOf] measured of a path. Two paths
/// with equal outlines are taken to be the same shape.
@immutable
class _Outline {
  const _Outline(this.measures);

  final List<Object?> measures;

  @override
  bool operator ==(Object other) =>
      other is _Outline && listEquals(other.measures, measures);

  @override
  int get hashCode => Object.hashAll(measures);
}

/// The emitter of a stream that is paused from the start.
///
/// An engine that is standing still releases its first cluster and no
/// more, and that one at the very start of its life: for smoke, fire and
/// hearts, which fade in, a canvas with nothing on it. This emitter hands
/// the engine every particle at once instead, each of them somewhere along
/// its way and as old as that makes it — the picture the stream would be
/// showing had it been running for a while. Once it is no longer paused it
/// runs on from there like any other.
class _Underway extends Emitter {
  _Underway({
    required super.area,
    required this.canvas,
    required this.rng,
    this.physics,
    super.clusterSize,
    super.delay,
  }) : super.area(recycles: true);

  /// The size of the canvas the stream is laid out on.
  final Size canvas;
  final Random rng;

  /// The forces that would have moved the particles until now.
  final ParticlePhysics? physics;

  @override
  Future<void> emit(List<Particle> particles, List<Particle> render) async {
    // The way each particle has come is walked in steps of a thirtieth of
    // a second: it is done once, and nobody sees it being done.
    const step = 1 / 30;
    final forces = physics;
    for (final particle in particles) {
      var position = spawnPosition(canvas, rng);
      var velocity = particle.velocity;
      var age = 0.0;
      // How long ago it was released: anything up to a whole life.
      var before = rng.nextDouble() * (particle.lifetime ?? 0);
      while (before > 0) {
        final deltaTime = before < step ? before : step;
        before -= deltaTime;
        age += deltaTime;
        position += velocity * deltaTime;
        if (_hasLeft(position, velocity)) {
          // It would have been sent back to start again from there.
          position = spawnPosition(canvas, rng);
          velocity = particle.velocity;
          age = 0;
        } else if (forces != null) {
          velocity = forces.integrate(
            velocity,
            position,
            deltaTime,
            time: -before,
            cruiseVelocity: particle.velocity,
          );
        }
      }
      particle
        ..position = position
        ..currentVelocity = velocity
        ..age = age;
      // The engine gives a particle the look of its age when it moves it,
      // which a paused one never does.
      ParticleLifetime.update(particle);
      render.add(particle);
    }
  }

  /// Whether a particle at [at] moving at [velocity] has left the canvas:
  /// the engine's own rule for sending one back to its emitter — more than
  /// a few pixels beyond an edge, and not on its way in.
  bool _hasLeft(Offset at, Offset velocity) {
    const margin = 5.0;
    return (at.dx > canvas.width + margin && velocity.dx >= 0) ||
        (at.dx < -margin && velocity.dx <= 0) ||
        (at.dy > canvas.height + margin && velocity.dy >= 0) ||
        (at.dy < -margin && velocity.dy <= 0);
  }
}

/// Opacity shape for particles whose `startOpacity` and `endOpacity` are
/// both `0` (the engine then fades in to the middle of the curve and back
/// out): fade in until [fadeInEnd], stay fully visible until
/// [fadeOutStart], fade out over the rest of the life.
class _Hold extends Curve {
  const _Hold(this.fadeInEnd, this.fadeOutStart);

  final double fadeInEnd;
  final double fadeOutStart;

  @override
  double transformInternal(double t) {
    if (t < fadeInEnd) return 0.5 * t / fadeInEnd;
    if (t < fadeOutStart) return 0.5;
    return 0.5 + 0.5 * (t - fadeOutStart) / (1 - fadeOutStart);
  }
}

/// Rises from 0 to 1 and falls back to 0 — a scale that swells and shrinks
/// over a particle's life.
class _Pulse extends Curve {
  const _Pulse();

  @override
  double transformInternal(double t) => sin(pi * t);
}
