import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

/// The twenty-three ready-made effects, in the order the picker shows
/// them (and in the order of [effectSpecs]).
enum EffectId {
  fireworks,
  confetti,
  text,
  snow,
  swarm,
  trail,
  rain,
  hearts,
  sparkles,
  shape,
  petals,
  fire,
  smoke,
  embers,
  starfield,
  shootingStars,
  warp,
  bokeh,
  fireflies,
  bubbles,
  network,
  emoji,
  images,
}

/// A named list of colors offered for an effect's `colors`.
class Palette {
  const Palette(this.name, this.colors);

  final String name;
  final List<Color> colors;
}

/// A two-stop vertical gradient to show an effect against. Effects draw no
/// background of their own.
class Backdrop {
  const Backdrop(this.name, this.colors);

  final String name;
  final List<Color> colors;
}

const backdrops = <Backdrop>[
  Backdrop('Space', [Color(0xFF05060F), Color(0xFF12122B)]),
  Backdrop('Night', [Color(0xFF0B1026), Color(0xFF1B2A4A)]),
  Backdrop('Plum', [Color(0xFF1A1033), Color(0xFF3B1E5C)]),
  Backdrop('Dusk', [Color(0xFF22344C), Color(0xFF3F5E78)]),
  Backdrop('Forest', [Color(0xFF07130F), Color(0xFF12281C)]),
  Backdrop('Ocean', [Color(0xFF0E7FB8), Color(0xFF063A63)]),
  Backdrop('Ember', [Color(0xFF120806), Color(0xFF3A1206)]),
  Backdrop('Paper', [Color(0xFFFFFFFF), Color(0xFFF1EEE8)]),
];

const _space = 0, _night = 1, _plum = 2, _dusk = 3;
const _forest = 4, _ocean = 5, _ember = 6, _paper = 7;

/// How an effect that fires on demand reacts to a tap on the stage.
enum TapMode {
  /// Nothing to fire.
  none,

  /// A tap fires, wherever it lands.
  anywhere,

  /// A tap fires at the point that was touched.
  atPoint,
}

/// Everything the playground knows about one effect.
class EffectSpec {
  const EffectSpec({
    required this.id,
    required this.title,
    required this.constructor,
    required this.icon,
    required this.blurb,
    required this.backdrop,
    required this.countLabel,
    required this.countMin,
    required this.countMax,
    required this.countShown,
    this.countDefault,
    this.palettes = const [],
    this.blendsColors = false,
    this.speedMin = 0.2,
    this.speedMax = 3,
    this.hasWind = false,
    this.windDefault = 0,
    this.windMax = 300,
    this.windStep = 10,
    this.streams = false,
    this.controllerName,
    this.fireLabel,
    this.stageHint,
  });

  final EffectId id;
  final String title;

  /// Name of the `ParticleEffect` constructor.
  final String constructor;
  final IconData icon;
  final String blurb;

  /// Index into [backdrops] of the backdrop the effect starts on.
  final int backdrop;

  final String countLabel;
  final int countMin;
  final int countMax;

  /// Where the count slider rests while `count` is left to the effect.
  final int countShown;

  /// The documented default of `count`, for the effects that have a fixed
  /// one. `null` means the effect picks a count from the size of the widget.
  final int? countDefault;

  /// The effect's own colors first, then alternatives. Empty for effects
  /// without a `colors` option.
  final List<Palette> palettes;

  /// Whether the effect runs its colors through the shape as a gradient,
  /// from left to right, instead of picking one for each particle.
  final bool blendsColors;

  /// The ends of the speed slider.
  final double speedMin;
  final double speedMax;

  final bool hasWind;

  /// The documented default of `wind`, the farthest the slider goes to
  /// either side, and the steps it moves in, all in px/s.
  final double windDefault;
  final double windMax;
  final double windStep;

  /// Whether the particles are released over time from an edge. Such an
  /// effect starts its stream again when its count, scale or colors
  /// change, so the playground applies those on release, not mid-drag.
  final bool streams;

