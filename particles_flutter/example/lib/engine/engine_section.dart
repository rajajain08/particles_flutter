import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../widgets/controls.dart';
import '../widgets/section_layout.dart';
import '../widgets/surfaces.dart';
import 'toys/bounce_toy.dart';
import 'toys/comets_toy.dart';
import 'toys/flock_toy.dart';
import 'toys/follow_toy.dart';
import 'toys/morph_toy.dart';

enum _Toy {
  follow(
    'Follow',
    'Particles that follow the pointer',
    'ParticleInteraction lets the pointer gather the particles, stir them '
        'or part them, and joins it to the ones nearby with lines.',
    'Move the pointer, or press and drag',
  ),
  morph(
    'Morph',
    'Shapes made of particles',
    'Every grain has a target and a spring that pulls it there. Hand out '
        'new targets and the same grains form the next shape.',
    'Tap for the next shape',
  ),
  flock(
    'Flock',
    'A flock of birds',
    'Flock steers the particles by three rules: keep apart, head the same '
        'way, stay together. Change their weights while it flies.',
    'The flock flees from the pointer',
  ),
  bounce(
    'Bounce',
    'Balls that bounce and come to rest',
    'Edges that take some of the speed on every bounce, and a list of '
        'particles that is edited while the scene runs.',
    'Tap anywhere to throw in more balls',
    // The balls come to rest along the bottom edge.
    hintOnTop: true,
  ),
  comets(
    'Comets',
    'Comets with trails',
    'Color, opacity and a trail over each lifetime. Tap the stage for a '
        'burst of sparks.',
    'Tap anywhere for sparks',
  );

  const _Toy(
    this.label,
    this.title,
    this.blurb,
    this.hint, {
    this.hintOnTop = false,
  });

  final String label;
  final String title;
  final String blurb;
  final String hint;
  final bool hintOnTop;
}

/// Toys built directly on `Particles`, the widget every effect is made
/// of, each with the code behind it.
class EngineSection extends StatefulWidget {
  const EngineSection({super.key});

  @override
  State<EngineSection> createState() => _EngineSectionState();
}

class _EngineSectionState extends State<EngineSection> {
  _Toy _toy = _Toy.follow;

  /// Each toy keeps its settings, so coming back to one finds it the way
  /// it was left.
  final _follow = FollowSettings();
  final _morph = MorphSettings();
  final _flock = FlockSettings();
  final _bounce = BounceSettings();

  /// The code for the toy on the stage, as its controls are set.
  String get _code => switch (_toy) {
        _Toy.follow => FollowToy.code(_follow),
        _Toy.morph => MorphToy.code(_morph),
        _Toy.flock => FlockToy.code(_flock),
        _Toy.bounce => BounceToy.code(_bounce),
        _Toy.comets => CometsToy.code,
      };

  void _nextShape() {
    const shapes = MorphShape.values;
    setState(() {
      _morph.shape = shapes[(_morph.shape.index + 1) % shapes.length];
    });
  }

  Widget _stage() {
    return Stage(
      backdrop: const [Color(0xFF05060F), Color(0xFF12122B)],
      overlays: [
        Positioned(
          left: 12,
          right: 12,
          top: _toy.hintOnTop ? 14 : null,
          bottom: _toy.hintOnTop ? null : 14,
          child: IgnorePointer(
            child: Center(
              child: StagePill(
                label: _toy.hint,
                icon: Icons.touch_app_outlined,
              ),
            ),
          ),
        ),
      ],
      child: KeyedSubtree(
        key: ValueKey(_toy),
        child: switch (_toy) {
          _Toy.follow => FollowToy(settings: _follow),
          _Toy.morph => MorphToy(settings: _morph, onNext: _nextShape),
          _Toy.flock => FlockToy(settings: _flock),
          _Toy.bounce => BounceToy(
              settings: _bounce,
              onDrop: (at) => setState(() => _bounce.drop(at)),
            ),
          _Toy.comets => const CometsToy(),
        },
      ),
    );
  }

  /// The controls of the toy on the stage; the comets have none.
  Widget? _controls() => switch (_toy) {
        _Toy.follow => FollowControls(settings: _follow, onChanged: setState),
        _Toy.morph => MorphControls(settings: _morph, onChanged: setState),
        _Toy.flock => FlockControls(settings: _flock, onChanged: setState),
        _Toy.bounce => BounceControls(settings: _bounce, onChanged: setState),
        _Toy.comets => null,
      };

  Widget _intro() {
    final controls = _controls();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('BUILT ON PARTICLES', style: Pg.overline()),
        const SizedBox(height: 10),
        Segmented<_Toy>(
          options: {for (final toy in _Toy.values) toy: toy.label},
          value: _toy,
          onChanged: (toy) => setState(() => _toy = toy),
        ),
        const SizedBox(height: 18),
        Text(_toy.title, style: Pg.display(size: 22, height: 1.2)),
        const SizedBox(height: 6),
        Text(
          _toy.blurb,
          style: Pg.ui(size: 13, color: Pg.textMuted, height: 1.45),
        ),
        if (controls != null) ...[const SizedBox(height: 18), controls],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width < Pg.wideBreakpoint) {
          return StackedSection(
            stage: _stage(),
            controls: _intro(),
            code: _code,
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(Pg.gap, 0, Pg.gap, Pg.gap),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _stage()),
              const SizedBox(width: Pg.gap),
              SizedBox(
                // The code is the point here: give it a wider panel.
                width: sidePanelWidth(width, roomy: 440),
                child: SidePanel(controls: _intro(), code: _code),
              ),
            ],
          ),
        );
      },
    );
  }
}
