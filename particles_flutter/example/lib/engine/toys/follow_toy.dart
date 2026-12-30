import 'dart:math';

import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../../app/theme.dart';
import '../../widgets/controls.dart';

/// How far the pointer reaches when it pulls and when it pushes, and how
/// far its lines do, in pixels. Pushing is felt close by, or the lines
/// would have nothing left to reach.
const _pullReach = 190.0;
const _pushReach = 90.0;
const _lineReach = 130.0;

/// The most particles there are, and the canvas each of them gets to
/// itself: a small stage holds fewer.
const _most = 600;
const _roomPerParticle = 1300.0;

/// What the controls of [FollowToy] are set to.
class FollowSettings {
  PointerMode mode = PointerMode.attract;

  /// The pull of [PointerMode.attract] and [PointerMode.swirl], in px/s².
  double strength = 900;

  /// Whether lines join the pointer to the particles near it.
  bool lines = true;

  double get reach => mode == PointerMode.repel ? _pushReach : _pullReach;
}

/// A cloud of particles that the pointer gathers, stirs or parts. All of
/// it is [ParticleInteraction]: the toy has no pointer handling of its own.
class FollowToy extends StatefulWidget {
  const FollowToy({super.key, required this.settings});

  final FollowSettings settings;

  /// The Dart for the scene as [s] has it.
  static String code(FollowSettings s) {
    final forces = s.mode != PointerMode.repel;
    final what = switch (s.mode) {
      PointerMode.repel => 'parts them',
      PointerMode.attract => 'gathers them',
      PointerMode.swirl => 'stirs them',
    };
    return [
      'Particles(',
      '  boundType: BoundType.wrapAround,',
      '  // All the pointer handling there is.',
      '  interaction: const ParticleInteraction(',
      '    mode: PointerMode.${s.mode.name}, // $what',
      '    enableHover: true, // the cursor too',
      '    awayRadius: ${s.reach.round()}, // reach, in pixels',
      if (forces) '    strength: ${s.strength.round()}, // px/s²',
      if (s.lines) '    connectPointer: true,',
      '  ),',
      if (s.lines) ...[
        '  // Its lines are styled like the lines',
        '  // between particles.',
        '  connectionStyle: const ConnectionStyle(',
        '    maxDistance: ${_lineReach.round()},',
        '    color: Colors.white24,',
        '    strokeWidth: 1,',
        '  ),',
      ],
      '  particles: List.generate(',
      '    $_most, // fewer on a small canvas',
      '    (i) => CircularParticle(',
      '      radius: 1 + rng.nextDouble() * 1.4,',
      '      color: colors[i % colors.length],',
      '      velocity: Offset.fromDirection(',
      '        rng.nextDouble() * 2 * pi,',
      '        30 + rng.nextDouble() * 60,',
      '      ),',
      '      trailEnabled: true,',
      '      trailWidth: 2,',
      '    ),',
      '  ),',
      ')',
      '',
      '// There is no physics here, so particles',
      '// the pointer lets go of ease back to',
      '// their own velocity.',
    ].join('\n');
  }

  @override
  State<FollowToy> createState() => _FollowToyState();
}

class _FollowToyState extends State<FollowToy> {
  static const _colors = [Pg.violet, Pg.pink, Pg.amber, Colors.white];

  /// Made for the first canvas the toy is given.
  List<Particle>? _particles;

  List<Particle> _scatter(Size canvas) {
    final rng = Random();
    final room = canvas.width * canvas.height / _roomPerParticle;
    return List.generate(
      room.round().clamp(120, _most),
      (i) => CircularParticle(
        radius: 1 + rng.nextDouble() * 1.4,
        color: _colors[i % _colors.length],
        velocity: Offset.fromDirection(
          rng.nextDouble() * 2 * pi,
          30 + rng.nextDouble() * 60,
        ),
        trailEnabled: true,
        trailWidth: 2,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    return LayoutBuilder(
      builder: (context, constraints) {
        final canvas = constraints.biggest;
        if (canvas.isEmpty) return const SizedBox.shrink();
        return Particles(
          particles: _particles ??= _scatter(canvas),
          boundType: BoundType.wrapAround,
          // Read live: a changed mode or strength reaches the running
          // scene.
          interaction: ParticleInteraction(
            mode: s.mode,
            enableHover: true,
            awayRadius: s.reach,
            strength: s.strength,
            connectPointer: s.lines,
          ),
          connectionStyle: const ConnectionStyle(
            maxDistance: _lineReach,
            color: Colors.white24,
            strokeWidth: 1,
          ),
        );
      },
    );
  }
}

/// The controls of [FollowToy].
class FollowControls extends StatelessWidget {
  const FollowControls({
    super.key,
    required this.settings,
    required this.onChanged,
  });

  final FollowSettings settings;

  /// Applies a change to [settings].
  final ValueChanged<VoidCallback> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ControlLabel('Pointer'),
        const SizedBox(height: 8),
        Segmented<PointerMode>(
          options: const {
            PointerMode.repel: 'Repel',
            PointerMode.attract: 'Attract',
            PointerMode.swirl: 'Swirl',
          },
          value: s.mode,
          onChanged: (v) => onChanged(() => s.mode = v),
        ),
        const SizedBox(height: 18),
        // Repelling moves the particles out of the way; it is not a force.
        if (s.mode != PointerMode.repel) ...[
          SliderRow(
            label: 'Strength',
            valueLabel: '${s.strength.round()} px/s²',
            value: s.strength,
            min: 100,
            max: 2400,
            onChanged: (v) =>
                onChanged(() => s.strength = (v / 50).roundToDouble() * 50),
          ),
          const SizedBox(height: 10),
        ],
        SwitchRow(
          label: 'Lines to pointer',
          caption: 'connectPointer',
          captionIsCode: true,
          value: s.lines,
          onChanged: (v) => onChanged(() => s.lines = v),
        ),
      ],
    );
  }
}