  /// Variable name for the `BurstEmitterController` in generated code;
  /// `null` for effects that cannot be fired.
  final String? controllerName;
  final String? fireLabel;
  final String? stageHint;

  bool get firesOnDemand => controllerName != null;

  /// Whether the effect has an `interactive` option: the pointer moves its
  /// particles unless that is switched off.
  bool get followsPointer =>
      id == EffectId.network ||
      id == EffectId.text ||
      id == EffectId.shape ||
      id == EffectId.swarm;
}

const _ice = Palette('Ice', [
  Color(0xFFE0F2FE),
  Color(0xFF7DD3FC),
  Color(0xFF38BDF8),
]);
const _aurora = Palette('Aurora', [
  Color(0xFFA78BFA),
  Color(0xFFF472B6),
  Color(0xFFFBBF24),
]);
const _gold = Palette('Gold', [
  Color(0xFFFFF7D6),
  Color(0xFFFDE68A),
  Color(0xFFFBBF24),
]);
const _mint = Palette('Mint', [
  Color(0xFFD1FAE5),
  Color(0xFF6EE7B7),
  Color(0xFF34D399),
]);
const _rose = Palette('Rose', [
  Color(0xFFFFE4E6),
  Color(0xFFFDA4AF),
  Color(0xFFFB7185),
]);
const _ink = Palette('Ink', [
  Color(0xFF111827),
  Color(0xFF374151),
  Color(0xFF6B7280),
]);
const _blueFlame = Palette('Blue flame', [
  Color(0xFFE0F2FE),
  Color(0xFF7DD3FC),
  Color(0xFF3B82F6),
  Color(0xFF1D4ED8),
  Color(0xFF0B1E5C),
]);
const _violetFlame = Palette('Violet flame', [
  Color(0xFFFDF4FF),
  Color(0xFFE879F9),
  Color(0xFFA855F7),
  Color(0xFF6D28D9),
  Color(0xFF2E1065),
]);
const _greenFlame = Palette('Green flame', [
  Color(0xFFF0FFF4),
  Color(0xFF86EFAC),
  Color(0xFF22C55E),
  Color(0xFF15803D),
  Color(0xFF052E16),
]);

/// The playground's own accent, violet to amber.
const _playground = Palette('Playground', [
  Color(0xFF8B5CF6),
  Color(0xFFEC4899),
  Color(0xFFF59E0B),
]);
const _neon = Palette('Neon', [
  Color(0xFF7CF7FF),
  Color(0xFFB69CFF),
]);

const _white = [Color(0xFFFFFFFF), Color(0xFFEAF4FF), Color(0xFFDCEBFA)];

