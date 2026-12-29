import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../guide/specimen.dart';
import '../guide/specimen_scaffold.dart';
import '../guide/theme.dart';

/// Specimen 00 — the shelf. Before the hand-built scenes, the effects that
/// ship ready-made: pick one, watch it, copy the one line that makes it.
final Specimen shelfSpecimen = Specimen(
  number: 0,
  title: 'Ready-made effects',
  subtitle: 'fifteen effects, one line each',
  apiLabel: 'ParticleEffect · 15 presets · 1 line',
  builder: (_) => const ShelfScene(),
);

/// One preset on the shelf.
class _Preset {
  const _Preset({
    required this.name,
    required this.blurb,
    required this.code,
    required this.sky,
    this.onPaper = false,
  });

  /// Display name, also the constructor name.
  final String name;

  /// One line on what you are looking at.
  final String blurb;

  /// The code that produces the effect, exactly as a reader would paste it.
  final String code;

  /// Two-stop vertical gradient the effect is shown against.
  final List<Color> sky;

  /// Whether the ground is light (ink type) rather than dark (paper type).
  final bool onPaper;
}

const _presets = <_Preset>[
  _Preset(
    name: 'snow',
    blurb: 'Depth-sorted flakes: near ones are bigger, brighter, faster.',
    code: 'const ParticleEffect.snow()',
    sky: [Color(0xFF0B1026), Color(0xFF1B2A4A)],
  ),
  _Preset(
    name: 'confetti',
    blurb: 'Tap anywhere to fire the cannons again.',
    code: '''
final confetti = BurstEmitterController();

ParticleEffect.confetti(controller: confetti)

// when there is something to celebrate:
confetti.trigger();

// or, from anywhere, over the whole screen:
showConfetti(context);''',
    sky: [Color(0xFFFFFFFF), Color(0xFFF4F1EA)],
    onPaper: true,
  ),
  _Preset(
    name: 'fireworks',
    blurb: 'A show that runs itself. Tap to launch a shell where you touch.',
    code: '''
final shells = BurstEmitterController();

ParticleEffect.fireworks(controller: shells, autoPlay: true)

// launch one under the finger:
shells.trigger(at: details.localPosition);''',
    sky: [Color(0xFF05060F), Color(0xFF12122B)],
  ),
  _Preset(
    name: 'fire',
    blurb: 'Soft puffs that add up to white-hot where they overlap.',
    code: 'const ParticleEffect.fire()',
    sky: [Color(0xFF120806), Color(0xFF2A0E05)],
  ),
  _Preset(
    name: 'hearts',
    blurb: 'A stream of hearts. Tap to pop a few more under your finger.',
    code: '''
final likes = BurstEmitterController();

ParticleEffect.hearts(controller: likes, autoPlay: true)

// on every like:
likes.trigger(at: details.localPosition);''',
    sky: [Color(0xFF2A0F2E), Color(0xFF5B1A4A)],
  ),
  _Preset(
    name: 'sparkles',
    blurb: 'Four-pointed glints that swell, turn and wink out.',
    code: 'const ParticleEffect.sparkles()',
    sky: [Color(0xFF1A1033), Color(0xFF3B1E5C)],
  ),
  _Preset(
    name: 'petals',
    blurb: 'Blossom on the breeze. Change the palette for autumn leaves.',
    code: 'const ParticleEffect.petals(wind: 24)',
    sky: [Color(0xFF243B55), Color(0xFF3F5E78)],
  ),
  _Preset(
    name: 'shootingStars',
    blurb: 'Every few seconds a streak crosses the sky and burns out.',
    code: '''
const Stack(
  fit: StackFit.expand,
  children: [
    ParticleEffect.starfield(),
    ParticleEffect.shootingStars(),
  ],
)''',
    sky: [Color(0xFF05060F), Color(0xFF12122B)],
  ),
  _Preset(
    name: 'rain',
    blurb: 'Streaks leaning into the wind.',
    code: 'const ParticleEffect.rain(wind: -140)',
    sky: [Color(0xFF1C2431), Color(0xFF3A4658)],
  ),
  _Preset(
    name: 'starfield',
    blurb: 'A slow sky: stars twinkle in, drift, and fade out.',
    code: 'const ParticleEffect.starfield()',
    sky: [Color(0xFF05060F), Color(0xFF151336)],
  ),
  _Preset(
    name: 'fireflies',
    blurb: 'Glowing wanderers that pulse in and out.',
    code: 'const ParticleEffect.fireflies()',
    sky: [Color(0xFF07130F), Color(0xFF12281C)],
  ),
  _Preset(
    name: 'bubbles',
    blurb: 'Outlined rings rising; the big ones overtake the small.',
    code: 'const ParticleEffect.bubbles()',
    sky: [Color(0xFF0E7FB8), Color(0xFF063A63)],
  ),
  _Preset(
    name: 'embers',
    blurb: 'Sparks off a fire, cooling from yellow to deep red.',
    code: 'const ParticleEffect.embers()',
    sky: [Color(0xFF120806), Color(0xFF3A1206)],
  ),
  _Preset(
    name: 'network',
    blurb: 'Dots joined when they pass close. Move the pointer through them.',
    code: 'const ParticleEffect.network()',
    sky: [Color(0xFF0F172A), Color(0xFF1E1B4B)],
  ),
  _Preset(
    name: 'emoji',
    blurb: 'Any glyphs you like, floating up or raining down.',
    code: '''
const ParticleEffect.emoji(
  emojis: ['❤️', '💖', '✨'],
  rising: true,
)''',
    sky: [Color(0xFF2A0F2E), Color(0xFF5B1A4A)],
  ),
];

