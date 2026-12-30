import 'dart:math';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../../widgets/controls.dart';

/// The most birds there are, and the canvas each of them gets to itself:
/// a small stage holds a smaller flock.
const _most = 320;
const _roomPerBird = 2500.0;

/// The slowest a bird flies, as a fraction of the fastest.
const _slowest = 0.5;

/// Restlessness of every bird, in px/s², and the strength of the currents
/// in the air around them. Without either, a flock settles into ranks as
/// neat as a crystal and flies straight on for ever.
const _wander = 120.0;
const _currents = 100.0;

/// The flock of [FlockToy]. Every rule is a field of [Flock], so the
/// controls write straight to it while it flies.
class FlockSettings {
  final flock = Flock(
    separation: 1.8,
    cohesion: 0.6,
    perceptionRadius: 50,
    minSpeed: 150 * _slowest,
    maxSpeed: 150,
    wander: _wander,
  );
}

/// Birds that fly as a flock and flee from the pointer: [Flock] steers
/// them from `Particles.onTick`, and `alignToVelocity` turns each one to
/// face the way it is going.
class FlockToy extends StatefulWidget {
  const FlockToy({super.key, required this.settings});

  final FlockSettings settings;

  /// The Dart for the scene as [s] has it.
  static String code(FlockSettings s) {
    final flock = s.flock;
    return [
      '// Keep the flock in your State.',
      'final flock = Flock(',
      '  separation: ${_weight(flock.separation)}, // keep apart',
      '  alignment: ${_weight(flock.alignment)}, // head the same way',
      '  cohesion: ${_weight(flock.cohesion)}, // stay together',
      '  perceptionRadius: ${flock.perceptionRadius.round()},',
      '  minSpeed: ${flock.minSpeed.round()},',
      '  maxSpeed: ${flock.maxSpeed.round()},',
      '  wander: ${_wander.round()}, // restlessness',
      ');',
      '',
      'Listener(',
      '  behavior: HitTestBehavior.opaque,',
      '  // The flock flees from this point.',
      '  onPointerHover: (event) =>',
      '      flock.avoid = event.localPosition,',
      '  child: Particles(',
      '    boundType: BoundType.wrapAround,',
      '    // Steers every bird, every frame.',
      '    onTick: flock.update,',
      '    // Currents in the air keep it turning.',
      '    particlePhysics: const ParticlePhysics(',
      '      gravityScale: 0,',
      '      turbulence: ${_currents.round()},',
      '    ),',
      '    particles: List.generate(',
      '      $_most, // fewer on a small canvas',
      '      (i) => TriangularParticle(',
      '        width: 7,',
      '        height: 11,',
      '        color: colors[i % colors.length],',
      '        velocity: Offset.fromDirection(',
      '          rng.nextDouble() * 2 * pi,',
      '          100,',
      '        ),',
      '        alignToVelocity: true, // nose first',
      '      ),',
      '    ),',
      '  ),',
      ')',
      '',
      '// The edges wrap around: tell the flock',
      '// how big the canvas is, and birds see',
      '// their neighbours across them.',
      'flock.worldSize = canvasSize;',
      '',
      '// Every setting is a field. A slider',
      '// only has to assign it:',
      'flock.cohesion = ${_weight(flock.cohesion)};',
    ].join('\n');
  }

  static String _weight(double value) => value.toStringAsFixed(1);

  @override
  State<FlockToy> createState() => _FlockToyState();
}

class _FlockToyState extends State<FlockToy> {
  static const _colors = [
    Colors.white,
    Color(0xFFC4B5FD),
    Color(0xFFF9A8D4),
    Color(0xFFFCD34D),
  ];

  /// Made for the first canvas the toy is given.
  List<Particle>? _birds;

  Flock get _flock => widget.settings.flock;

  @override
  void initState() {
    super.initState();
    // The flock outlives the toy; a pointer from last time does not.
    _flock.avoid = null;
  }

  List<Particle> _hatch(Size canvas) {
    final rng = Random();
    final room = canvas.width * canvas.height / _roomPerBird;
    return List.generate(
      room.round().clamp(40, _most),
      (i) => TriangularParticle(
        width: 7,
        height: 11,
        color: _colors[i % _colors.length],
        velocity: Offset.fromDirection(rng.nextDouble() * 2 * pi, 100),
        alignToVelocity: true,
      ),
    );
  }

  void _track(PointerEvent event) => _flock.avoid = event.localPosition;

  void _lift(PointerEvent event) {
    // A mouse is still there after a click; a finger is not.
    if (event.kind != PointerDeviceKind.mouse) _flock.avoid = null;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final canvas = constraints.biggest;
        if (canvas.isEmpty) return const SizedBox.shrink();
        // Lets birds see their neighbours across the wrap-around edges.
        _flock.worldSize = canvas;
        return MouseRegion(
          onExit: (_) => _flock.avoid = null,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _track,
            onPointerMove: _track,
            onPointerHover: _track,
            onPointerUp: _lift,
            onPointerCancel: (_) => _flock.avoid = null,
            child: Particles(
              particles: _birds ??= _hatch(canvas),
              boundType: BoundType.wrapAround,
              onTick: _flock.update,
              particlePhysics: const ParticlePhysics(
                gravityScale: 0,
                turbulence: _currents,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The controls of [FlockToy].
class FlockControls extends StatelessWidget {
  const FlockControls({
    super.key,
    required this.settings,
    required this.onChanged,
  });

  final FlockSettings settings;

  /// Applies a change to [settings].
  final ValueChanged<VoidCallback> onChanged;

  static double _tenth(double v) => (v * 10).round() / 10;

  @override
  Widget build(BuildContext context) {
    final flock = settings.flock;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SliderRow(
          label: 'Separation',
          valueLabel: flock.separation.toStringAsFixed(1),
          value: flock.separation,
          min: 0,
          max: 4,
          onChanged: (v) => onChanged(() => flock.separation = _tenth(v)),
        ),
        const SizedBox(height: 10),
        SliderRow(
          label: 'Alignment',
          valueLabel: flock.alignment.toStringAsFixed(1),
          value: flock.alignment,
          min: 0,
          max: 3,
          onChanged: (v) => onChanged(() => flock.alignment = _tenth(v)),
        ),
        const SizedBox(height: 10),
        SliderRow(
          label: 'Cohesion',
          valueLabel: flock.cohesion.toStringAsFixed(1),
          value: flock.cohesion,
          min: 0,
          max: 3,
          onChanged: (v) => onChanged(() => flock.cohesion = _tenth(v)),
        ),
        const SizedBox(height: 10),
        SliderRow(
          label: 'Perception radius',
          valueLabel: '${flock.perceptionRadius.round()} px',
          value: flock.perceptionRadius,
          min: 20,
          max: 140,
          onChanged: (v) => onChanged(() {
            final radius = (v / 5).roundToDouble() * 5;
            flock
              ..perceptionRadius = radius
              // As the constructor has it: half of what a bird can see.
              ..separationDistance = radius / 2;
          }),
        ),
        const SizedBox(height: 10),
        SliderRow(
          label: 'Speed',
          valueLabel: '${flock.maxSpeed.round()} px/s',
          value: flock.maxSpeed,
          min: 60,
          max: 320,
          onChanged: (v) => onChanged(() {
            final fastest = (v / 10).roundToDouble() * 10;
            flock
              ..minSpeed = fastest * _slowest
              ..maxSpeed = fastest;
          }),
        ),
      ],
    );
  }
}