const effectSpecs = <EffectSpec>[
  EffectSpec(
    id: EffectId.fireworks,
    title: 'Fireworks',
    constructor: 'fireworks',
    icon: Icons.flare_rounded,
    blurb: 'A show that runs itself. Tap the stage to launch a shell where '
        'you touch.',
    backdrop: _space,
    countLabel: 'Sparks per shell',
    countMin: 10,
    countMax: 300,
    countShown: 70,
    countDefault: 70,
    palettes: [
      Palette('Default', [
        Color(0xFFFF5C7A),
        Color(0xFFFFC857),
        Color(0xFF5CE1E6),
        Color(0xFF9B7BFF),
      ]),
      _aurora,
      _gold,
      _ice,
    ],
    controllerName: 'shells',
    fireLabel: 'Launch a shell',
    stageHint: 'Tap anywhere to launch a shell',
  ),
  EffectSpec(
    id: EffectId.confetti,
    title: 'Confetti',
    constructor: 'confetti',
    icon: Icons.celebration_outlined,
    blurb: 'Tumbling paper for the moment something goes right. It fires '
        'when you tell it to.',
    backdrop: _paper,
    countLabel: 'Pieces per volley',
    countMin: 20,
    countMax: 800,
    countShown: 140,
    countDefault: 140,
    palettes: [
      Palette('Default', [
        Color(0xFFFF4D6D),
        Color(0xFFFFB703),
        Color(0xFF06D6A0),
        Color(0xFF3A86FF),
      ]),
      _aurora,
      Palette('Gold and white', [
        Color(0xFFFBBF24),
        Color(0xFFFDE68A),
        Color(0xFFFFFFFF),
      ]),
      Palette('Pastel', [
        Color(0xFFFBCFE8),
        Color(0xFFBFDBFE),
        Color(0xFFBBF7D0),
        Color(0xFFFDE68A),
      ]),
    ],
    controllerName: 'confetti',
    fireLabel: 'Fire confetti',
    stageHint: 'Tap anywhere to fire again',
  ),
  EffectSpec(
    id: EffectId.text,
    title: 'Text',
    constructor: 'text',
    icon: Icons.text_fields_rounded,
    blurb: 'A word written in particles. Type another and the same '
        'particles rearrange into it. The pointer parts them.',
    backdrop: _space,
    countLabel: 'Count',
    countMin: 100,
    countMax: 6000,
    countShown: 1500,
    palettes: [
      Palette('Default', [Color(0xFFFFFFFF)]),
      _playground,
      _neon,
      _gold,
      _ink,
    ],
    blendsColors: true,
    stageHint: 'Move the pointer through the letters',
  ),
  EffectSpec(
    id: EffectId.snow,
    title: 'Snow',
    constructor: 'snow',
    icon: Icons.ac_unit_rounded,
    blurb: 'Flakes with depth: the near ones are bigger, brighter and '
        'faster.',
    backdrop: _night,
    countLabel: 'Count',
    countMin: 20,
    countMax: 3000,
    countShown: 250,
    palettes: [Palette('Default', _white), _ice, _aurora, _ink],
    hasWind: true,
  ),
  EffectSpec(
    id: EffectId.swarm,
    title: 'Swarm',
    constructor: 'swarm',
    icon: Icons.near_me_outlined,
    blurb: 'A flock that turns together, splits up and finds itself '
        'again. It parts around the pointer.',
    backdrop: _dusk,
    countLabel: 'Count',
    countMin: 10,
    countMax: 1500,
    countShown: 300,
    palettes: [
      Palette('Default', [
        Color(0xFFFFFFFF),
        Color(0xFFDCEBFF),
        Color(0xFFB9D4FF),
        Color(0xFFFFE9C9),
      ]),
      _aurora,
      _gold,
      _ink,
    ],
    stageHint: 'Move the pointer through the flock',
  ),
  EffectSpec(
    id: EffectId.trail,
    title: 'Trail',
    constructor: 'trail',
    icon: Icons.gesture_rounded,
    blurb: 'Glints and a glowing line behind the pointer or a finger. '
        'Nothing is drawn while it rests.',
    backdrop: _plum,
    countLabel: 'Glints at once',
    countMin: 10,
    countMax: 400,
    countShown: 90,
    countDefault: 90,
    palettes: [
      Palette('Default', [
        Color(0xFFFFFFFF),
        Color(0xFFFFE08A),
        Color(0xFFFFD166),
        Color(0xFFFFB703),
        Color(0xFFFF9EC4),
      ]),
      _ice,
      _aurora,
      _mint,
    ],
  ),
  EffectSpec(
    id: EffectId.rain,
    title: 'Rain',
    constructor: 'rain',
    icon: Icons.water_drop_outlined,
    blurb: 'Streaks that lean into the wind.',
    backdrop: _dusk,
    countLabel: 'Count',
    countMin: 20,
    countMax: 3000,
    countShown: 270,
    palettes: [
      Palette('Default', [
        Color(0xFFCFE3F7),
        Color(0xFFAECBEB),
        Color(0xFFE8F2FC),
      ]),
      _ice,
      _mint,
      _ink,
    ],
    hasWind: true,
  ),
  EffectSpec(
    id: EffectId.hearts,
    title: 'Hearts',
    constructor: 'hearts',
    icon: Icons.favorite_border_rounded,
    blurb: 'A rising stream, and a pop of hearts wherever you tap.',
    backdrop: _plum,
    countLabel: 'Count',
    countMin: 4,
    countMax: 200,
    countShown: 40,
    palettes: [
      Palette('Default', [
        Color(0xFFFF4D6D),
        Color(0xFFFF758F),
        Color(0xFFFFB3C1),
      ]),
      Palette('Red', [
        Color(0xFFEF4444),
        Color(0xFFDC2626),
        Color(0xFFF87171),
      ]),
      _aurora,
      _gold,
    ],
    streams: true,
    controllerName: 'likes',
    fireLabel: 'Pop hearts',
    stageHint: 'Tap anywhere to pop hearts',
  ),
  EffectSpec(
    id: EffectId.sparkles,
    title: 'Sparkles',
    constructor: 'sparkles',
    icon: Icons.auto_awesome_outlined,
    blurb: 'Four-pointed glints that swell, turn and wink out.',
    backdrop: _plum,
    countLabel: 'Count',
    countMin: 8,
    countMax: 800,
    countShown: 120,
    palettes: [
      Palette('Default', [
        Color(0xFFFFFFFF),
        Color(0xFFFFF4C2),
        Color(0xFFFFD166),
      ]),
      _ice,
      _aurora,
      _rose,
    ],
  ),
  EffectSpec(
    id: EffectId.shape,
    title: 'Shape',
    constructor: 'shape',
    icon: Icons.category_outlined,
    blurb: 'An icon or an image drawn in particles: a logo that assembles '
        'itself. An image keeps its own colors.',
    backdrop: _plum,
    countLabel: 'Count',
    countMin: 100,
    countMax: 6000,
    countShown: 1500,
    palettes: [
      Palette('Default', [Color(0xFFFFFFFF)]),
      _playground,
      _neon,
      _rose,
      _ink,
    ],
    blendsColors: true,
    stageHint: 'Move the pointer through the shape',
  ),
  EffectSpec(
    id: EffectId.petals,
    title: 'Petals',
    constructor: 'petals',
    icon: Icons.local_florist_outlined,
    blurb: 'Cherry blossom on the breeze. Pick the autumn palette for '
        'falling leaves.',
    backdrop: _dusk,
    countLabel: 'Count',
    countMin: 6,
    countMax: 500,
    countShown: 70,
    palettes: [
      Palette('Default', [
        Color(0xFFFFC2D1),
        Color(0xFFFF8FAB),
        Color(0xFFFFE5EC),
      ]),
      Palette('Autumn', [
        Color(0xFFD9772B),
        Color(0xFFB5541C),
        Color(0xFFE0A93B),
      ]),
      Palette('Lavender', [
        Color(0xFFE9D5FF),
        Color(0xFFC4B5FD),
        Color(0xFFA78BFA),
      ]),
      _mint,
    ],
    hasWind: true,
  ),
  EffectSpec(
    id: EffectId.fire,
    title: 'Fire',
    constructor: 'fire',
    icon: Icons.local_fire_department_outlined,
    blurb: 'Soft flames along the bottom edge, white-hot where they '
        'overlap.',
    backdrop: _ember,
    countLabel: 'Count',
    countMin: 40,
    countMax: 2000,
    countShown: 280,
    palettes: [
      Palette('Default', [
        Color(0xFFFFF1B8),
        Color(0xFFFFB627),
        Color(0xFFFF6A00),
        Color(0xFFD62B00),
      ]),
      _blueFlame,
      _violetFlame,
      _greenFlame,
    ],
    streams: true,
  ),
  EffectSpec(
    id: EffectId.smoke,
    title: 'Smoke',
    constructor: 'smoke',
    icon: Icons.cloud_outlined,
    blurb: 'Puffs that swell and thin as they climb, from the whole '
        'bottom edge or as a plume from one spot.',
    backdrop: _night,
    countLabel: 'Count',
    countMin: 20,
    countMax: 1500,
    countShown: 300,
    palettes: [
      Palette('Default', [
        Color(0xFF8F949B),
        Color(0xFFA4A9AF),
        Color(0xFF7C8188),
        Color(0xFF999EA5),
      ]),
      Palette('Steam', [
        Color(0xFFFFFFFF),
        Color(0xFFF1F5F9),
        Color(0xFFE2E8F0),
      ]),
      _ink,
      Palette('Potion', [
        Color(0xFFC4B5FD),
        Color(0xFFA78BFA),
        Color(0xFFF0ABFC),
      ]),
    ],
    hasWind: true,
    windDefault: 12,
    windMax: 120,
    windStep: 4,
    streams: true,
  ),
  EffectSpec(
    id: EffectId.embers,
    title: 'Embers',
    constructor: 'embers',
    icon: Icons.whatshot_outlined,
    blurb: 'Sparks rising off a fire, cooling from yellow to deep red as '
        'they fade.',
    backdrop: _ember,
    countLabel: 'Count',
    countMin: 10,
    countMax: 800,
    countShown: 110,
    palettes: [
      Palette('Default', [
        Color(0xFFFFF1B8),
        Color(0xFFFFB347),
        Color(0xFFFF6A1F),
        Color(0xFF8A1F0A),
      ]),
      _blueFlame,
      _violetFlame,
      _greenFlame,
    ],
    streams: true,
  ),
  EffectSpec(
    id: EffectId.starfield,
    title: 'Starfield',
    constructor: 'starfield',
    icon: Icons.grain_rounded,
    blurb: 'A slow night sky: stars twinkle in, drift and fade out.',
    backdrop: _space,
    countLabel: 'Count',
    countMin: 20,
    countMax: 3000,
    countShown: 230,
    palettes: [
      Palette('Default', [
        Color(0xFFFFFFFF),
        Color(0xFFCFE0FF),
        Color(0xFFFFF1D6),
      ]),
      _ice,
      _aurora,
      _gold,
    ],
  ),
  EffectSpec(
    id: EffectId.shootingStars,
    title: 'Shooting stars',
    constructor: 'shootingStars',
    icon: Icons.star_outline_rounded,
    blurb: 'Every few seconds a streak crosses the sky and burns out. '
        'Shown over a starfield.',
    backdrop: _space,
    countLabel: 'Streaks at once',
    countMin: 1,
    countMax: 12,
    countShown: 3,
    countDefault: 3,
    palettes: [
      Palette('Default', [
        Color(0xFFFFFFFF),
        Color(0xFFDDEBFF),
        Color(0xFFFFF3D6),
      ]),
      _ice,
      _aurora,
      _gold,
    ],
  ),
  EffectSpec(
    id: EffectId.warp,
    title: 'Warp',
    constructor: 'warp',
    icon: Icons.rocket_launch_outlined,
    blurb: 'Stars streaking past. Speed takes it from drifting dots to '
        'hyperspace, and a change of speed is eased in.',
    backdrop: _space,
    countLabel: 'Count',
    countMin: 40,
    countMax: 2000,
    countShown: 300,
    palettes: [
      Palette('Default', [
        Color(0xFFFFFFFF),
        Color(0xFFCFE0FF),
        Color(0xFFBFD0FF),
        Color(0xFFFFF1D6),
        Color(0xFFE2CFFF),
      ]),
      _ice,
      _aurora,
      _gold,
    ],
    speedMin: 0.3,
    speedMax: 6,
  ),
  EffectSpec(
    id: EffectId.bokeh,
    title: 'Bokeh',
    constructor: 'bokeh',
    icon: Icons.blur_circular_rounded,
    blurb: 'Large, soft, out-of-focus lights that breathe and add up '
        'where they overlap. Made for dark backgrounds.',
    backdrop: _plum,
    countLabel: 'Count',
    countMin: 5,
    countMax: 300,
    countShown: 50,
    palettes: [
      Palette('Default', [
        Color(0xFFFFD7A1),
        Color(0xFFFFB5C8),
        Color(0xFFA7D4FF),
        Color(0xFFFFF0CC),
        Color(0xFFC6B5FF),
      ]),
      _aurora,
      _ice,
      _gold,
    ],
  ),
  EffectSpec(
    id: EffectId.fireflies,
    title: 'Fireflies',
    constructor: 'fireflies',
    icon: Icons.blur_on_rounded,
    blurb: 'Glowing wanderers that pulse in and out.',
    backdrop: _forest,
    countLabel: 'Count',
    countMin: 4,
    countMax: 400,
    countShown: 70,
    palettes: [
      Palette('Default', [
        Color(0xFFE9FF8A),
        Color(0xFFF7F29A),
        Color(0xFFC8F560),
      ]),
      _gold,
      _ice,
      _aurora,
    ],
  ),
  EffectSpec(
    id: EffectId.bubbles,
    title: 'Bubbles',
    constructor: 'bubbles',
    icon: Icons.bubble_chart_outlined,
    blurb: 'Outlined rings rising; the big ones overtake the small.',
    backdrop: _ocean,
    countLabel: 'Count',
    countMin: 4,
    countMax: 400,
    countShown: 70,
    palettes: [
      Palette('Default', [
        Color(0xFFFFFFFF),
        Color(0xFFD9F1FF),
        Color(0xFFBFE6FF),
      ]),
      _mint,
      _aurora,
      _rose,
    ],
  ),
  EffectSpec(
    id: EffectId.network,
    title: 'Network',
    constructor: 'network',
    icon: Icons.hub_outlined,
    blurb: 'Drifting dots joined by lines when they pass close. The '
        'pointer pushes, gathers or stirs them.',
    backdrop: _night,
    countLabel: 'Count',
    countMin: 10,
    countMax: 500,
    countShown: 110,
    palettes: [
      Palette('Default', [Color(0xFFFFFFFF)]),
      Palette('Violet', [Color(0xFFA78BFA)]),
      Palette('Cyan', [Color(0xFF67E8F9)]),
      Palette('Amber', [Color(0xFFFBBF24)]),
    ],
    stageHint: 'Move the pointer through the dots',
  ),
  EffectSpec(
    id: EffectId.emoji,
    title: 'Emoji',
    constructor: 'emoji',
    icon: Icons.emoji_emotions_outlined,
    blurb: 'Any glyphs you like, falling or rising. Tap the stage to pop '
        'a few as reactions.',
    backdrop: _plum,
    countLabel: 'Count',
    countMin: 4,
    countMax: 250,
    countShown: 35,
    controllerName: 'reactions',
    fireLabel: 'Pop emoji',
    stageHint: 'Tap anywhere to pop a few',
  ),
  EffectSpec(
    id: EffectId.images,
    title: 'Images',
    constructor: 'images',
    icon: Icons.image_outlined,
    blurb: 'Your own PNGs drifting down or up: leaves, snowflakes, coins, '
        'a logo.',
    backdrop: _dusk,
    countLabel: 'Count',
    countMin: 4,
    countMax: 250,
    countShown: 35,
  ),
];