class ShelfScene extends StatefulWidget {
  const ShelfScene({super.key});

  @override
  State<ShelfScene> createState() => _ShelfSceneState();
}

class _ShelfSceneState extends State<ShelfScene> {
  int _selected = 0;

  final _confetti = BurstEmitterController();
  final _shells = BurstEmitterController();
  final _likes = BurstEmitterController();

  _Preset get _preset => _presets[_selected];

  Widget _effect() {
    switch (_preset.name) {
      case 'snow':
        return const ParticleEffect.snow();
      case 'confetti':
        // (The demo also fires one volley when the effect is selected.)
        return ParticleEffect.confetti(controller: _confetti, autoPlay: true);
      case 'fireworks':
        return ParticleEffect.fireworks(controller: _shells, autoPlay: true);
      case 'fire':
        // Lifted clear of the code card and the selector, which would
        // otherwise sit in the hottest part of the flames.
        return const Padding(
          padding: EdgeInsets.only(bottom: 132),
          child: ParticleEffect.fire(),
        );
      case 'hearts':
        return ParticleEffect.hearts(controller: _likes, autoPlay: true);
      case 'sparkles':
        return const ParticleEffect.sparkles();
      case 'petals':
        return const ParticleEffect.petals(wind: 24);
      case 'shootingStars':
        return const Stack(
          fit: StackFit.expand,
          children: [
            ParticleEffect.starfield(),
            ParticleEffect.shootingStars(),
          ],
        );
      case 'rain':
        return const ParticleEffect.rain(wind: -140);
      case 'starfield':
        return const ParticleEffect.starfield();
      case 'fireflies':
        return const ParticleEffect.fireflies();
      case 'bubbles':
        return const ParticleEffect.bubbles();
      case 'embers':
        return const ParticleEffect.embers();
      case 'network':
        return const ParticleEffect.network();
      default:
        return const ParticleEffect.emoji(
          emojis: ['❤️', '💖', '✨'],
          rising: true,
        );
    }
  }

  void _onStageTap(PointerDownEvent event) {
    switch (_preset.name) {
      case 'confetti':
        _confetti.trigger();
      case 'fireworks':
        _shells.trigger(at: event.localPosition);
      case 'hearts':
        _likes.trigger(at: event.localPosition);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preset = _preset;
    final type = preset.onPaper ? GuideTheme.ink : GuideTheme.paper;
    // On a phone the scene is a pushed route with a floating back button in
    // the corner; on the wide layout it is embedded and can start higher.
    final pushed = Navigator.of(context).canPop();
    final top = pushed ? MediaQuery.of(context).padding.top + 64 : 30.0;

    return SpecimenScaffold(
      specimen: shelfSpecimen,
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: preset.sky,
                ),
              ),
            ),
          ),
          // The effect itself: one line, filling whatever space it is given.
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _onStageTap,
              child: KeyedSubtree(
                key: ValueKey(preset.name),
                child: _effect(),
              ),
            ),
          ),
          Positioned(
            left: 28,
            right: 28,
            top: top,
            child: IgnorePointer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'READY-MADE · '
                    '${(_selected + 1).toString().padLeft(2, '0')} / '
                    '${_presets.length}',
                    style: GuideTheme.mono(
                      size: 11,
                      letterSpacing: 1.8,
                      color: type.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    preset.name,
                    style: GuideTheme.serif(
                      size: 40,
                      weight: FontWeight.w600,
                      color: type,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    preset.blurb,
                    style: GuideTheme.serif(
                      size: 15,
                      color: type.withValues(alpha: 0.78),
                      style: FontStyle.italic,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 18,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The code card grows upward; the selector below it stays
                // put, so it never moves under the finger.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _CodeCard(code: preset.code),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: _presets.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) => _Chip(
                      label: _presets[index].name,
                      selected: index == _selected,
                      type: type,
                      ground: preset.sky.last,
                      onTap: () => setState(() => _selected = index),
                    ),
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

/// A pill in the preset selector.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.type,
    required this.ground,
    required this.onTap,
  });

  final String label;
  final bool selected;

  /// Type color of the current scene (ink on paper, paper on dark).
  final Color type;

  /// Scene ground color, used for the label of the selected chip.
  final Color ground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? type : type.withValues(alpha: 0.08),
      shape: StadiumBorder(
        side: BorderSide(color: type.withValues(alpha: selected ? 1 : 0.32)),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Center(
            child: Text(
              label,
              style: GuideTheme.mono(
                size: 11.5,
                weight: selected ? FontWeight.w500 : FontWeight.w400,
                color: selected ? ground : type,
                letterSpacing: 0.4,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The code that makes the effect on screen, with a copy button.
class _CodeCard extends StatefulWidget {
  const _CodeCard({required this.code});

  final String code;

  @override
  State<_CodeCard> createState() => _CodeCardState();
}

class _CodeCardState extends State<_CodeCard> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    if (mounted) setState(() => _copied = false);
  }

  @override
  void didUpdateWidget(_CodeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.code != widget.code) _copied = false;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: GuideTheme.ink.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 4, 6, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'DART',
                style: GuideTheme.mono(
                  size: 9,
                  color: GuideTheme.faintInk,
                  letterSpacing: 1.4,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _copy,
                icon: Icon(
                  _copied ? Icons.check : Icons.copy_all,
                  size: 14,
                  color: GuideTheme.paper,
                ),
                label: Text(
                  _copied ? 'copied' : 'copy',
                  style: GuideTheme.mono(size: 10, color: GuideTheme.paper),
                ),
              ),
            ],
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Text(
              widget.code,
              style: GuideTheme.mono(
                size: 12.5,
                color: const Color(0xFFEDE9DF),
                letterSpacing: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
