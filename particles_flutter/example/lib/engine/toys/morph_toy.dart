import 'dart:math';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../../app/theme.dart';
import '../../widgets/controls.dart';

const _grains = 2000;

/// Distance between the grains of the shapes that are worked out, not
/// sampled: the ring and the spiral.
const _pitch = 4.2;

/// Parked far away, so the repulsor does nothing until a pointer arrives.
const _nowhere = Offset(-100000, -100000);

/// What the grains of [MorphToy] can form.
enum MorphShape {
  word('Word'),
  heart('Heart'),
  ring('Ring'),
  spiral('Spiral');

  const MorphShape(this.label);

  final String label;
}

/// What the controls of [MorphToy] are set to.
class MorphSettings {
  MorphShape shape = MorphShape.word;
  String word = 'flutter';

  /// `ParticlePhysics.spring` and `ParticlePhysics.springDamping`.
  double stiffness = 30;
  double damping = 0.6;
}

/// Shapes made of the same two thousand grains. Every grain has a
/// `target`, a point of the shape, and [ParticlePhysics.spring] pulls it
/// there; a new shape is only a new set of targets. The pointer pushes the
/// grains away and the springs bring them back.
class MorphToy extends StatefulWidget {
  const MorphToy({super.key, required this.settings, required this.onNext});

  final MorphSettings settings;

  /// Called when the stage is tapped, to move on to the next shape.
  final VoidCallback onNext;

  /// The Dart for the scene as [s] has it.
  static String code(MorphSettings s) {
    final word = s.word.trim().replaceAll(r'\', r'\\').replaceAll("'", r"\'");
    return [
      '// Any list of points is a shape.',
      ...switch (s.shape) {
        MorphShape.word => [
            'final points =',
            '    await ParticleShapeSampler.fromText(',
            "  '$word',",
            '  style: style, // any TextStyle',
            '  step: 3, // sampling stride in pixels',
            ');',
          ],
        MorphShape.heart => [
            'final points =',
            '    await ParticleShapeSampler.fromIcon(',
            '  Icons.favorite,',
            '  size: 320,',
            '  step: 3, // sampling stride in pixels',
            ');',
          ],
        MorphShape.ring => [
            'final points = [',
            '  for (var i = 0; i < grains.length; i++)',
            '    Offset.fromDirection(',
            '      i * 2 * pi / grains.length,',
            '      240,',
            '    ),',
            '];',
          ],
        MorphShape.spiral => [
            'final points = [',
            '  for (var i = 0; i < grains.length; i++)',
            '    Offset.fromDirection(',
            '      i * 6 * pi / grains.length,',
            '      30 + 250 * i / grains.length,',
            '    ),',
            '];',
          ],
      },
      'final homes = ParticleShapeSampler.centered(',
      '  points,',
      '  canvasSize,',
      ');',
      '',
      '// Every grain gets a point to go to...',
      'for (var i = 0; i < grains.length; i++) {',
      '  grains[i].target =',
      '      homes[i * homes.length ~/ grains.length];',
      '}',
      '',
      'Particles(',
      '  particles: grains,',
      '  particlePhysics: ParticlePhysics(',
      '    gravityScale: 0,',
      '    // ...and a spring pulls it there.',
      '    spring: ${s.stiffness.round()},',
      '    springDamping: ${s.damping.toStringAsFixed(2)}, '
          '// ${s.damping < 1 ? 'under 1: it wobbles' : 'no overshoot'}',
      '    attractors: [',
      '      // The pointer pushes the grains away.',
      '      Attractor(',
      '        position: () => pointer,',
      '        strength: -3600,',
      '        radius: 110,',
      '      ),',
      '    ],',
      '  ),',
      ')',
      '',
      '// To morph, assign new targets. The same',
      '// grains fly to their new places.',
      if (s.shape == MorphShape.ring || s.shape == MorphShape.spiral)
        '// (The demo draws this shape a few\n// grains thick.)'
      else
        '// (The demo also picks `step` to get about\n'
            '// one point for each grain.)',
    ].join('\n');
  }

  @override
  State<MorphToy> createState() => _MorphToyState();
}

class _MorphToyState extends State<MorphToy> {
  late final List<Particle> _particles;
  late final List<Attractor> _repulsor;

