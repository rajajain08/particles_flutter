import 'dart:math';

import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../../app/format.dart';
import '../../app/theme.dart';
import '../../widgets/buttons.dart';
import '../../widgets/controls.dart';

/// Radius of a ball. A ball turns around where its side meets an edge.
const _radius = 8.0;

/// The balls a reset starts with, how many a tap adds, and the most the
/// stage holds.
const _start = 28;
const _perTap = 6;
const _most = 320;

const _colors = [Pg.violet, Pg.pink, Pg.amber, Color(0xFFF3F4F8)];

/// The balls of [BounceToy] and what its controls are set to.
class BounceSettings {
  BounceSettings() {
    reset();
  }

  final _rng = Random();

  /// Speed kept on every bounce, `0` to `1`.
  double restitution = 0.7;

  /// Downward acceleration in px/s².
  double gravity = 900;

  /// The list the engine draws. It is edited while the scene runs.
  final List<Particle> balls = [];

  /// The size of the canvas, once the toy has been laid out.
  Size canvas = Size.zero;

  CircularParticle _ball(Offset velocity, {Offset? at}) => CircularParticle(
        radius: _radius,
        color: _colors[_rng.nextInt(_colors.length)].withValues(alpha: 0.92),
        velocity: velocity,
        startPosition: at,
      );

  /// Empties the list and fills it again: the same list, so the running
  /// scene shows the new balls.
  void reset() {
    balls
      ..clear()
      ..addAll([
        for (var i = 0; i < _start; i++)
          _ball(
            Offset(
              _rng.nextDouble() * 520 - 260,
              _rng.nextDouble() * 240 - 160,
            ),
            // Dropped from the upper part of the stage. (Without a place
            // of their own the engine would scatter them all over it.)
            at: canvas.isEmpty
                ? null
                : Offset(
                    _rng.nextDouble() * canvas.width,
                    _rng.nextDouble() * canvas.height * 0.6,
                  ),
          ),
      ]);
  }

  /// Throws a handful of balls up from the point [at] of the stage. The
  /// oldest make room when the stage is full.
  void drop(Offset at) {
    for (var i = 0; i < _perTap; i++) {
      balls.add(_ball(
        Offset.fromDirection(
          -pi / 2 + (_rng.nextDouble() - 0.5) * 1.8,
          180 + _rng.nextDouble() * 340,
        ),
        at: at,
      ));
    }
    if (balls.length > _most) balls.removeRange(0, balls.length - _most);
  }
}

/// Balls in a box: [BoundType.bounce] with a `restitution` below 1 takes
/// speed at every bounce, so under gravity they come to rest. A tap adds
/// balls to the list the engine is drawing.
class BounceToy extends StatelessWidget {
  const BounceToy({super.key, required this.settings, required this.onDrop});

  final BounceSettings settings;

  /// Called with the point of the stage that was tapped.
  final ValueChanged<Offset> onDrop;

  /// The Dart for the scene as [s] has it.
  static String code(BounceSettings s) => [
        '// A growable list, kept in your State.',
        'final balls = <Particle>[];',
        '',
        '// A ball that says where it starts; without',
        '// a startPosition it is put somewhere at random.',
        'Particle ball(Offset at) => CircularParticle(',
        '      radius: ${_radius.round()},',
        '      color: Colors.amber,',
        '      velocity: const Offset(0, -400),',
        '      startPosition: at,',
        '    );',
        '',
        'GestureDetector(',
        '  behavior: HitTestBehavior.opaque,',
        '  // The list is live: what is added to it',
        '  // is on the canvas the next frame.',
        '  onTapDown: (details) =>',
        '      balls.add(ball(details.localPosition)),',
        '  child: Particles(',
        '    particles: balls,',
        '    boundType: BoundType.bounce,',
        '    // Speed kept on every bounce.',
        '    restitution: ${s.restitution.toStringAsFixed(2)},',
        '    particlePhysics: const ParticlePhysics(',
        '      gravityScale: ${s.gravity.round()},',
        '    ),',
        '  ),',
        ')',
        '',
        '// Reset: the same list, emptied and',
        '// filled again.',
        'balls',
        '  ..clear()',
        '  ..addAll([',
        '    for (var i = 0; i < $_start; i++)',
        '      ball(somewhere()),',
        '  ]);',
      ].join('\n');

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        settings.canvas = constraints.biggest;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) => onDrop(details.localPosition),
          child: Particles(
            particles: settings.balls,
            boundType: BoundType.bounce,
            // Both are read every frame.
            restitution: settings.restitution,
            particlePhysics: ParticlePhysics(gravityScale: settings.gravity),
          ),
        );
      },
    );
  }
}

/// The controls of [BounceToy].
class BounceControls extends StatelessWidget {
  const BounceControls({
    super.key,
    required this.settings,
    required this.onChanged,
  });

  final BounceSettings settings;

  /// Applies a change to [settings].
  final ValueChanged<VoidCallback> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SliderRow(
          label: 'Restitution',
          valueLabel: s.restitution.toStringAsFixed(2),
          value: s.restitution,
          min: 0,
          max: 1,
          onChanged: (v) =>
              onChanged(() => s.restitution = (v * 20).round() / 20),
        ),
        const SizedBox(height: 10),
        SliderRow(
          label: 'Gravity',
          valueLabel: '${s.gravity.round()} px/s²',
          value: s.gravity,
          min: 0,
          max: 2000,
          onChanged: (v) =>
              onChanged(() => s.gravity = (v / 50).roundToDouble() * 50),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: ControlLabel(
                'Balls in the list',
                value: formatCount(s.balls.length),
                numeric: true,
              ),
            ),
            const SizedBox(width: 12),
            QuietButton(
              label: 'Reset',
              icon: Icons.refresh_rounded,
              outlined: true,
              onPressed: () => onChanged(s.reset),
            ),
          ],
        ),
      ],
    );
  }
}