EffectSpec specOf(EffectId id) => effectSpecs[id.index];

/// A named cut of confetti paper.
class ShapeSet {
  const ShapeSet(this.name, this.code, this.paths);

  final String name;

  /// One Dart expression per path, as the code panel prints them.
  final List<String> code;

  /// The paths themselves; `null` for plain rectangles of paper.
  final List<Path>? paths;
}

/// The cuts offered for confetti. A running effect notices new `shapes`
/// by the length of the list, so every set has a different number of
/// paths: that is what lets the stage swap them without a restart.
final shapeSets = <ShapeSet>[
  const ShapeSet('Paper', [], null),
  ShapeSet(
    'Stars',
    const ['ParticlePaths.star(radius: 7)'],
    [ParticlePaths.star(radius: 7)],
  ),
  ShapeSet(
    'Hearts',
    const [
      'ParticlePaths.heart(radius: 7)',
      'ParticlePaths.heart(radius: 5)',
    ],
    [ParticlePaths.heart(radius: 7), ParticlePaths.heart(radius: 5)],
  ),
  ShapeSet(
    'Party mix',
    const [
      'ParticlePaths.star(radius: 7)',
      'ParticlePaths.heart(radius: 7)',
      'ParticlePaths.polygon(radius: 6, sides: 3)',
    ],
    [
      ParticlePaths.star(radius: 7),
      ParticlePaths.heart(radius: 7),
      ParticlePaths.polygon(radius: 6, sides: 3),
    ],
  ),
];