  Size _size = Size.zero;

  /// What the grains were last sent to form, and in which room.
  (MorphShape, String, Size)? _formed;
  int _request = 0;

  Offset _pointer = _nowhere;

  @override
  void initState() {
    super.initState();
    _particles = List.generate(
      _grains,
      (i) => CircularParticle(
        radius: 1.3,
        // Grains are handed out left to right, so every shape takes the
        // colors of the wordmark.
        color: _tint(i / (_grains - 1)),
        velocity: Offset.zero,
      ),
    );
    _repulsor = [
      Attractor(position: () => _pointer, strength: -3600, radius: 110),
    ];
  }

  /// The accent gradient at [t], from violet at 0 to amber at 1.
  static Color _tint(double t) => t < 0.5
      ? Color.lerp(Pg.violet, Pg.pink, t * 2)!
      : Color.lerp(Pg.pink, Pg.amber, t * 2 - 1)!;

  /// Sends the grains to the shape that is wanted on the current canvas,
  /// unless that is where they are going already.
  Future<void> _form() async {
    final s = widget.settings;
    final size = _size;
    final word = s.shape == MorphShape.word ? s.word.trim() : '';
    final wanted = (s.shape, word, size);
    if (size.isEmpty || wanted == _formed) return;
    _formed = wanted;
    final request = ++_request;

    final points = switch (s.shape) {
      MorphShape.word => await _wordPoints(word, size),
      MorphShape.heart => await _lattice(
          (step) => ParticleShapeSampler.fromIcon(
            Icons.favorite,
            size: size.shortestSide * 0.62,
            step: step,
          ),
        ),
      MorphShape.ring => _ring(size),
      MorphShape.spiral => _spiral(size),
    };
    // Something else was asked for while this was being sampled.
    if (!mounted || request != _request) return;
    if (points.isEmpty) {
      // Nothing to form: the grains are let go where they are.
      for (final particle in _particles) {
        particle.target = null;
      }
      return;
    }
    final homes = ParticleShapeSampler.centered(points, size)
      ..sort((a, b) => a.dx.compareTo(b.dx));
    // Hand the points out in order; where there are fewer points than
    // grains, neighbours share one.
    for (var i = 0; i < _grains; i++) {
      _particles[i].target = homes[i * homes.length ~/ _grains];
    }
  }