/// A named handful of emoji.
class EmojiSet {
  const EmojiSet(this.name, this.emojis);

  final String name;
  final List<String> emojis;
}

const emojiSets = <EmojiSet>[
  EmojiSet('Love', ['❤️', '💖', '✨']),
  EmojiSet('Party', ['🎉', '🥳', '🎊']),
  EmojiSet('Autumn', ['🍂', '🍁', '🌰']),
  EmojiSet('Space', ['🚀', '⭐', '🪐']),
];

/// A named handful of bundled images.
class ImageSet {
  const ImageSet(this.name, this.assets);

  final String name;
  final List<String> assets;
}

const imageSets = <ImageSet>[
  ImageSet('Leaves', [
    'assets/leaf.png',
    'assets/leaf_gold.png',
    'assets/leaf_red.png',
  ]),
  ImageSet('Snowflakes', ['assets/snowflake.png']),
  ImageSet('Coins', ['assets/coin.png']),
];

/// Something for `ParticleEffect.shape` to draw: an icon or a bundled
/// image.
class ShapeSource {
  const ShapeSource.icon(this.name, IconData this.icon, this.code)
      : asset = null;

  const ShapeSource.image(this.name, String this.asset)
      : icon = null,
        code = "AssetImage('$asset')";

  final String name;
  final IconData? icon;
  final String? asset;