  /// The points of [word], set as big as fits [size].
  Future<List<Offset>> _wordPoints(String word, Size size) async {
    if (word.isEmpty) return const [];
    var style = GoogleFonts.spaceGrotesk(
      fontSize: 200,
      fontWeight: FontWeight.w700,
    );
    try {
      // The glyphs must be there before they are measured and sampled.
      await GoogleFonts.pendingFonts([style]);
    } on Object {
      // No network: the fallback font spells the word just as well.
    }
    final painter = TextPainter(
      text: TextSpan(text: word, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final fit = min(
      size.width * 0.84 / painter.width,
      size.height * 0.5 / painter.height,
    );
    painter.dispose();
    style = style.copyWith(fontSize: 200 * min(fit, 1.5));
    return _lattice(
      (step) => ParticleShapeSampler.fromText(word, style: style, step: step),
    );
  }

  /// The points of a shape, about one for each grain. [sample] turns the
  /// shape into points a given stride apart.
  static Future<List<Offset>> _lattice(
    Future<List<Offset>> Function(double step) sample,
  ) async {
    // Sample finely to learn how much ink there is, then again at the
    // smallest whole stride that gives no more points than grains: an even
    // lattice reads better than a dense one thinned at random.
    final ink = await sample(2);
    final stride = max(2, (2 * sqrt(ink.length / _grains)).ceil());
    return stride == 2 ? ink : sample(stride.toDouble());
  }

  /// A ring, as many rows of grains thick as it takes to use them all.
  static List<Offset> _ring(Size size) {
    final radius = size.shortestSide * 0.3;
    final rows = max(1, (_grains * _pitch / (2 * pi * radius)).round());
    final perRow = (_grains / rows).ceil();
    return [
      for (var row = 0; row < rows; row++)
        for (var i = 0; i < perRow; i++)
          Offset.fromDirection(
            // Every other row is turned by half a step.
            (i + (row.isOdd ? 0.5 : 0)) * 2 * pi / perRow,
            radius + (row - (rows - 1) / 2) * _pitch * 0.9,
          ),
    ];
  }

  /// Three turns of a spiral, drawn the same way.
  static List<Offset> _spiral(Size size) {
    const sweep = 6 * pi;
    final outer = size.shortestSide * 0.36;
    final inner = outer * 0.12;
    final growth = (outer - inner) / sweep;
    // Its length, near enough: the mean radius times the angle.
    final length = (inner + outer) / 2 * sweep;
    final rows = max(1, (_grains * _pitch / length).round());
    final perRow = (_grains / rows).ceil();
    final points = <Offset>[];
    for (var row = 0; row < rows; row++) {
      for (var i = 0; i < perRow; i++) {
        // Even steps along the curve, not in angle: the angle at which
        // this much of the length has been walked.
        final walked = length * (i + (row.isOdd ? 0.5 : 0)) / perRow;
        final angle =
            (sqrt(inner * inner + 2 * growth * walked) - inner) / growth;
        points.add(Offset.fromDirection(
          angle,
          inner + growth * angle + (row - (rows - 1) / 2) * _pitch * 0.9,
        ));
      }
    }
    return points;
  }

  void _track(PointerEvent event) => _pointer = event.localPosition;

  void _lift(PointerEvent event) {
    // A mouse is still there after a click; a finger is not.
    if (event.kind != PointerDeviceKind.mouse) _pointer = _nowhere;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        _form();
        return MouseRegion(
          onExit: (_) => _pointer = _nowhere,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _track,
            onPointerMove: _track,
            onPointerHover: _track,
            onPointerUp: _lift,
            onPointerCancel: (_) => _pointer = _nowhere,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onNext,
              child: Particles(
                particles: _particles,
                // Read every frame: the sliders change the springs of a
                // running scene.
                particlePhysics: ParticlePhysics(
                  gravityScale: 0,
                  spring: s.stiffness,
                  springDamping: s.damping,
                  attractors: _repulsor,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The controls of [MorphToy].
class MorphControls extends StatelessWidget {
  const MorphControls({
    super.key,
    required this.settings,
    required this.onChanged,
  });

  final MorphSettings settings;

  /// Applies a change to [settings].
  final ValueChanged<VoidCallback> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ControlLabel('Shape'),
        const SizedBox(height: 8),
        ChoiceChips(
          labels: [for (final shape in MorphShape.values) shape.label],
          selected: s.shape.index,
          onSelected: (i) => onChanged(() => s.shape = MorphShape.values[i]),
        ),
        if (s.shape == MorphShape.word) ...[
          const SizedBox(height: 12),
          TextEntry(
            value: s.word,
            hint: 'Type a word',
            maxLength: 10,
            allowSpaces: false,
            onChanged: (v) => onChanged(() => s.word = v),
          ),
        ],
        const SizedBox(height: 18),
        SliderRow(
          label: 'Stiffness',
          valueLabel: '${s.stiffness.round()}',
          value: s.stiffness,
          min: 5,
          max: 120,
          onChanged: (v) => onChanged(() => s.stiffness = v.roundToDouble()),
        ),
        const SizedBox(height: 10),
        SliderRow(
          label: 'Damping',
          valueLabel: s.damping.toStringAsFixed(2),
          value: s.damping,
          min: 0.1,
          max: 1.5,
          onChanged: (v) => onChanged(() => s.damping = (v * 20).round() / 20),
        ),
      ],
    );
  }
}