  /// The Dart expression for the icon or the image, as the code panel
  /// prints it.
  final String code;
}

const shapeSources = <ShapeSource>[
  ShapeSource.icon('Heart', Icons.favorite, 'Icons.favorite'),
  ShapeSource.icon('Star', Icons.star_rounded, 'Icons.star_rounded'),
  ShapeSource.icon('Bolt', Icons.bolt, 'Icons.bolt'),
  ShapeSource.icon('Dash', Icons.flutter_dash, 'Icons.flutter_dash'),
  ShapeSource.image('Coin', 'assets/coin.png'),
];

/// A named point for the stars of `ParticleEffect.warp` to come from.
class WarpOrigin {
  const WarpOrigin(this.name, this.code, this.alignment);

  final String name;

  /// The Dart expression for [alignment], as the code panel prints it.
  final String code;
  final Alignment alignment;
}

const warpOrigins = <WarpOrigin>[
  WarpOrigin('Center', 'Alignment.center', Alignment.center),
  WarpOrigin('Left', 'Alignment(-0.6, 0)', Alignment(-0.6, 0)),
  WarpOrigin('Right', 'Alignment(0.6, 0)', Alignment(0.6, 0)),
  WarpOrigin('Low', 'Alignment(0, 0.6)', Alignment(0, 0.6)),
];

/// Where the plume of `ParticleEffect.smoke` rises from when it is asked
/// for one, and the Dart expression for it.
const plumeOrigin = Alignment.bottomCenter;
const plumeOriginCode = 'Alignment.bottomCenter';

/// How wide a plume is when `spread` is left out, as a fraction of the
/// width of the widget.
const plumeSpread = 0.12;
